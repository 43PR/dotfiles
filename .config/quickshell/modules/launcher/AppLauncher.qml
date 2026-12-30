import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.modules.bar

// Replacement for rofi: app search (+ open windows), clipboard history (cliphist) and opacity control.
//
//   qs ipc call launcher apps         open / toggle the app + window search
//   qs ipc call launcher clipboard    open / toggle clipboard history
//   qs ipc call launcher opacity      open / toggle the opacity picker
//   qs ipc call launcher hide
//
// Settings live in state/launcher-state.json (edited from AppLauncherPage.qml).
// Needs: cliphist + wl-clipboard (clipboard mode), the opacity script (opacity mode).
Scope {
    id: root

    // Keep in sync with `defaults` in AppLauncherPage.qml
    readonly property var defaults: ({
        width: 360, lines: 3, typingLines: 4, itemH: 44, iconSize: 24, radius: 13, inputH: 38, scale: 1, borderWidth: 1, dim: 0,
        inputAlpha: 0, iconAlpha: 1, iconColor: "accent", dragEnabled: true, syncOpacity: false, offX: 0, offY: 0,
        startMode: "apps", matching: "prefix", sortMode: "recent",
        showWindows: true, showIcons: true, showTabs: true, centerInput: false,
        tabIcons: true, tabText: true, tabCount: false,
        hoverSelect: true, clickToExit: true, wrapNav: true, animate: true, placeholder: "",
        clipMax: 200, opacityMin: 20, opacityStep: 10,
        appsCols: 1, clipCols: 2, opacityCols: 2,
        calcDecimals: 8, calcRounding: "round", calcSeparators: true, calcDegrees: false, calcAuto: true,
        calcHistRows: 1, calcCloseOnCopy: false,
        opacityScript: "~/.config/hypr/scripts/opacity.sh"
    })
    readonly property var modes: ["apps", "clipboard", "opacity", "calc"]
    readonly property var modeLabels: ({ apps: "APPS", clipboard: "CLIPBOARD", opacity: "OPACITY", calc: "CALC" })
    readonly property var modeGlyphs: ({ apps: "\uf002", clipboard: "\uf0ea", opacity: "\uf042", calc: "\uf1ec" })
    readonly property var keyLabels: ({
        "/": "\u00f7", "*": "\u00d7", "-": "\u2212", "<": "DEL",
        "pi": "\u03c0", "sqrt(": "\u221a", "sin(": "sin", "cos(": "cos", "tan(": "tan", "ln(": "ln", "log(": "log"
    })
    readonly property var config: cfg
    readonly property bool tabsShown: cfg.showTabs && (cfg.tabIcons || cfg.tabText || cfg.tabCount)

    FileView {
        id: cfgFile; path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-state.json"; printErrors: false
        watchChanges: true; onFileChanged: reload()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }
        adapter: JsonAdapter {
            id: cfg
            property int width: root.defaults.width; property int lines: root.defaults.lines
            property int typingLines: root.defaults.typingLines
            property real inputAlpha: root.defaults.inputAlpha; property real iconAlpha: root.defaults.iconAlpha
            property string iconColor: root.defaults.iconColor
            property bool dragEnabled: root.defaults.dragEnabled
            property bool syncOpacity: root.defaults.syncOpacity
            property int offX: root.defaults.offX; property int offY: root.defaults.offY
            property int itemH: root.defaults.itemH; property int iconSize: root.defaults.iconSize
            property int radius: root.defaults.radius; property int inputH: root.defaults.inputH
            property real scale: root.defaults.scale; property real borderWidth: root.defaults.borderWidth
            property real dim: root.defaults.dim
            property string startMode: root.defaults.startMode; property string matching: root.defaults.matching
            property string sortMode: root.defaults.sortMode
            property bool showWindows: root.defaults.showWindows; property bool showIcons: root.defaults.showIcons
            property bool showTabs: root.defaults.showTabs
            property bool tabIcons: root.defaults.tabIcons
            property bool tabText: root.defaults.tabText
            property bool tabCount: root.defaults.tabCount
            property bool centerInput: root.defaults.centerInput; property bool hoverSelect: root.defaults.hoverSelect
            property bool clickToExit: root.defaults.clickToExit; property bool wrapNav: root.defaults.wrapNav
            property bool animate: root.defaults.animate; property string placeholder: root.defaults.placeholder
            property int clipMax: root.defaults.clipMax; property int opacityMin: root.defaults.opacityMin
            property int opacityStep: root.defaults.opacityStep
            property int appsCols: root.defaults.appsCols
            property int clipCols: root.defaults.clipCols
            property int opacityCols: root.defaults.opacityCols
            property string opacityScript: root.defaults.opacityScript
            property int calcDecimals: root.defaults.calcDecimals
            property string calcRounding: root.defaults.calcRounding
            property bool calcSeparators: root.defaults.calcSeparators
            property bool calcDegrees: root.defaults.calcDegrees
            property bool calcAuto: root.defaults.calcAuto
            property int calcHistRows: root.defaults.calcHistRows
            property bool calcCloseOnCopy: root.defaults.calcCloseOnCopy
        }
    }

    // ------------------------------------------------------------------
    // State
    // ------------------------------------------------------------------
    property bool open: false
    property string mode: "apps"
    property string query: ""
    property string screenName: ""
    property int sel: 0
    readonly property int cols: Math.max(1, Math.min(3,
        mode === "clipboard" ? cfg.clipCols : mode === "opacity" ? cfg.opacityCols : cfg.appsCols))
    readonly property int visibleRows: {
        if (mode === "calc" && query.trim() === "")
            return cfg.calcHistRows <= 0 ? 0 : Math.max(1, Math.ceil(results.length / cols));
        const base = query.trim() === "" ? cfg.lines : cfg.typingLines;
        const needed = Math.ceil(results.length / cols);
        return base <= 0 ? 0 : Math.max(1, Math.min(base, needed));
    }

    function s(n) { return Math.round(n * cfg.scale); }

    function show(m) {
        const fm = Hyprland.focusedMonitor;
        screenName = (fm && fm.name) || (Quickshell.screens[0] && Quickshell.screens[0].name) || "";
        query = "";
        mode = modes.indexOf(m) >= 0 ? m : cfg.startMode;
        if (mode === "clipboard") refreshClip();
        open = true;
    }
    function hide() { open = false; query = ""; clipItems = []; }
    function toggle(m) {
        const want = modes.indexOf(m) >= 0 ? m : cfg.startMode;
        if (open && mode === want) hide(); else show(want);
    }
    function setMode(m) {
        if (modes.indexOf(m) < 0) return;
        mode = m; query = "";
        if (m === "clipboard") refreshClip();
    }
    function cycleMode(d) { setMode(modes[(modes.indexOf(mode) + d + modes.length) % modes.length]); }

    // called on every keystroke: a leading digit in apps mode opens the calculator
    function typed(t) {
        query = t;
        if (cfg.calcAuto && mode === "apps" && /^\s*\d/.test(t)) mode = "calc";
    }
    // keypad buttons
    function press(k) {
        if (k === "C") query = "";
        else if (k === "<") query = query.slice(0, -1);
        else if (k === "()") {
            // ")" if a bracket is open and we just typed an operand, otherwise "(" ("*(" after a number: 2() -> 2*()
            let open = 0;
            for (const ch of query) { if (ch === "(") open++; else if (ch === ")") open--; }
            const operand = /(\d|\.|\)|%|pi|e|ans)\s*$/.test(query);
            query = query + (operand ? (open > 0 ? ")" : "*(") : "(");
        }
        else if (k === "=") { const r = results[0]; if (r && r.kind === "calc") activate(r); }
        else if (/^[a-z]/.test(k)) {
            // function / constant keys: "2" then sin -> 2*sin(
            const operand = /(\d|\.|\)|%|pi|e|ans)\s*$/.test(query);
            query = query + (operand ? "*" : "") + k;
        }
        else query = query + k;
    }
    function move(d) {
        const n = results.length;
        if (n === 0) return;
        const j = sel + d;
        sel = cfg.wrapNav ? (j % n + n) % n : Math.max(0, Math.min(n - 1, j));
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle(""); }
        function apps(): void { root.toggle("apps"); }
        function clipboard(): void { root.toggle("clipboard"); }
        function opacity(): void { root.toggle("opacity"); }
        function calc(): void { root.toggle("calc"); }
        function show(mode: string): void { root.show(mode); }
        function hide(): void { root.hide(); }
    }

    // ------------------------------------------------------------------
    // Icons / app names (same lookup idea as the bar's open-apps module)
    // ------------------------------------------------------------------
    function desktopEntry(appId) {
        const id = appId ?? "";
        try { return DesktopEntries.heuristicLookup(id) ?? DesktopEntries.byId(id) ?? null; }
        catch (e) { return null; }
    }
    function iconPath(name) {
        const n = name ?? "";
        if (n.startsWith("/")) return "file://" + n;
        const p = n !== "" ? Quickshell.iconPath(n, true) : "";
        return p !== "" ? p : (Quickshell.iconPath("application-x-executable", true) || Quickshell.iconPath("image-missing"));
    }
    function iconFor(appId) {
        const e = desktopEntry(appId);
        return iconPath(e && e.icon ? e.icon : (appId ?? "").toLowerCase());
    }
    function appName(appId) {
        const e = desktopEntry(appId);
        return e && e.name ? e.name : (appId ?? "");
    }

    // ------------------------------------------------------------------
    // Matching: -1 = no match, lower = better
    // ------------------------------------------------------------------
    function rank(title, q) {
        if (q === "") return 0;
        const t = title;
        if (t.startsWith(q)) return 0;
        if (cfg.matching === "prefix") return -1;
        if (t.split(/[\s\-_.\u00b7]+/).some(w => w.startsWith(q))) return 1;
        if (cfg.matching === "words") return -1;
        if (t.indexOf(q) >= 0) return 2;
        if (cfg.matching === "contains") return -1;
        let i = 0;
        for (let k = 0; k < t.length && i < q.length; k++) if (t[k] === q[i]) i++;
        return i === q.length ? 3 : -1;
    }

    // ------------------------------------------------------------------
    // Result lists
    // ------------------------------------------------------------------

    function has(o, k) { return Object.prototype.hasOwnProperty.call(o, k); }

    // ---- unit tables (value in the category's base unit) ----
    readonly property var unitDefs: ({
        length:  { m: 1, mm: 0.001, cm: 0.01, km: 1000, "in": 0.0254, ft: 0.3048, yd: 0.9144, mi: 1609.344 },
        weight:  { mg: 0.001, g: 1, kg: 1000, t: 1000000, oz: 28.349523125, lb: 453.59237 },
        time:    { ms: 0.001, s: 1, min: 60, h: 3600, d: 86400, w: 604800 },
        storage: { b: 1, kb: 1e3, mb: 1e6, gb: 1e9, tb: 1e12, kib: 1024, mib: 1048576, gib: 1073741824, tib: 1099511627776 }
    })
    readonly property var unitAlias: ({
        meter: "m", meters: "m", metre: "m", metres: "m", kilometer: "km", kilometers: "km",
        centimeter: "cm", centimeters: "cm", millimeter: "mm", millimeters: "mm",
        inch: "in", inches: "in", foot: "ft", feet: "ft", yard: "yd", yards: "yd", mile: "mi", miles: "mi",
        gram: "g", grams: "g", kilo: "kg", kilos: "kg", pound: "lb", pounds: "lb", lbs: "lb",
        ounce: "oz", ounces: "oz", tonne: "t",
        second: "s", seconds: "s", sec: "s", minute: "min", minutes: "min", mins: "min",
        hour: "h", hours: "h", hr: "h", day: "d", days: "d", week: "w", weeks: "w",
        byte: "b", bytes: "b", celsius: "c", fahrenheit: "f", kelvin: "k"
    })

    // ---- number formatting ----
    // plain string, rounded per settings (this is what gets copied)
    function fmt(v) {
        const x = parseFloat(v.toPrecision(12));                  // kills float noise
        if (Math.abs(x) >= 1e15) return String(x);
        const d = Math.max(0, Math.min(12, cfg.calcDecimals)), f = Math.pow(10, d);
        const rf = cfg.calcRounding === "floor" ? Math.floor
                 : cfg.calcRounding === "ceil" ? Math.ceil
                 : cfg.calcRounding === "trunc" ? Math.trunc : Math.round;
        let str = (rf(parseFloat((x * f).toPrecision(12))) / f).toFixed(d);
        if (str.indexOf(".") >= 0) str = str.replace(/\.?0+$/, "");
        return str === "-0" ? "0" : str;
    }
    // adds thousands separators for display
    function group(str) {
        if (!cfg.calcSeparators) return str;
        const p = str.split(".");
        p[0] = p[0].replace(/\B(?=(\d{3})+(?!\d))/g, ",");
        return p.join(".");
    }

    // ---- unit conversion: "10 km to mi", "100 f to c" ----
    function convert(raw) {
        const m = /^(-?\d*\.?\d+)\s*([a-z\u00b0]+)(?:\s+(?:to|in)\s+|\s*->\s*)([a-z\u00b0]+)$/i.exec(raw.replace(/,/g, "."));
        if (!m) return null;
        const norm = u => { const l = u.toLowerCase().replace("\u00b0", ""); return has(unitAlias, l) ? unitAlias[l] : l; };
        const v = parseFloat(m[1]), a = norm(m[2]), b = norm(m[3]);
        const temps = ["c", "f", "k"];
        let out = null;
        if (temps.indexOf(a) >= 0 && temps.indexOf(b) >= 0) {
            const c = a === "c" ? v : a === "f" ? (v - 32) * 5 / 9 : v - 273.15;
            out = b === "c" ? c : b === "f" ? c * 9 / 5 + 32 : c + 273.15;
        } else {
            for (const cat in unitDefs) {
                const t = unitDefs[cat];
                if (has(t, a) && has(t, b)) { out = v * t[a] / t[b]; break; }
            }
        }
        if (out === null || !isFinite(out)) return null;
        const plain = fmt(out);
        return { text: group(plain) + " " + m[3], copy: plain };
    }

    // ---- calculator: + - * / % ^ ( ) and sqrt sin cos tan log ln abs, pi, e, ans (% = percent or modulo) ----
    function calc(src) {
        const s = src.toLowerCase().replace(/\s+/g, "").replace(/,/g, ".").replace(/\*\*/g, "^");
        if (!/^[0-9a-z+\-*\/%^().]+$/.test(s)) return null;
        const bare = root.mode === "calc" && (s === "pi" || s === "e" || s === "ans");   // lone constant in calc mode
        if (!bare && !/[+\-*\/%^(]/.test(s.slice(1))) return null;   // needs an operator or a call, so "8" or "firefox" is ignored
        const k = cfg.calcDegrees ? Math.PI / 180 : 1;
        const fns = {
            sqrt: Math.sqrt, abs: Math.abs, ln: Math.log, log: Math.log10,
            sin: x => Math.sin(x * k), cos: x => Math.cos(x * k), tan: x => Math.tan(x * k)
        };
        const consts = { pi: Math.PI, e: Math.E, ans: calcHist.length ? (parseFloat(calcHist[0].copy) || 0) : 0 };
        let i = 0;
        let pct = false;   // true when the term just parsed ended in a postfix %
        // does this character start an operand? ("10%3" is modulo, "10%" / "10%+5" is a percentage)
        function operandStart(c) { return c !== undefined && /[0-9a-z(.]/.test(c); }
        function add() {
            let v = mul();
            while (s[i] === "+" || s[i] === "-") {
                const o = s[i++];
                pct = false;
                const r = mul();
                const rr = pct ? v * r : r;          // "200+10%" -> 200 + 10% of 200
                v = o === "+" ? v + rr : v - rr;
            }
            return v;
        }
        function mul() {
            let v = unary();
            while (true) {
                if (s[i] === "*" || s[i] === "/") {
                    const o = s[i++]; const r = unary();
                    v = o === "*" ? v * r : v / r;
                } else if (s[i] === "%" && operandStart(s[i + 1])) {
                    i++; v = v % unary();            // modulo
                } else break;
            }
            return v;
        }
        function unary() {
            if (s[i] === "-") { i++; return -unary(); }
            if (s[i] === "+") { i++; return unary(); }
            return pow();
        }
        function pow() {
            const b = post();
            if (s[i] === "^") { i++; return Math.pow(b, unary()); }
            return b;
        }
        // postfix percent: "50%" -> 0.5
        function post() {
            let v = atom();
            pct = false;
            while (s[i] === "%" && !operandStart(s[i + 1])) { i++; v /= 100; pct = true; }
            return v;
        }
        function atom() {
            if (s[i] === "(") {
                i++; const v = add();
                if (s[i] !== ")") throw "paren";
                i++; return v;
            }
            const w = /^[a-z]+/.exec(s.slice(i));
            if (w) {
                i += w[0].length;
                if (s[i] === "(") {
                    if (!has(fns, w[0])) throw "fn";
                    i++; const a = add();
                    if (s[i] !== ")") throw "paren";
                    i++; return fns[w[0]](a);
                }
                if (!has(consts, w[0])) throw "id";
                return consts[w[0]];
            }
            const m = /^(\d+\.?\d*|\.\d+)/.exec(s.slice(i));
            if (!m) throw "num";
            i += m[0].length;
            return parseFloat(m[0]);
        }
        try {
            const v = add();
            return (i !== s.length || !isFinite(v)) ? null : v;
        } catch (e) { return null; }
    }

    // one result row for a unit conversion or a calculation (null if it's neither)
    function calcRow(raw) {
        const c = convert(raw);
        if (c) return { kind: "calc", glyph: "\uf1ec", title: "= " + c.text, sub: raw,
                        payload: { expr: raw, text: c.text, copy: c.copy } };
        const v = calc(raw);
        if (v === null) return null;
        const plain = fmt(v), text = group(plain);
        return { kind: "calc", glyph: "\uf1ec", title: "= " + text, sub: raw,
                 payload: { expr: raw, text: text, copy: plain } };
    }

    // ---- calculation history (saved when you press Enter on a result) ----
    property var calcHist: []
    FileView {
        id: calcHistFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-calc-history.json"; printErrors: false
        onLoaded: { try { const j = JSON.parse(text()); if (Array.isArray(j)) root.calcHist = j; } catch (e) {} }
    }
    function saveCalc(p) {
        const h = [p].concat(calcHist.filter(x => x.expr !== p.expr)).slice(0, 30);
        calcHist = h;
        calcHistFile.setText(JSON.stringify(h));
    }
    function removeCalcHist(it) {
        if (!it || it.kind !== "calchist") return;
        calcHist = calcHist.filter(x => x.expr !== it.payload.expr);
        calcHistFile.setText(JSON.stringify(calcHist));
    }
    function wipeCalcHist() { calcHist = []; calcHistFile.setText("[]"); }
    function calcHistResults(q) {
        return calcHist
            .filter(h => q === "" || h.expr.toLowerCase().indexOf(q) >= 0)
            .slice(0, Math.max(0, Math.min(6, cfg.calcHistRows)))
            .map(h => ({ kind: "calchist", glyph: "\uf1da", title: h.expr, sub: "= " + h.text, payload: h }));
    }
    function appResults(raw) {
        if (raw.startsWith(">")) {
            const forceTerm = raw.startsWith(">>");
            const c = raw.slice(forceTerm ? 2 : 1).trim();
            if (c === "") return [];
            // if the first word matches a desktop entry with Terminal=true (btop, htop, ncdu...), use a terminal
            const e = desktopEntry(c.split(/\s+/)[0]);
            const term = forceTerm || !!(e && e.runInTerminal);
            return [{ kind: "run", title: (term ? "Run in terminal: " : "Run: ") + c, sub: "", payload: { cmd: c, term: term } }];
        }
        if (raw.startsWith("=")) return calcHistResults(raw.slice(1).trim().toLowerCase());
        const row = calcRow(raw);
        if (row) return [row];

        const q = raw.toLowerCase();
        const out = [];
        for (const a of appIndex) {
            const r = rank(a.lower, q);
            if (r >= 0) out.push({ kind: "app", g: 1, r: r, title: a.title, lower: a.lower, sub: "", icon: a.icon, iconSrc: a.iconSrc, payload: a.payload });
        }
        if (cfg.sortMode === "recent")
            return out.sort((x, y) => x.g - y.g || x.r - y.r
                || (history[y.payload.id] ?? 0) - (history[x.payload.id] ?? 0)
                || (x.lower < y.lower ? -1 : x.lower > y.lower ? 1 : 0));
        if (cfg.sortMode === "frequent")
            return out.sort((x, y) => x.g - y.g || x.r - y.r
                || (counts[y.payload.id] ?? 0) - (counts[x.payload.id] ?? 0)
                || (history[y.payload.id] ?? 0) - (history[x.payload.id] ?? 0)
                || (x.lower < y.lower ? -1 : x.lower > y.lower ? 1 : 0));
        if (cfg.sortMode === "none") return out.sort((x, y) => x.g - y.g || x.r - y.r);
        return out.sort((x, y) => x.g - y.g || x.r - y.r || (x.lower < y.lower ? -1 : x.lower > y.lower ? 1 : 0));
    }

    readonly property var appIndex: {
        const out = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue;
            out.push({ title: e.name, lower: e.name.toLowerCase(), icon: e.icon, iconSrc: iconPath(e.icon), payload: e });
        }
        return out;
    }
    property var history: ({})
    FileView {
        id: histFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-history.json"; printErrors: false
        onLoaded: { try { root.history = JSON.parse(text()); } catch (e) {} }
    }
    // how many times each app was opened (id -> count)
    property var counts: ({})
    FileView {
        id: countsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-counts.json"; printErrors: false
        onLoaded: { try { root.counts = JSON.parse(text()); } catch (e) {} }
    }
    property var clipItems: []
    property bool clipOk: true
    function refreshClip() { if (!clipProc.running) clipProc.running = true; }
    Process {
        id: clipProc; command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const l of text.split("\n")) {
                    const i = l.indexOf("\t");
                    if (i <= 0) continue;
                    out.push({ id: l.slice(0, i), text: l.slice(i + 1) });
                    if (out.length >= cfg.clipMax) break;
                }
                root.clipItems = out;
            }
        }
        onExited: code => root.clipOk = code === 0
    }
    function clipResults(raw) {
        const q = raw.toLowerCase(), out = [];
        for (const c of clipItems) {
            if (q !== "" && c.text.toLowerCase().indexOf(q) < 0) continue;
            const img = c.text.startsWith("[[ binary data");
            out.push({
                kind: "clip", glyph: img ? "\uf03e" : "\uf0ea", payload: c.id, sub: "",
                title: img ? "Image  \u00b7  " + c.text.replace(/^\[\[ binary data\s*/, "").replace(/\s*\]\]$/, "")
                           : c.text.replace(/\s+/g, " ").trim().slice(0, 200)
            });
        }
        return out;
    }

    property real curAlpha: -1
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"; printErrors: false
        watchChanges: true; onFileChanged: reload()
        onLoaded: {
            try { const a = JSON.parse(text()).bgAlpha; if (typeof a === "number") root.curAlpha = a; }
            catch (e) {}
        }
    }
    function opacityResults(raw) {
        const out = [], step = Math.max(1, cfg.opacityStep), min = Math.max(1, cfg.opacityMin);
        for (let v = 100; v >= min; v -= step) {
            if (raw !== "" && String(v).indexOf(raw.replace("%", "")) < 0) continue;
            const cur = curAlpha >= 0 && Math.abs(v / 100 - curAlpha) < 0.005;
            out.push({ kind: "opacity", title: v + "%", sub: cur ? "current" : "", current: cur, payload: v });
        }
        return out;
    }

    // calc mode: saved calculations when empty, otherwise the same logic as apps mode
    function calcModeResults(raw) { return raw === "" ? calcHistResults("") : appResults(raw); }

    readonly property var results: {
        const raw = query.trim();
        return mode === "clipboard" ? clipResults(raw) : mode === "opacity" ? opacityResults(raw)
             : mode === "calc" ? calcModeResults(raw) : appResults(raw);
    }
    onResultsChanged: sel = 0

    // ------------------------------------------------------------------
    // Actions
    // ------------------------------------------------------------------
    function expand(p) { return p.startsWith("~") ? Quickshell.env("HOME") + p.slice(1) : p; }
    function activate(it) {
        if (!it) return;
        if (it.kind === "calchist") { query = it.payload.expr; return; }   // put it back in the input to edit
        if (it.kind !== "calc" || cfg.calcCloseOnCopy) hide();
        switch (it.kind) {
        case "app": {
            const h = Object.assign({}, history);
            h[it.payload.id] = Date.now();
            history = h;
            histFile.setText(JSON.stringify(h));
            const cn = Object.assign({}, counts);
            cn[it.payload.id] = (cn[it.payload.id] ?? 0) + 1;
            counts = cn;
            countsFile.setText(JSON.stringify(cn));
            if (it.payload.runInTerminal) {
                // Terminal=true apps (btop, htop, ncdu...) need a terminal to run in
                Quickshell.execDetached(["sh", "-c",
                    'for t in "$TERMINAL" kitty foot alacritty ghostty konsole xterm; do '
                    + 'command -v "$t" >/dev/null 2>&1 && exec "$t" -e "$@"; done',
                    "sh"].concat(it.payload.command));
            } else {
                it.payload.execute();
            }
            break;
        }
        case "window": it.payload.activate(); break;
        case "calc":
            saveCalc(it.payload);
            Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", it.payload.copy]);
            break;
        case "run":
            if (it.payload.term) {
                // same terminal lookup as Terminal=true apps ($TERMINAL first, then common ones)
                Quickshell.execDetached(["sh", "-c",
                    'for t in "$TERMINAL" kitty foot alacritty ghostty konsole xterm; do '
                    + 'command -v "$t" >/dev/null 2>&1 && exec "$t" -e "$@"; done',
                    "sh", "sh", "-c", it.payload.cmd]);
            } else {
                Quickshell.execDetached(["sh", "-c", it.payload.cmd]);
            }
            break;
        case "clip":
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", it.payload]);
            break;
        case "opacity": Quickshell.execDetached(["bash", expand(cfg.opacityScript), String(it.payload)]); break;
        }
    }
    function openSettings() { Quickshell.execDetached(["qs", "ipc", "call", "settings", "launcher"]); }
    function removeClip(it) {
        if (!it || it.kind !== "clip") return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete', "sh", it.payload]);
        clipItems = clipItems.filter(c => c.id !== it.payload);
    }
    function wipeClip() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        clipItems = [];
    }
    // deletes everything except the newest `keep` entries (cliphist list is newest first)
    readonly property int clipKeep: 20
    function trimClip(keep) {
        Quickshell.execDetached(["sh", "-c",
            'cliphist list | tail -n +"$(($1 + 1))" | cliphist delete', "sh", String(keep)]);
        clipItems = clipItems.slice(0, keep);
        sel = 0;
    }
    // deletes a clipboard or calc history row and keeps the selection where it was
    function removeEntry(it) {
        if (!it) return;
        const keep = sel;
        if (it.kind === "clip") removeClip(it);
        else if (it.kind === "calchist") removeCalcHist(it);
        else return;
        sel = Math.max(0, Math.min(keep, results.length - 1));
    }

    // ------------------------------------------------------------------
    // UI
    // ------------------------------------------------------------------
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(sc => sc.name === root.screenName) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            mask: Region { item: win.dragging ? win.contentItem : card }

            property bool dragging: false
            property bool dragMoved: false
            property real dragPx: 0
            property real dragPy: 0
            property real dragSx: 0
            property real dragSy: 0
            function dragBegin(item, mx, my) {
                const p = item.mapToItem(win.contentItem, mx, my);
                dragPx = p.x; dragPy = p.y; dragSx = cfg.offX; dragSy = cfg.offY;
                dragMoved = false;
                dragging = true;
            }
            function dragMove(item, mx, my) {
                if (!dragging) return;
                const p = item.mapToItem(win.contentItem, mx, my);
                dragMoved = true;
                // offY is relative to the full-height card, so shift to the visible card's centre
                const lift = (card.fullH - card.height) / 2;
                const snapped = snapGrid.snap(dragSx + p.x - dragPx,
                                              dragSy + p.y - dragPy - lift,
                                              card.width, card.height);
                cfg.offX = Math.round(snapped.x);
                cfg.offY = Math.round(snapped.y + lift);
            }
            function dragEnd() {
                if (!dragging) return;
                dragging = false;
                if (cfg.offX === dragSx && cfg.offY === dragSy) return;
                cfg.offX = Math.round(card.x - card.baseX);
                cfg.offY = Math.round(card.y - card.baseY);
                cfgFile.writeAdapter();
            }
            function dragReset() {
                dragging = false; cfg.offX = 0; cfg.offY = 0; cfgFile.writeAdapter();
            }

            SnapGrid {
                id: snapGrid
                active: win.dragging && win.dragMoved
                color: Theme.text
            }

            Rectangle {
                id: card
                readonly property int pad: root.s(10)
                readonly property int gap: root.s(6)
                readonly property int maxRows: Math.max(cfg.lines, cfg.typingLines)
                // tallest the card can get, counting only the parts that are actually shown
                readonly property real fullH: pad * 2 + root.s(cfg.inputH)
                    + (root.tabsShown ? root.s(12) + root.s(16) : 0)
                    + (maxRows > 0 ? root.s(12) + maxRows * root.s(cfg.itemH) + (maxRows - 1) * gap : 0)
                readonly property real baseX: (win.width - width) / 2
                readonly property real baseY: (win.height - fullH) / 2
                x: Math.max(0, Math.min(win.width - width, baseX + cfg.offX))
                y: Math.max(0, Math.min(win.height - height, baseY + cfg.offY))
                property real t: cfg.animate ? 0 : 1
                Behavior on t { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutQuad } }
                Component.onCompleted: { t = 1; input.forceActiveFocus(); }
                opacity: t
                width: root.s(cfg.width)
                height: col.implicitHeight + pad * 2
                clip: true
                // smooth bottom expand/shrink when the content height changes (tab switch, typing)
                // only enabled after the open fade-in so the initial layout settling doesn't animate
                Behavior on height {
                    enabled: cfg.animate && card.t >= 1
                    NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic }
                }
                radius: root.s(cfg.radius)
                color: cfg.syncOpacity ? Qt.alpha(Theme.bg, Theme.bgAlpha) : Theme.bg
                border.width: cfg.borderWidth; border.color: Theme.border

                // drag from the card's padding and gaps; double-click resets to center
                MouseArea {
                    anchors.fill: parent; enabled: cfg.dragEnabled
                    acceptedButtons: Qt.LeftButton
                    cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    onPressed: mouse => win.dragBegin(this, mouse.x, mouse.y)
                    onPositionChanged: mouse => win.dragMove(this, mouse.x, mouse.y)
                    onReleased: win.dragEnd()
                    onCanceled: win.dragEnd()
                    onDoubleClicked: win.dragReset()
                }
                ColumnLayout {
                    id: col
                    x: card.pad; y: card.pad; width: card.width - card.pad * 2
                    spacing: root.s(12)

                    // ---- input bar ----
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: root.s(cfg.inputH)
                        radius: root.s(cfg.radius); color: Theme.alpha(Theme.accent, cfg.inputAlpha)
                        border.width: 1; border.color: "transparent"
                        MouseArea {
                            id: inputDrag
                            anchors.fill: parent; z: 10
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.IBeamCursor
                            property real downX: 0
                            property real downY: 0
                            property bool moved: false
                            onPressed: mouse => {
                                moved = false;
                                if (mouse.button !== Qt.LeftButton || !cfg.dragEnabled) return;
                                downX = mouse.x; downY = mouse.y;
                                win.dragBegin(inputDrag, mouse.x, mouse.y);
                            }
                            onPositionChanged: mouse => {
                                if (!win.dragging) return;
                                if (Math.abs(mouse.x - downX) + Math.abs(mouse.y - downY) > 4) moved = true;
                                if (moved) win.dragMove(inputDrag, mouse.x, mouse.y);
                            }
                            onReleased: mouse => {
                                win.dragEnd();
                                if (!moved && mouse.button === Qt.LeftButton) {
                                    input.forceActiveFocus();
                                    input.cursorPosition = input.positionAt(inputDrag.mapToItem(input, mouse.x, mouse.y).x);
                                }
                            }
                            onCanceled: win.dragEnd()
                            onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) win.dragReset(); }
                            onClicked: mouse => { if (mouse.button === Qt.RightButton) root.openSettings(); }
                        }
                        // ---- RAD / DEG toggle (calc mode only) ----
                        Row {
                            visible: root.mode === "calc"
                            z: 20   // above the input bar's drag area so it receives clicks
                            anchors.right: parent.right; anchors.rightMargin: root.s(15)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.s(6)
                            Repeater {
                                model: [{ k: "RAD", deg: false }, { k: "DEG", deg: true }]
                                delegate: Text {
                                    id: angle
                                    required property var modelData
                                    readonly property bool cur: cfg.calcDegrees === modelData.deg
                                    text: modelData.k
                                    color: cur ? Theme.accent : Theme.textDim
                                    opacity: cur ? 1 : (angleMa.containsMouse ? 0.85 : 0.5)
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(9)
                                    font.bold: cur; font.letterSpacing: 1
                                    MouseArea {
                                        id: angleMa
                                        anchors.fill: parent; anchors.margins: -root.s(3)
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            cfg.calcDegrees = angle.modelData.deg;
                                            cfgFile.writeAdapter();
                                            input.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                        // ---- trim clipboard button (clipboard mode only): click twice to confirm ----
                        Text {
                            id: trimBtn
                            property bool armed: false
                            visible: root.mode === "clipboard"
                            z: 20   // above the input bar's drag area so it receives clicks
                            anchors.right: parent.right; anchors.rightMargin: root.s(15)
                            anchors.verticalCenter: parent.verticalCenter
                            text: armed ? "SURE?" : "TRIM TO " + root.clipKeep
                            color: armed || trimMa.containsMouse ? Theme.accent : Theme.textDim
                            opacity: armed || trimMa.containsMouse ? 1 : 0.5
                            font.family: Theme.fontFamily; font.pixelSize: root.s(9)
                            font.bold: armed; font.letterSpacing: 1
                            Timer { id: trimTimer; interval: 2500; onTriggered: trimBtn.armed = false }
                            MouseArea {
                                id: trimMa
                                anchors.fill: parent; anchors.margins: -root.s(3)
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (trimBtn.armed) {
                                        trimTimer.stop(); trimBtn.armed = false;
                                        root.trimClip(root.clipKeep);
                                    } else {
                                        trimBtn.armed = true; trimTimer.restart();
                                    }
                                    input.forceActiveFocus();
                                }
                            }
                        }
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: root.s(15)
                            // leave room for the RAD / DEG toggle in calc mode
                            anchors.rightMargin: root.s(15) + (root.mode === "calc" ? root.s(52) : root.mode === "clipboard" ? root.s(80) : 0)
                            spacing: root.s(12)
                            Text {
                                text: root.modeGlyphs[root.mode]; color: Theme.accent; opacity: cfg.iconAlpha
                                font.family: Theme.iconFont; font.pixelSize: root.s(14)
                                Layout.alignment: Qt.AlignVCenter
                            }
                            Item {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                TextInput {
                                    id: input
                                    anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter
                                    horizontalAlignment: cfg.centerInput ? TextInput.AlignHCenter : TextInput.AlignLeft
                                    color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                    clip: true; focus: true
                                    onTextChanged: root.typed(text)
                                    Keys.onPressed: e => {
                                        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                                        const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
                                        e.accepted = true;
                                        if (e.key === Qt.Key_Escape) root.hide();
                                        else if (e.key === Qt.Key_Down || (ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N))) root.move(root.cols);
                                        else if (e.key === Qt.Key_Up || (ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P))) root.move(-root.cols);
                                        else if (e.key === Qt.Key_Right && root.cols > 1) root.move(1);
                                        else if (e.key === Qt.Key_Left && root.cols > 1) root.move(-1);
                                        else if (ctrl && e.key === Qt.Key_L) root.move(1);
                                        else if (ctrl && e.key === Qt.Key_H) root.move(-1);
                                        else if (e.key === Qt.Key_PageDown) root.move(Math.max(1, root.visibleRows) * root.cols);
                                        else if (e.key === Qt.Key_PageUp) root.move(-Math.max(1, root.visibleRows) * root.cols);
                                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.activate(root.results[root.sel]);
                                        else if (e.key === Qt.Key_Tab) root.cycleMode(1);
                                        else if (e.key === Qt.Key_Backtab) root.cycleMode(-1);
                                        else if (e.key === Qt.Key_Delete && root.mode === "clipboard")
                                            shift && ctrl ? root.wipeClip() : root.removeEntry(root.results[root.sel]);
                                        else if (e.key === Qt.Key_Delete && root.results[root.sel] && root.results[root.sel].kind === "calchist")
                                            shift && ctrl ? root.wipeCalcHist() : root.removeEntry(root.results[root.sel]);
                                        else e.accepted = false;
                                    }
                                }
                                Text {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: cfg.centerInput ? Text.AlignHCenter : Text.AlignLeft
                                    visible: input.text === "" && cfg.placeholder !== ""
                                    text: cfg.placeholder; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                }
                                Connections {
                                    target: root
                                    function onQueryChanged() {
                                        if (input.text !== root.query) { input.text = root.query; input.cursorPosition = input.length; }
                                    }
                                }
                            }
                        }
                    }

                    // ---- results ----
                    GridView {
                        id: list
                        Layout.fillWidth: true
                        visible: root.visibleRows > 0
                        Layout.rightMargin: -card.gap
                        cellWidth: Math.floor(width / root.cols)
                        cellHeight: root.s(cfg.itemH) + card.gap
                        Layout.preferredHeight: root.visibleRows * cellHeight - card.gap
                        model: root.results; clip: true
                        boundsBehavior: Flickable.StopAtBounds; highlightMoveDuration: 0; reuseItems: true
                        Connections {
                            target: root
                            function onSelChanged() {
                                // scroll only if the row itself (not the gap under it) is out of view
                                const top = Math.floor(root.sel / root.cols) * list.cellHeight;
                                const bottom = top + root.s(cfg.itemH);
                                if (top < list.contentY) list.contentY = top;
                                else if (bottom > list.contentY + list.height) list.contentY = bottom - list.height;
                            }
                        }
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.sel
                            readonly property bool iconKind: modelData.kind === "app" || modelData.kind === "window"
                            readonly property bool isHistory: modelData.kind === "clip" || modelData.kind === "calchist"
                            width: list.cellWidth - card.gap; height: root.s(cfg.itemH)
                            radius: root.s(cfg.radius)
                            color: selected ? Theme.alpha(Theme.accent, 0.10) : "transparent"
                            border.width: selected ? 1 : 0; border.color: Theme.alpha(Theme.accent, 0.5)
                            RowLayout {
                                z: 1
                                anchors.fill: parent; anchors.leftMargin: root.s(14); anchors.rightMargin: root.s(14)
                                spacing: root.s(14)
                                Item {
                                    visible: cfg.showIcons && (row.iconKind || row.modelData.glyph !== undefined)
                                    opacity: cfg.iconAlpha
                                    Layout.preferredWidth: root.s(cfg.iconSize); Layout.preferredHeight: root.s(cfg.iconSize)
                                    Layout.alignment: Qt.AlignVCenter
                                    Image {
                                        id: iconImg
                                        anchors.fill: parent; visible: row.iconKind && cfg.iconColor !== "accent"
                                        asynchronous: true; cache: true; smooth: true; fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(root.s(cfg.iconSize), root.s(cfg.iconSize))
                                        source: row.iconKind ? row.modelData.iconSrc : ""
                                    }
                                    MultiEffect {
                                        anchors.fill: parent; source: iconImg
                                        visible: row.iconKind && cfg.iconColor === "accent"
                                        colorization: 1.0
                                        colorizationColor: IconTune.color("tasks", row.selected ? "taskActive" : "normal")
                                        opacity: row.selected ? 1 : 0.5
                                    }
                                    Text {
                                        anchors.centerIn: parent; visible: !row.iconKind
                                        text: row.modelData.glyph ?? ""; color: row.selected ? Theme.accent : Theme.textDim
                                        font.family: Theme.iconFont; font.pixelSize: root.s(cfg.iconSize * 0.6)
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
                                    text: row.modelData.title; textFormat: Text.PlainText; elide: Text.ElideRight
                                    color: row.selected || row.modelData.current ? Theme.accent : Theme.text
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                    font.bold: row.modelData.current === true
                                }
                                Text {
                                    visible: (row.modelData.sub ?? "") !== ""
                                    text: row.modelData.sub; textFormat: Text.PlainText; color: Theme.textDim
                                    Layout.maximumWidth: parent.width * 0.4; elide: Text.ElideRight
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(11)
                                }
                                Item {
                                    visible: row.isHistory
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22)
                                    Layout.alignment: Qt.AlignVCenter
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uea81"
                                        color: trashMa.containsMouse ? Theme.accent : Theme.textDim
                                        opacity: trashMa.containsMouse ? 1 : (row.selected ? 0.8 : 0.35)
                                        font.family: Theme.iconFont; font.pixelSize: root.s(13)
                                    }
                                    MouseArea {
                                        id: trashMa
                                        anchors.fill: parent; hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: if (cfg.hoverSelect) root.sel = row.index
                                        onClicked: root.removeEntry(row.modelData)
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onEntered: if (cfg.hoverSelect) root.sel = row.index
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (row.isHistory) root.removeEntry(row.modelData);
                                        else root.openSettings();
                                    }
                                    else root.activate(row.modelData);
                                }
                            }
                        }
                        Text {
                            anchors.centerIn: parent; visible: root.results.length === 0
                            color: Theme.textDim; font.family: Theme.fontFamily; font.pixelSize: root.s(12)
                            text: root.mode === "clipboard"
                                  ? (root.clipOk ? "Clipboard history is empty" : "cliphist not found")
                                  : root.mode === "opacity" ? "No matching value"
                                  : root.mode === "calc" ? "Type a calculation" : "No results"
                        }
                    }

                    // ---- calculator keypad (calc mode): flat, no borders ----
                    GridLayout {
                        Layout.fillWidth: true
                        visible: root.mode === "calc"
                        columns: 4 
                        rowSpacing: 0
                        columnSpacing: 0
                        Repeater {
                            model: ["pi", "e", "sqrt(", "ln(", "sin(", "cos(", "tan(", "log(",
                                    "C", "()", "%", "ans", "7", "8", "9", "/", "4", "5", "6", "*",
                                    "1", "2", "3", "-", "0", ".", "=", "+"]
                            delegate: Item {
                                id: key
                                required property string modelData
                                readonly property bool accent: modelData === "ans" || "C()%*/-+=".indexOf(modelData) >= 0
                                Layout.fillWidth: true; Layout.preferredWidth: 1
                                Layout.preferredHeight: root.s(28)
                                Rectangle {
                                    anchors.fill: parent; radius: root.s(cfg.radius)
                                    color: keyMa.containsMouse ? Theme.alpha(Theme.accent2, 0.10) : "transparent"
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: root.keyLabels[key.modelData] ?? key.modelData
                                    color: key.accent ? Theme.accent2 : Theme.text
                                    opacity: keyMa.containsMouse ? 1 : 0.8
                                    font.family: Theme.fontFamily
                                    font.pixelSize: root.s(14)
                                }
                                MouseArea {
                                    id: keyMa; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.press(key.modelData); input.forceActiveFocus(); }
                                }
                            }
                        }
                    }
                    // ---- mode tabs (optional): minimal footer, no border / background ----
                    RowLayout {
                        Layout.fillWidth: true; Layout.preferredHeight: root.s(16)
                        visible: root.tabsShown; spacing: root.s(10)
                        Repeater {
                            model: root.modes
                            delegate: Item {
                                id: tab
                                required property string modelData
                                readonly property bool cur: modelData === root.mode
                                Layout.fillWidth: true; Layout.fillHeight: true

                                Row {
                                    anchors.centerIn: parent; spacing: root.s(5)
                                    opacity: tab.cur ? 1 : (tabMa.containsMouse ? 0.85 : 0.5)
                                    Text {
                                        visible: cfg.tabIcons
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.modeGlyphs[tab.modelData]
                                        color: tab.cur ? Theme.accent : Theme.textDim
                                        font.family: Theme.iconFont; font.pixelSize: root.s(9)
                                    }
                                    Text {
                                        visible: cfg.tabText
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.modeLabels[tab.modelData]
                                        color: tab.cur ? Theme.accent : Theme.textDim
                                        font.family: Theme.fontFamily; font.pixelSize: root.s(9)
                                        font.letterSpacing: 1
                                    }
                                    // extra info: number of results in the active tab
                                    Text {
                                        visible: cfg.tabCount && tab.cur
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (cfg.tabIcons || cfg.tabText ? "\u00b7 " : "") + root.results.length
                                        color: Theme.textDim
                                        font.family: Theme.fontFamily; font.pixelSize: root.s(9)
                                    }
                                }
                                MouseArea {
                                    id: tabMa; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.setMode(tab.modelData); input.forceActiveFocus(); }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
