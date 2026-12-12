import qs.osd
import qs.components
import qs
import qs.services
import QtQuick
import QtQuick.Shapes

// Screen frame + strip tabs for ONE bar edge. Everything frame-related lives here.
//
// Bar.qml creates one per edge:
//     readonly property ScreenFrame fg: ScreenFrame { bar: root }
// and draws with the components at the bottom of this file:
//     ScreenFrame.Overlay { ... }   // screen frame (strip + sections + screen frame mode)
//     ScreenFrame.Tab     { ... }   // one strip tab (strip mode without the screen frame)
//
// How the screen frame works
// --------------------------
// * ONE outline is built for the whole screen, in screen pixels: a line `frameOut` from every
//   screen edge, with a tab dipping in for every bar section on every edge.
// * Every bar window computes the same outline and paints "screen minus outline" (band + tabs)
//   plus the outline stroke, clipped to the part of the screen it is responsible for:
//     - each non-owner bar paints its own strip (vertical ones leave the corners to horizontal ones)
//     - the owner bar (full-screen window) paints everything else
//   So nothing is painted twice (no darker seams) and every bar's fill sits under its own icons.
// * Bars share their section spans through BarBus.bars (see Bar.qml PanelWindow).
QtObject {
    id: fg
    required property var bar          // the Bar.qml root (Scope)
    readonly property var cfg: bar.config

    // ===============================================================
    // Basics
    // ===============================================================
    readonly property string edge: bar.edge
    readonly property bool vertical: bar.vertical
    readonly property bool flipped: edge === "bottom" || edge === "left"
    readonly property real angle: edge === "top" ? 0 : edge === "bottom" ? 180
                                : edge === "left" ? -90 : 90
    readonly property color fillColor: bar.bgColor
    readonly property color lineColor: bar.borderColor

    readonly property real bw: cfg.borderWidth > 0 ? cfg.borderWidth : bar.defaults.borderWidth
    readonly property real borderW: cfg.border ? bw : 0
    // line centre sits this far inside the window edge so the anti-aliased fringe is never clipped
    readonly property real bInset: Math.round(bw) / 2 + 1
    readonly property real frameR: Math.max(0, cfg.frameRadius)
    // ANGLED strip corners: straight diagonal sides (bottom half of a hexagon)
    readonly property bool angled: cfg.stripCorner === "angle"
    readonly property real slope: Math.tan(Math.max(5, Math.min(75, cfg.stripAngle ?? 30)) * Math.PI / 180)
    // horizontal run of one slanted side over the tab's depth
    readonly property real angleRun: Math.max(0, bar.panelThick - 2 * bInset) * slope

    readonly property bool frameMode: bar.stripSections && cfg.stripFrame
    // width of the frame band, the same on all four sides. Bar.qml also pushes every bar in by
    // this much (effEdge / thickFor), so the bar sides get the same band as the others.
    readonly property real margin: frameMode ? Math.max(0, cfg.frameMargin ?? 0) : 0
    // distance from the screen edge to the frame line, on every side
    readonly property real frameOut: bInset + margin
    // depth of this bar, margin included (= its window thickness)
    readonly property real barDepth: bar.panelThick + bar.effEdge
    // extra padding a strip section needs so its flares don't cover modules
    readonly property int cornerPad: cfg.stripCorner === "tab"
        ? 2 * Math.round(Math.min(cfg.stripFlare, bar.panelThick))
        : angled ? 2 * Math.round(angleRun) : 0

    // the owner is the home edge if it has modules, else the first edge that does.
    // Its window is full-screen while the frame is on.
    readonly property string ownerEdge: bar.edgeHasMods(bar.home) ? bar.home
        : (bar.edges.find(e => bar.edgeHasMods(e)) ?? bar.home)
    readonly property bool frameOn: frameMode && bar.hasMods && ownerEdge === edge

    // Panels no longer merge into a neighbour's frame (the shared outline joins everything).
    // Kept so Bar.qml's panel code stays unchanged.
    readonly property bool mergeA: false
    readonly property bool mergeB: false
    readonly property real startAt: bar.barInset
    readonly property real endAt: bar.barInset

    // ===============================================================
    // Section spans
    // Bar.qml measures spans inside its `frame` item, which can be inset along the bar
    // (when a neighbour edge reserves a corner). Shift them to window coordinates.
    // ===============================================================
    readonly property string nbA: vertical ? "top" : "left"
    readonly property string nbB: vertical ? "bottom" : "right"
    readonly property real spanOffset: flipped ? bar.edgeMargin(nbB) : bar.edgeMargin(nbA)
    function toWindowSpans(spans) {
        const o = spanOffset;
        return o === 0 ? spans : spans.map(s => ({ a: s.a + o, b: s.b + o, sec: s.sec }));
    }

    // ===============================================================
    // Whole-screen outline
    //
    // Each edge has local coordinates: x along the edge, y away from it. Walking the edges in
    // `order` with x increasing goes clockwise around the screen, so one path covers all four.
    // ===============================================================
    readonly property var order: ["top", "right", "bottom", "left"]

    function toScreen(e, x, y, W, H) {
        switch (e) {
        case "top":    return [x, y];
        case "bottom": return [W - x, H - y];
        case "left":   return [y, H - x];
        default:       return [W - y, x];      // right
        }
    }
    function sideLen(e, W, H) { return (e === "top" || e === "bottom") ? W : H; }

    // flare + corner radius for a tab `w` long and `room` deep, shrunk to fit
    function radiiFor(w, room) {
        if (angled) {
            const run = Math.max(0, Math.min(room * slope, w / 4));
            const rr = Math.max(0, Math.min(cfg.stripRadius, (w - 2 * run) / 2, Math.hypot(run, room) / 2));
            return { f: run, r: rr };
        }
        let f = cfg.stripCorner === "tab" ? cfg.stripFlare : 0;
        let r = cfg.stripCorner === "square" ? 0 : cfg.stripRadius;
        if (f + r > room) { const s = room / (f + r); f *= s; r *= s; }
        f = Math.max(0, Math.min(f, w / 4));
        r = Math.max(0, Math.min(r, (w - 2 * f) / 2));
        return { f: f, r: r };
    }

    // sides: { top: { spans: [{a, b}], depth }, right: ..., bottom: ..., left: ... }
    // depth = that bar's window thickness, 0 for an edge without a bar.
    // Returns per edge: tab depth, cleaned spans, and whether the first / last section runs
    // into the corner (too close to it for a flare: the bar then fills the corner).
    function plan(sides, W, H) {
        const k = bInset, o = frameOut, R = frameR;
        const p = {};
        for (const e of order) {
            const s = sides[e] ?? { spans: [], depth: 0 };
            const len = sideLen(e, W, H), tab = s.depth - k;
            const spans = tab <= o + 0.5 ? [] : (s.spans ?? [])
                .map(v => ({ a: Math.max(0, v.a), b: Math.min(len, v.b), sec: v.sec }))
                .filter(v => v.b > v.a)
                .sort((u, v) => u.a - v.a);
            p[e] = { len: len, tab: tab, spans: spans, extS: false, extE: false, dS: o, dE: o,
                     alignS: false, alignE: false };   // own section sits in the corner square
        }
        // a section closer than this to the corner line runs into the corner
        const reach = R + Math.max(0, angled ? angleRun : cfg.stripFlare) + Math.max(0, cfg.stripRadius);

        // Corner stubs. A section that sits inside the neighbouring bar's thickness (e.g. a
        // bottom-left module under a left bar) is "aligned" with that bar: the neighbour's band
        // continues into the corner, so both bars meet in one normal rounded corner.
        const orig = {};
        for (const e of order) orig[e] = p[e].spans.map(v => ({ a: v.a, b: v.b, sec: v.sec }));

        // WINGS: stretch the start / end sections all the way to their own corner first, so a
        // corner stub merges into the wing instead of leaving a gap between them.
        // Bottom / left edges run backwards in local x, so there "start" sits at the local end.
        if (cfg.stripDivide === "wings") {
            for (const e of order) {
                const back = e === "bottom" || e === "left", len = p[e].len;
                for (const v of p[e].spans) {
                    if (v.sec !== "start" && v.sec !== "end") continue;
                    if ((v.sec === "start") !== back) v.a = 0; else v.b = len;
                }
            }
        }
        const stubLen = (s, other) => Math.min(s.len, other.tab + reach);
        for (let i = 0; i < 4; i++) {
            const A = p[order[i]], B = p[order[(i + 1) % 4]];    // A's end meets B's start
            const oa = orig[order[i]], ob = orig[order[(i + 1) % 4]];
            const aBar = A.tab > o + 0.5, bBar = B.tab > o + 0.5;
            // A's corner section inside B's strip -> B gets a stub at its start
            // The aligned section itself is stretched just as far past the corner, so the two
            // bars meet in one full-size rounded corner with room for the flares.
            if (aBar && bBar && oa.length > 0 && A.len - oa[oa.length - 1].b < B.tab + k) {
                A.alignE = true;
                if ((order[(i + 1) % 4] === "left" || order[(i + 1) % 4] === "right")
                    && B.spans.some(v => v.a - stubLen(B, A) <= reach))
                    B.spans.push({ a: 0, b: stubLen(B, A), sec: "corner" });
                const last = A.spans[A.spans.length - 1];
                last.a = Math.max(0, Math.min(last.a, A.len - stubLen(A, B)));
            }
            // B's corner section inside A's strip -> A gets a stub at its end
            if (aBar && bBar && ob.length > 0 && ob[0].a < A.tab + k) {
                B.alignS = true;
                if ((order[i] === "left" || order[i] === "right")
                    && A.spans.some(v => A.len - stubLen(A, B) - v.b <= reach))
                    A.spans.push({ a: A.len - stubLen(A, B), b: A.len, sec: "corner" });
                const first = B.spans[0];
                first.b = Math.min(B.len, Math.max(first.b, stubLen(B, A)));
            }
        }
        // sort + merge overlapping spans (a stub can overlap a real section)
        for (const e of order) {
            const src = p[e].spans.sort((u, v) => u.a - v.a), out = [];
            for (const v of src) {
                const cur = out[out.length - 1];
                if (cur && v.a <= cur.b) {
                    cur.b = Math.max(cur.b, v.b);
                    if (cur.sec === "corner") cur.sec = v.sec;
                } else out.push({ a: v.a, b: v.b, sec: v.sec });
            }
            p[e].spans = out;
        }
        // WINGS: the start / end sections always run into their corner, whatever the end inset
        // Only toward its OWN corner: bottom / left edges run backwards in local x,
        // so there the "start" section sits at the local end.
        const wings = cfg.stripDivide === "wings";
        const wingAt = (e, v, atStart) => {
            if (!wings) return false;
            const back = e === "bottom" || e === "left";
            return v.sec === (atStart !== back ? "start" : "end");
        };
        // two passes: corner depth of a side depends on whether its neighbour runs into the corner
        for (let pass = 0; pass < 2; pass++) {
            for (let i = 0; i < 4; i++) {
                const e = order[i], s = p[e], prev = p[order[(i + 3) % 4]], next = p[order[(i + 1) % 4]];
                const n = s.spans.length;
                if (n === 0) { s.extS = s.extE = false; continue; }
                const first = s.spans[0], last = s.spans[n - 1];
                // Where the neighbouring edge has no bar, widen the "runs into the corner" zone,
                // so an end section near that corner never draws its own end curve.
                const snap = 120;   // px: how far from an empty corner a section still snaps into it
                const slackS = prev.tab > o + 0.5 ? 0 : snap;
                const slackE = next.tab > o + 0.5 ? 0 : snap;
                s.extS = wingAt(e, first, true) || first.a <= prev.dE + reach + slackS;
                s.extE = wingAt(e, last, false) || s.len - last.b <= next.dS + reach + slackE;
            }
            for (const e of order) {
                const s = p[e];
                s.dS = s.extS ? s.tab : o;
                s.dE = s.extE ? s.tab : o;
            }
        }
        return p;
    }

    // closed outline of the free screen area, in screen pixels (p = plan(...))
    function outline(p, W, H) {
        const o = frameOut, R = frameR;
        let d = "", started = false;
        const pt = (e, x, y) => { const q = toScreen(e, x, y, W, H); return q[0] + " " + q[1]; };
        const L = (e, x, y) => { d += (started ? " L " : "M ") + pt(e, x, y); started = true; };
        const A = (e, r, sweep, x, y) => {
            if (r > 0) d += " A " + r + " " + r + " 0 0 " + sweep + " " + pt(e, x, y);
            else L(e, x, y);
        };
        const Q = (e, cx, cy, x, y) => { d += " Q " + pt(e, cx, cy) + " " + pt(e, x, y); };
        // Corner i joins order[i]'s end to order[i+1]'s start. When a short section runs into a
        // corner, its flare + inner radius + the corner radius may not fit between the section's
        // edge and the corner: shrink all three so the line never doubles back on itself.
        const Rc = [], kS = {}, kE = {};
        for (const e of order) { kS[e] = 1; kE[e] = 1; }
        for (let i = 0; i < 4; i++) {
            const eA = order[i], eB = order[(i + 1) % 4], sA = p[eA], sB = p[eB];
            const nA = sA.spans.length, nB = sB.spans.length;
            let kA = 1, kB = 1, rA = 1, rB = 1;
            // A's last section runs into this corner (and has a flare on its other side)
            if (sA.extE && nA > 0 && !(nA === 1 && sA.extS)) {
                const a = sA.spans[nA - 1].a, q = radiiFor(sA.len - a, sA.tab - o);
                const need = q.f + q.r + R, avail = (sA.len - sB.dS) - a;
                if (need > avail) { const fr = q.f + q.r; rA = R > 0 ? Math.min(1, Math.max(0, avail) / R) : 1; kA = fr > 0 ? Math.max(0, Math.min(1, (avail - R) / fr)) : 1; }
            }
            // B's first section runs into this corner
            if (sB.extS && nB > 0 && !(nB === 1 && sB.extE)) {
                const z = sB.spans[0].b, q = radiiFor(z, sB.tab - o);
                const need = q.f + q.r + R, avail = z - sA.dE;
                if (need > avail) { const fr = q.f + q.r; rB = R > 0 ? Math.min(1, Math.max(0, avail) / R) : 1; kB = fr > 0 ? Math.max(0, Math.min(1, (avail - R) / fr)) : 1; }
            }
            kE[eA] = kA; kS[eB] = kB;
            // Square corner where a bar runs into the corner and the neighbouring edge has no bar:
            // the free area meets the band at a right angle, so a window sits flush against it.
            const realA = sA.tab > o + 0.5, realB = sB.tab > o + 0.5;
            const square = (realA && sA.extE && !realB) || (realB && sB.extS && !realA);
            Rc[i] = R * Math.min(rA, rB);
        }
        for (let i = 0; i < 4; i++) {
            const e = order[i], s = p[e];
            const prev = p[order[(i + 3) % 4]], next = p[order[(i + 1) % 4]];
            const n = s.spans.length, b = s.tab;
            const R0 = Rc[(i + 3) % 4], R1 = Rc[i];
            L(e, prev.dE + R0, s.dS);                      // just after the previous corner
            for (let j = 0; j < n; j++) {
                const skipL = j === 0 && s.extS, skipR = j === n - 1 && s.extE;
                const a = skipL ? 0 : s.spans[j].a, z = skipR ? s.len : s.spans[j].b;
                const q = radiiFor(z - a, b - o);
                const sc = Math.min(skipL ? kS[e] : 1, skipR ? kE[e] : 1);
                const f = q.f * sc, r = q.r * sc;
                if (angled) {                               // straight slanted sides
                    const rise = b - o, Ld = Math.max(0.001, Math.hypot(f, rise));
                    const ux = f / Ld, uy = rise / Ld;
                    if (!skipL) {
                        L(e, a, o);
                        L(e, a + f - r * ux, b - r * uy); Q(e, a + f, b, a + f + r, b);
                    }
                    if (!skipR) {
                        L(e, z - f - r, b); Q(e, z - f, b, z - f + r * ux, b - r * uy);
                        L(e, z, o);
                    }
                    continue;
                }
                if (!skipL) {                               // flare down into the tab
                    L(e, a, o); A(e, f, 1, a + f, o + f);
                    L(e, a + f, b - r); A(e, r, 0, a + f + r, b);
                }
                if (!skipR) {                               // and back up to the frame line
                    L(e, z - f - r, b); A(e, r, 0, z - f, b - r);
                    L(e, z - f, o + f); A(e, f, 1, z, o);
                }
            }
            L(e, s.len - next.dS - R1, s.dE);              // corner into the next side
            A(e, R1, 1, s.len - next.dS, s.dE + R1);
        }
        return d + " Z";
    }

    // Parts of the screen this bar window paints (screen pixels), as a list of rectangles.
    // Every pixel is painted by exactly one window:
    //   * each bar: its own strip, minus the corner squares it shares with another bar
    //   * a shared corner square: the bar whose section sits in it (so the fill and line stay
    //     UNDER that bar's modules), else the horizontal bar
    //   * the owner (full-screen window) additionally: everything no bar strip covers
    // p = plan(...), wins = { edge: PanelWindow }
    function regionsFor(p, wins, W, H) {
        const has = e => !!wins[e] || e === edge;
        const d = e => wins[e] ? wins[e].frameDepth : (e === edge ? barDepth : 0);
        const dT = has("top") ? d("top") : 0, dB = has("bottom") ? d("bottom") : 0;
        const dL = has("left") ? d("left") : 0, dR = has("right") ? d("right") : 0;
        const out = [];
        const add = (x0, y0, x1, y1) => {
            if (x1 > x0 && y1 > y0) out.push({ x: x0, y: y0, w: x1 - x0, h: y1 - y0 });
        };
        // own strip without the shared corners
        if (edge === "top")         add(dL, 0, W - dR, dT);
        else if (edge === "bottom") add(dL, H - dB, W - dR, H);
        else if (edge === "left")   add(0, dT, dL, H - dB);
        else                        add(W - dR, dT, W, H - dB);
        // shared corner squares; A's end meets B's start in `order`
        const corners = [
            { h: "top",    v: "right", A: "top",    B: "right",  x: W - dR, y: 0 },
            { h: "bottom", v: "right", A: "right",  B: "bottom", x: W - dR, y: H - dB },
            { h: "bottom", v: "left",  A: "bottom", B: "left",   x: 0,      y: H - dB },
            { h: "top",    v: "left",  A: "left",   B: "top",    x: 0,      y: 0 }
        ];
        for (const c of corners) {
            if (c.h !== edge && c.v !== edge) continue;
            const w = c.v === "left" ? dL : dR, h = c.h === "top" ? dT : dB;
            if (w <= 0 || h <= 0) continue;                // only one bar there: its strip covers it
            const hAligned = c.h === c.A ? p[c.A].alignE : p[c.B].alignS;
            const vAligned = c.v === c.A ? p[c.A].alignE : p[c.B].alignS;
            const who = hAligned ? c.h : vAligned ? c.v : c.h;
            if (who === edge) add(c.x, c.y, c.x + w, c.y + h);
        }
        // owner: the rest of the screen (centre + bands of edges without a bar)
        if (frameOn) add(dL, dT, W - dR, H - dB);
        return out;
    }

    // ===============================================================
    // Single strip tab (strip mode without the screen frame)
    // Built as if the bar were on TOP; Tab rotates it.
    // ===============================================================
    function arcTo(rad, sweep, x, y) {
        return rad > 0 ? " A " + rad + " " + rad + " 0 0 " + sweep + " " + x + " " + y
                       : " L " + x + " " + y;
    }
    function tabPath(x0, w, h, skipL, skipR) {
        const k = bInset, b = h - k, x1 = x0 + w;
        const q = radiiFor(w, h - 2 * k), f = q.f, r = q.r;
        let d = "";
        if (angled) {
            const rise = b - k, Ld = Math.max(0.001, Math.hypot(f, rise));
            const ux = f / Ld, uy = rise / Ld;
            if (!skipL)
                d += " L " + (x0 + f - r * ux) + " " + (b - r * uy)
                   + " Q " + (x0 + f) + " " + b + " " + (x0 + f + r) + " " + b;
            if (!skipR)
                d += " L " + (x1 - f - r) + " " + b
                   + " Q " + (x1 - f) + " " + b + " " + (x1 - f + r * ux) + " " + (b - r * uy)
                   + " L " + x1 + " " + k;
            return d;
        }
        if (!skipL)
            d += arcTo(f, 1, x0 + f, k + f) + " L " + (x0 + f) + " " + (b - r) + arcTo(r, 0, x0 + f + r, b);
        if (!skipR)
            d += " L " + (x1 - f - r) + " " + b + arcTo(r, 0, x1 - f, b - r)
               + " L " + (x1 - f) + " " + (k + f) + arcTo(f, 1, x1, k);
        return d;
    }
    // mergeSide: 0 = none, 1 = merged at the screen-left/top end, 2 = at the right/bottom end
    function mergePath(len, h, mergeSide, fill) {
        const k = bInset, b = h - k, R = frameR;
        const ms = flipped ? mergeSide === 2 : mergeSide === 1;
        const me = flipped ? mergeSide === 1 : mergeSide === 2;
        let d = ms ? (fill ? "M 0 0 L 0 " + b : "M " + R + " " + b)
                   : (fill ? "M 0 0 L 0 " + k : "M 0 " + k);
        d += tabPath(0, len, h, ms, me);
        if (me) d += " L " + (fill ? len : len - R) + " " + b + (fill ? " L " + len + " 0 Z" : "");
        else if (fill) d += " L " + len + " 0 Z";
        return d;
    }

    // ===============================================================
    // Visuals
    // ===============================================================

    // Screen frame, loaded in EVERY bar window while the frame is on. Put it under the modules.
    component Overlay: Item {
        id: ov
        required property var geo          // this bar's ScreenFrame
        required property string screenName
        required property real screenW
        required property real screenH
        required property real winX        // this window's position on the screen
        required property real winY

        // bar windows on this screen, by edge
        readonly property var wins: {
            const all = BarBus.bars, out = {};
            for (const e of ov.geo.order) {
                const w = all[e + ":" + ov.screenName];
                if (w) out[e] = w;
            }
            return out;
        }
        readonly property var sides: {
            const out = {};
            for (const e of ov.geo.order) {
                const w = ov.wins[e];
                out[e] = w && w.frameHasMods ? { spans: w.frameSpans, depth: w.frameDepth }
                                             : { spans: [], depth: 0 };
            }
            return out;
        }
        readonly property var plan: ov.geo.plan(ov.sides, ov.screenW, ov.screenH)
        readonly property string outline: ov.geo.outline(ov.plan, ov.screenW, ov.screenH)
        readonly property var regions: ov.geo.regionsFor(ov.plan, ov.wins, ov.screenW, ov.screenH)

        Repeater {
          model: ov.regions
          delegate: Item {
            id: rg
            required property var modelData
            x: rg.modelData.x - ov.winX; y: rg.modelData.y - ov.winY
            width: rg.modelData.w; height: rg.modelData.h
            clip: true
            Item {
                x: -rg.modelData.x; y: -rg.modelData.y
                width: ov.screenW; height: ov.screenH

                // band + every bar's sections: whole screen minus the free area
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: ov.geo.fillColor; strokeColor: "transparent"; strokeWidth: 0
                        fillRule: ShapePath.OddEvenFill
                        PathSvg {
                            path: "M 0 0 L " + ov.screenW + " 0 L " + ov.screenW + " " + ov.screenH
                                  + " L 0 " + ov.screenH + " Z " + ov.outline
                        }
                    }
                }
                // the line around the free area
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: "transparent"; strokeColor: ov.geo.lineColor
                        strokeWidth: ov.geo.borderW; joinStyle: ShapePath.RoundJoin
                        PathSvg { path: ov.outline }
                    }
                }
            }
          }
        }
    }

    // One strip tab (a section, or the whole one-piece strip) when the screen frame is off.
    // Fill it to its parent; it rotates itself onto the bar's edge.
    component Tab: Item {
        id: tab
        required property var geo          // the ScreenFrame
        property int mergeSide: 0          // 0 = none, 1 = merged at left/top end, 2 = right/bottom end

        readonly property real len: geo.vertical ? height : width
        readonly property real thick: geo.vertical ? width : height

        Item {
            anchors.centerIn: parent
            width: tab.len; height: tab.thick
            rotation: tab.geo.angle

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: tab.geo.fillColor; strokeColor: "transparent"; strokeWidth: 0
                    PathSvg { path: tab.geo.mergePath(tab.len, tab.thick, tab.mergeSide, true) }
                }
                ShapePath {
                    fillColor: "transparent"; strokeColor: tab.geo.lineColor
                    strokeWidth: tab.geo.borderW; capStyle: ShapePath.FlatCap
                    PathSvg { path: tab.geo.mergePath(tab.len, tab.thick, tab.mergeSide, false) }
                }
            }
        }
    }
}