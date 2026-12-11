import qs.osd
import qs.components
import qs
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: page

    property var monitors: []
    property var savedState: ({})
    // Name of the monitor the user picked as MAIN. Stored separately from the layout, so
    // changing it never moves a monitor and moving a monitor never un-sets it.
    property string mainName: ""
    // Monitor whose settings card is shown (clicked in the preview). Falls back to the first active one.
    property string selectedName: ""
    // True while the "identify" number overlay is shown on every screen.
    property bool identifying: false
    // Zoom of the arrangement preview (1 = fit to the panel).
    property real previewZoom: 1
    // Raw hyprctl JSON of the last refresh; an unchanged refresh skips rebuilding every delegate.
    property string lastMonitorsJson: ""
    property real marginLeft: 0
    property real marginRight: 10
    property real marginTop: 0
    property real marginBottom: 0
    signal searchFocusReleased()
    signal closeRequested()
    // Slider bounds only. Hyprland's own scale limits were not verified.
    property real scaleMin: 0.5
    property real scaleMax: 3.0
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"
    readonly property var activeMonitors: monitors.filter(m => !m.disabled)

    // hyprctl reports "none" (or nothing) for a monitor that is not mirroring another one.
    function isMirrored(m) {
        const v = m ? m.mirrorOf : undefined
        return v !== undefined && v !== null && v !== "" && v !== "none" && v !== -1 && v !== "-1"
    }
    // Name of the monitor `mon` mirrors. hyprctl may report a name or a numeric id.
    function mirrorName(mon) {
        if (!isMirrored(mon)) return ""
        const v = String(mon.mirrorOf)
        if (monitors.some(m => m.name === v)) return v
        const t = monitors.find(m => String(m.id) === v)
        return t ? t.name : ""
    }

    // Active monitors that own a place in the layout (mirrors have none), mirrors, and off monitors.
    readonly property var layoutMonitors: activeMonitors.filter(m => !isMirrored(m))
    readonly property var sideMonitors: monitors.filter(m => m.disabled || isMirrored(m))

    // The monitor shown as MAIN: the saved choice if it is still active, otherwise the
    // monitor at 0x0 (the old behaviour), otherwise the first active one.
    readonly property string effectiveMainName: {
        const act = activeMonitors
        if (act.length === 0) return ""
        if (mainName !== "" && act.some(m => m.name === mainName)) return mainName
        const origin = act.find(m => m.x === 0 && m.y === 0)
        return origin ? origin.name : act[0].name
    }

    // The preferred main monitor even while it is switched off (used by the project modes).
    readonly property string homeName:
        (mainName !== "" && monitors.some(m => m.name === mainName)) ? mainName : effectiveMainName

    readonly property var selectedMon:
        monitors.find(m => m.name === selectedName) || activeMonitors[0] || monitors[0]

    // Current project mode: "main", "second", "duplicate", "extend" or "" (single monitor).
    readonly property string projectionMode: {
        if (monitors.length < 2) return ""
        if (monitors.some(m => !m.disabled && isMirrored(m))) return "duplicate"
        if (activeMonitors.length >= 2) return "extend"
        if (activeMonitors.length === 1) return activeMonitors[0].name === homeName ? "main" : "second"
        return ""
    }

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
    }

    FileView {
        id: displayFile
        path: page.stateDir + "/display.json"
        blockLoading: true
    }

    FileView {
        id: displayLua
        path: page.stateDir + "/display.lua"
    }

    function loadState() {
        try {
            const saved = JSON.parse(displayFile.text())
            if (saved && typeof saved.monitors === "object" && saved.monitors !== null) {
                savedState = saved.monitors
            }
            if (saved && typeof saved.main === "string") mainName = saved.main
        } catch (error) {}

        // Rewrite stale scales (e.g. an old rounded 1.06) that would trigger "Invalid scale".
        let dirty = false
        const fixed = {}
        for (const name of Object.keys(savedState)) {
            const e = Object.assign({}, savedState[name])
            if (typeof e.mode === "string" && typeof e.scale === "number") {
                const s = scaleForMode(e.mode, null, e.scale)
                if (Math.abs(s - e.scale) > 1e-9) { e.scale = s; dirty = true }
            }
            fixed[name] = e
        }
        if (dirty) { savedState = fixed; stateSaveTimer.restart() }
    }

    function luaFileText() {
        const lines = []
        const offNames = []
        const names = Object.keys(savedState)
        for (let i = 0; i < names.length; i++) {
            const entry = savedState[names[i]]
            if (!entry) continue
            // Disabled monitors are written below, guarded by a "is another screen connected" check.
            if (entry.disabled === true) { offNames.push(names[i]); continue }
            if (typeof entry.mode !== "string") continue
            lines.push(monitorLua({ name: names[i] }, {
                mode: entry.mode,
                position: typeof entry.position === "string" ? entry.position : "auto",
                scale: typeof entry.scale === "number" ? scaleForMode(entry.mode, null, entry.scale) : 1,
                transform: typeof entry.transform === "number" ? entry.transform : 0,
                mirror: typeof entry.mirror === "string" ? entry.mirror : "",
                disabled: false
            }))
        }
        if (offNames.length > 0) {
            const set = offNames.map(n => "[\"" + luaString(n) + "\"] = true").join(", ")
            lines.push("local off = { " + set + " }")
            lines.push("local function other_screen_connected()")
            lines.push("    local ok, p = pcall(io.popen, \"grep -l '^connected' /sys/class/drm/card*-*/status 2>/dev/null\")")
            lines.push("    if not ok or not p then return false end")
            lines.push("    local found = false")
            lines.push("    for path in p:lines() do")
            lines.push("        local name = path:match(\"card%d+%-(.+)/status$\")")
            lines.push("        if name and not off[name] then found = true end")
            lines.push("    end")
            lines.push("    p:close()")
            lines.push("    return found")
            lines.push("end")
            lines.push("if other_screen_connected() then")
            for (let i = 0; i < offNames.length; i++)
                lines.push("    hl.monitor({ output = \"" + luaString(offNames[i]) + "\", disabled = true })")
            lines.push("end")
        }
        return lines.join("\n") + "\n"
    }

    Timer {
        id: stateSaveTimer
        interval: 300
        onTriggered: {
            try {
                displayFile.setText(JSON.stringify({ monitors: page.savedState, main: page.mainName }, null, 2))
                displayLua.setText(page.luaFileText())
            } catch (error) {}
        }
    }

    function monitorPosition(mon) {
        return page.activeMonitors.length <= 1 ? "auto" : mon.x + "x" + mon.y
    }

    function rememberMonitor(mon, fields) {
        if (!mon || !mon.name) return
        const base = typeof mon.transform === "number" ? { transform: mon.transform } : {}
        const next = Object.assign({}, savedState)
        next[mon.name] = Object.assign({}, next[mon.name] || {}, base, fields)
        savedState = next
        stateSaveTimer.restart()
    }

    Process {
        id: pReset
        onExited: exitCode => {
            refreshTimer.restart()
            lateRefreshTimer.restart()
        }
    }

    function resetToConfig() {
        stateSaveTimer.stop()
        savedState = ({})
        mainName = ""
        pReset.command = [
            "sh", "-c",
            "rm -f '" + page.stateDir + "/display.json' '" + page.stateDir + "/display.lua'; hyprctl reload"
        ]
        pReset.running = true
    }

    function monitorMode(mon) { return mon.width + "x" + mon.height + "@" + mon.refreshRate.toFixed(2) }

    function luaString(value) { return String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") }

    function monitorLua(mon, options = {}) {
        const values = ["output = \"" + luaString(mon.name) + "\""]
        if (options.mode !== undefined) values.push("mode = \"" + luaString(options.mode) + "\"")
        if (options.position !== undefined) values.push("position = \"" + luaString(options.position) + "\"")
        if (options.scale !== undefined) values.push("scale = " + options.scale)
        // Hyprland resets transform to 0 when a rule omits it, so always send the current one with a mode.
        const transform = options.transform !== undefined
            ? options.transform
            : (options.mode !== undefined && typeof mon.transform === "number" ? mon.transform : undefined)
        if (transform !== undefined) values.push("transform = " + transform)
        // A mirroring monitor keeps mirroring when it is re-applied (scale, rotation, ...) unless
        // the caller passes mirror: "" explicitly. Rules that omit it are assumed to reset it.
        const mirror = options.mirror !== undefined
            ? options.mirror
            : (options.disabled === true ? "" : mirrorName(mon))
        if (mirror !== "") values.push("mirror = \"" + luaString(mirror) + "\"")
        if (options.disabled !== undefined) values.push("disabled = " + options.disabled)
        return "hl.monitor({" + values.join(",") + "})"
    }

    function evalCmd(mon, options) { return "hyprctl eval '" + monitorLua(mon, options) + "'" }

    function isMain(mon) {
        return !mon.disabled && mon.name === page.effectiveMainName
    }

    // Logs hyprctl output so failed rules are visible in the quickshell terminal,
    // and refreshes twice because a re-enabled monitor needs a moment to modeset.
    Process {
        id: pShell
        stdout: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.log("[display] hyprctl:", text.trim())
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[display] hyprctl error:", text.trim())
        }
        onExited: exitCode => {
            refreshTimer.restart()
            lateRefreshTimer.restart()
        }
    }

    function runShell(cmds) {
        if (cmds.length === 0) return
        pShell.command = ["sh", "-c", cmds.join("; ")]
        pShell.running = true
    }

    // Hyprland applies each rule immediately, so any intermediate step that lands a monitor
    // on top of another one triggers the "monitor layout is set up incorrectly" warning.
    // With 2+ monitors, first park them all to the right of the current layout, then place
    // them at their final positions. Nothing overlaps at any step.
    // Valid scales give whole logical sizes; the small tolerance only absorbs float noise
    // from the scale reported by hyprctl, while Math.ceil still protects against real
    // sub-pixel overlap.
    // Transforms 1 and 3 (and 5 and 7) rotate by 90 degrees, which swaps width and height.
    function swapsAxes(t) { return (t & 1) === 1 }
    function logicalWidthFor(mon, t) {
        return Math.ceil((swapsAxes(t) ? mon.height : mon.width) / mon.scale - 0.01)
    }
    function logicalHeightFor(mon, t) {
        return Math.ceil((swapsAxes(t) ? mon.width : mon.height) / mon.scale - 0.01)
    }
    function logicalWidth(mon) { return logicalWidthFor(mon, mon.transform || 0) }
    function logicalHeight(mon) { return logicalHeightFor(mon, mon.transform || 0) }

    // Lays the given monitors out left to right starting at 0x0. Only used when the monitor
    // at the origin is disabled, so the remaining ones close the gap.
    function layoutCommands(ordered) {
        const cmds = []

        if (ordered.length > 1) {
            let parkX = 0
            for (let i = 0; i < ordered.length; i++)
                parkX = Math.max(parkX, ordered[i].x + logicalWidth(ordered[i]))
            for (let i = 0; i < ordered.length; i++) {
                const m = ordered[i]
                cmds.push("hyprctl eval '" + monitorLua(m, { mode: monitorMode(m), position: parkX + "x0", scale: fixedScale(m) }) + "'")
                parkX += logicalWidth(m)
            }
        }

        let x = 0
        for (let i = 0; i < ordered.length; i++) {
            const m = ordered[i]
            const mode = monitorMode(m)
            const pos = x + "x0"
            rememberMonitor(m, { mode: mode, scale: fixedScale(m), position: pos, disabled: false })
            cmds.push("hyprctl eval '" + monitorLua(m, { mode: mode, position: pos, scale: fixedScale(m) }) + "'")
            x += logicalWidth(m)
        }
        if (ordered.length > 0) cmds.push("hyprctl dispatch focusmonitor '" + ordered[0].name + "'")
        return cmds
    }

    // MAIN is a preference, not a position: the layout is left exactly as the user arranged it.
    function setMainMonitor(main) {
        if (!main || !main.name || main.disabled) return
        mainName = main.name
        stateSaveTimer.restart()
        runShell(["hyprctl dispatch focusmonitor '" + main.name + "'"])
    }

    // ---- Preview drag & drop ------------------------------------------------------------

    function rectsOverlap(ax, ay, aw, ah, bx, by, bw, bh) {
        return ax < bx + bw && bx < ax + aw && ay < by + bh && by < ay + ah
    }

    // Where a monitor dropped at (x, y) ends up: flush against the nearest edge of another
    // monitor (never overlapping any), with its top/left or bottom/right edge aligned when
    // close. Returns null when no valid spot exists.
    function snapDrop(mon, x, y) {
        const others = layoutMonitors.filter(m => m.name !== mon.name)
        if (others.length === 0) return null
        const w = logicalWidth(mon)
        const h = logicalHeight(mon)
        const tol = 80
        const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v))
        const cands = []

        for (let i = 0; i < others.length; i++) {
            const o = others[i]
            const ow = logicalWidth(o)
            const oh = logicalHeight(o)

            // left of / right of: free vertical offset, at least 1px shared edge
            const sideXs = [o.x - w, o.x + ow]
            for (let k = 0; k < 2; k++) {
                let cy = clamp(y, o.y - h + 1, o.y + oh - 1)
                if (Math.abs(cy - o.y) < tol) cy = o.y
                else if (Math.abs(cy + h - (o.y + oh)) < tol) cy = o.y + oh - h
                cands.push({ x: sideXs[k], y: cy })
            }
            // above / below: free horizontal offset
            const sideYs = [o.y - h, o.y + oh]
            for (let k = 0; k < 2; k++) {
                let cx = clamp(x, o.x - w + 1, o.x + ow - 1)
                if (Math.abs(cx - o.x) < tol) cx = o.x
                else if (Math.abs(cx + w - (o.x + ow)) < tol) cx = o.x + ow - w
                cands.push({ x: cx, y: sideYs[k] })
            }
        }

        let best = null
        let bestD = Infinity
        for (let i = 0; i < cands.length; i++) {
            const c = cands[i]
            let ok = true
            for (let j = 0; j < others.length; j++) {
                const o = others[j]
                if (rectsOverlap(c.x, c.y, w, h, o.x, o.y, logicalWidth(o), logicalHeight(o))) { ok = false; break }
            }
            if (!ok) continue
            const d = (c.x - x) * (c.x - x) + (c.y - y) * (c.y - y)
            if (d < bestD) { best = c; bestD = d }
        }
        return best
    }

    // Drop handler for the preview. Returns true when a change was applied.
    function dropMonitor(mon, x, y) {
        if (!mon || mon.disabled) return false
        const spot = snapDrop(mon, x, y)
        if (!spot) return false
        return applyPositions(layoutMonitors.map(m => ({
            mon: m,
            x: m.name === mon.name ? spot.x : m.x,
            y: m.name === mon.name ? spot.y : m.y
        })))
    }

    // Applies new positions: shifts the layout so the top-left monitor sits at 0x0, touches
    // only monitors whose position changes, and parks them to the right first when several
    // change so nothing overlaps at any step. Returns false when nothing changed.
    function applyPositions(layout) {
        let minX = Infinity
        let minY = Infinity
        for (let i = 0; i < layout.length; i++) {
            minX = Math.min(minX, layout[i].x)
            minY = Math.min(minY, layout[i].y)
        }

        const changed = []
        let parkX = 0
        for (let i = 0; i < layout.length; i++) {
            const l = layout[i]
            l.x -= minX
            l.y -= minY
            parkX = Math.max(parkX, l.x + logicalWidth(l.mon))
            if (l.x !== l.mon.x || l.y !== l.mon.y) changed.push(l)
        }
        if (changed.length === 0) return false

        const cmds = []
        if (changed.length > 1) {
            for (let i = 0; i < changed.length; i++) {
                const m = changed[i].mon
                cmds.push("hyprctl eval '" + monitorLua(m, { mode: monitorMode(m), position: parkX + "x0", scale: fixedScale(m) }) + "'")
                parkX += logicalWidth(m)
            }
        }
        const byName = {}
        for (let i = 0; i < layout.length; i++) {
            const l = layout[i]
            byName[l.mon.name] = l
            rememberMonitor(l.mon, { mode: monitorMode(l.mon), scale: fixedScale(l.mon), position: l.x + "x" + l.y, disabled: false })
        }
        for (let i = 0; i < changed.length; i++) {
            const l = changed[i]
            const m = l.mon
            cmds.push("hyprctl eval '" + monitorLua(m, { mode: monitorMode(m), position: l.x + "x" + l.y, scale: fixedScale(m) }) + "'")
        }

        // Optimistic update so the preview shows the new arrangement before hyprctl is re-read.
        page.lastMonitorsJson = ""
        page.monitors = page.monitors.map(m => byName[m.name]
            ? Object.assign({}, m, { x: byName[m.name].x, y: byName[m.name].y })
            : m)

        runShell(cmds)
        return true
    }

    // ---- Project modes (Windows-style) --------------------------------------------------

    // Mode / scale / transform to use when (re)enabling a monitor. A disabled monitor reports
    // no useful size, so the saved entry is used for it.
    function specFor(mon) {
        if (!mon.disabled)
            return { mode: monitorMode(mon), scale: fixedScale(mon), transform: mon.transform || 0 }
        const e = savedState[mon.name] || {}
        const mode = typeof e.mode === "string" ? e.mode : "preferred"
        return {
            mode: mode,
            scale: scaleForMode(mode, mon, typeof e.scale === "number" ? e.scale : 1),
            transform: typeof e.transform === "number" ? e.transform : 0
        }
    }

    // Only `keepName` stays on (at 0x0); every other active monitor is switched off.
    function onlyMonitor(keepName) {
        const keep = monitors.find(m => m.name === keepName)
        if (!keep) return
        if (activeMonitors.length === 1 && activeMonitors[0].name === keepName && !isMirrored(keep)) return
        if (mainName === "") mainName = homeName

        const s = specFor(keep)
        const cmds = []
        rememberMonitor(keep, { mode: s.mode, scale: s.scale, position: "0x0", transform: s.transform, disabled: false, mirror: "" })
        // The kept monitor is enabled first so there is always a screen.
        cmds.push(evalCmd(keep, { mode: s.mode, position: "0x0", scale: s.scale, transform: s.transform, mirror: "", disabled: false }))

        for (let i = 0; i < monitors.length; i++) {
            const m = monitors[i]
            if (m.name === keepName || m.disabled) continue
            rememberMonitor(m, { mode: monitorMode(m), scale: fixedScale(m), disabled: true, mirror: "" })
            cmds.push(evalCmd(m, { disabled: true }))
        }
        cmds.push("hyprctl dispatch focusmonitor '" + keepName + "'")
        runShell(cmds)
    }

    function mainOnly() { onlyMonitor(homeName) }

    // The selected monitor if it is not the main one, otherwise the first other monitor.
    function secondOnly() {
        const sel = selectedMon
        const target = (sel && sel.name !== homeName) ? sel : monitors.find(m => m.name !== homeName)
        if (target) onlyMonitor(target.name)
    }

    // Every other monitor mirrors the main one.
    function duplicateDisplays() {
        const home = monitors.find(m => m.name === homeName)
        if (!home || monitors.length < 2 || projectionMode === "duplicate") return
        if (mainName === "") mainName = homeName

        const cmds = []
        const hs = specFor(home)
        rememberMonitor(home, { mode: hs.mode, scale: hs.scale, position: "0x0", transform: hs.transform, disabled: false, mirror: "" })
        cmds.push(evalCmd(home, { mode: hs.mode, position: "0x0", scale: hs.scale, transform: hs.transform, mirror: "", disabled: false }))

        for (let i = 0; i < monitors.length; i++) {
            const m = monitors[i]
            if (m.name === homeName) continue
            const s = specFor(m)
            rememberMonitor(m, { mode: s.mode, scale: s.scale, transform: s.transform, disabled: false, mirror: homeName })
            cmds.push(evalCmd(m, { mode: s.mode, position: "auto", scale: s.scale, transform: s.transform, mirror: homeName, disabled: false }))
        }
        cmds.push("hyprctl dispatch focusmonitor '" + homeName + "'")
        runShell(cmds)
    }

    // Switches every monitor on and stops mirroring. Monitors that were off or mirrored are
    // placed with "auto" (to the right of the others); the rest keep their position.
    function extendDisplays() {
        const need = monitors.filter(m => m.disabled || isMirrored(m))
        if (need.length === 0) return
        const cmds = []
        for (let i = 0; i < need.length; i++) {
            const m = need[i]
            const s = specFor(m)
            rememberMonitor(m, { mode: s.mode, scale: s.scale, position: "auto", transform: s.transform, disabled: false, mirror: "" })
            cmds.push(evalCmd(m, { mode: s.mode, position: "auto", scale: s.scale, transform: s.transform, mirror: "", disabled: false }))
        }
        runShell(cmds)
    }

    function identify() {
        identifying = true
        identifyTimer.restart()
    }

    // Rotate a monitor. Rotating changes its footprint, so monitors to its right or below
    // are shifted by the size difference to avoid overlap. Changed monitors are parked first.
    function setTransform(mon, t) {
        if (!mon || !mon.name || mon.disabled) return
        const cur = mon.transform || 0
        if (cur === t) return

        const dw = logicalWidthFor(mon, t) - logicalWidthFor(mon, cur)
        const dh = logicalHeightFor(mon, t) - logicalHeightFor(mon, cur)
        const oldRight = mon.x + logicalWidthFor(mon, cur)
        const oldBottom = mon.y + logicalHeightFor(mon, cur)

        const layout = page.activeMonitors.map(m => {
            const isTarget = m.name === mon.name
            return {
                mon: m,
                transform: isTarget ? t : (m.transform || 0),
                x: !isTarget && m.x >= oldRight ? m.x + dw : m.x,
                y: !isTarget && m.y >= oldBottom ? m.y + dh : m.y,
                force: isTarget
            }
        })

        const changed = layout.filter(l => l.force || l.x !== l.mon.x || l.y !== l.mon.y)

        const cmds = []
        if (changed.length > 1) {
            let parkX = 0
            for (let i = 0; i < layout.length; i++)
                parkX = Math.max(parkX, layout[i].x + logicalWidthFor(layout[i].mon, layout[i].transform))
            for (let i = 0; i < changed.length; i++) {
                const l = changed[i]
                cmds.push("hyprctl eval '" + monitorLua(l.mon, {
                    mode: monitorMode(l.mon), position: parkX + "x0",
                    scale: fixedScale(l.mon), transform: l.transform }) + "'")
                parkX += logicalWidthFor(l.mon, l.transform)
            }
        }

        for (let i = 0; i < layout.length; i++) {
            const l = layout[i]
            rememberMonitor(l.mon, {
                mode: monitorMode(l.mon), scale: fixedScale(l.mon),
                position: l.x + "x" + l.y, transform: l.transform, disabled: false })
        }
        for (let i = 0; i < changed.length; i++) {
            const l = changed[i]
            cmds.push("hyprctl eval '" + monitorLua(l.mon, {
                mode: monitorMode(l.mon), position: l.x + "x" + l.y,
                scale: fixedScale(l.mon), transform: l.transform }) + "'")
        }
        runShell(cmds)
    }

    function setMonitorEnabled(mon, enabled) {
        if (!mon || !mon.name) return
        let cmds = []
        if (enabled) {
            const entry = savedState[mon.name] || {}
            const mode = typeof entry.mode === "string" ? entry.mode : "preferred"
            const scale = scaleForMode(mode, mon, typeof entry.scale === "number" ? entry.scale : 1)
            // A disabled monitor may report transform 0, so restore the saved one.
            const transform = typeof entry.transform === "number" ? entry.transform : 0
            rememberMonitor(mon, { mode: mode, scale: scale, position: "auto", transform: transform, disabled: false, mirror: "" })
            // disabled: false is required. Without it Hyprland keeps the monitor disabled.
            cmds.push("hyprctl eval '" + monitorLua(mon, { mode: mode, position: "auto", scale: scale, transform: transform, mirror: "", disabled: false }) + "'")
        } else {
            if (page.activeMonitors.length <= 1) return
            const atOrigin = mon.x === 0 && mon.y === 0
            const wasMain = page.effectiveMainName === mon.name
            const rest = page.activeMonitors.filter(m => m.name !== mon.name).sort((a, b) => a.x - b.x)
            rememberMonitor(mon, { mode: monitorMode(mon), scale: fixedScale(mon), disabled: true })
            cmds.push("hyprctl eval '" + monitorLua(mon, { disabled: true }) + "'")
            // The disabled monitor can no longer be MAIN; hand it to the first remaining one.
            if (wasMain && rest.length > 0) {
                mainName = rest[0].name
                stateSaveTimer.restart()
            }
            // Only close the gap when the origin monitor disappears, as before.
            if (atOrigin) {
                cmds = cmds.concat(layoutCommands(rest))
            } else if (wasMain && rest.length > 0) {
                cmds.push("hyprctl dispatch focusmonitor '" + rest[0].name + "'")
            }
        }
        runShell(cmds)
    }

    Process {
        id: pList
        command: ["hyprctl", "monitors", "all", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // Same output as last time: keep the existing model so the UI is not rebuilt.
                if (text === page.lastMonitorsJson) return
                try {
                    const parsed = JSON.parse(text)
                    page.lastMonitorsJson = text
                    page.monitors = parsed
                } catch (error) {
                    page.lastMonitorsJson = ""
                    page.monitors = []
                }
            }
        }
    }

    function refresh() {
        pList.running = true
    }

    Process {
        id: pApply
        property var pendingMon: null
        // Allows at most one retry with Hyprland's suggested scale, so a bad value can't loop.
        property bool retried: false

        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim()
                if (out.length === 0) return

                const match = out.match(/using suggested scale:\s*([\d.]+)/i)
                if (match && pApply.pendingMon && !pApply.retried) {
                    const suggested = parseFloat(match[1])
                    page.setScale(pApply.pendingMon, suggested, true)
                }
            }
        }
        onExited: exitCode => {
            refreshTimer.restart()
        }
    }

    function gcd(a, b) { while (b) { [a, b] = [b, a % b] }; return a }

    // Nearest scale Hyprland accepts. Hyprland quantizes scale to multiples of 1/120
    // (the fractional-scale protocol unit) AND needs width/scale and height/scale to be
    // whole numbers. So a valid scale is n/120 where n divides gcd(w, h) * 120.
    // Integer arithmetic keeps the check exact (no float epsilon).
    function snapScale(w, h, requested) {
        if (!(w > 0) || !(h > 0) || !isFinite(requested) || requested <= 0) return requested
        const limit = gcd(w, h) * 120
        const target = requested * 120
        let bestN = 0
        let bestDistance = Infinity
        for (let n = 12; n <= 1200; n++) {
            if (limit % n !== 0) continue
            const d = Math.abs(n - target)
            if (d < bestDistance) { bestN = n; bestDistance = d }
        }
        return bestN > 0 ? bestN / 120 : requested
    }

    // Slider path: clamp to the slider range, then snap.
    function validScale(mon, requested) {
        return snapScale(mon.width, mon.height, Math.max(scaleMin, Math.min(scaleMax, requested)))
    }

    // Every scale Hyprland accepts for this mode, inside the slider range.
    function validScales(w, h) {
        const limit = gcd(w, h) * 120
        const list = []
        for (let n = Math.ceil(scaleMin * 120); n <= Math.floor(scaleMax * 120); n++)
            if (limit % n === 0) list.push(n / 120)
        return list
    }

    // Slider click -> nearest accepted scale. If that is the scale already applied,
    // step to the neighbouring accepted one in the direction of the click, so a click always moves.
    function pickScale(mon, requested) {
        const list = validScales(mon.width, mon.height)
        if (list.length === 0) return validScale(mon, requested)
        let best = 0
        for (let i = 1; i < list.length; i++)
            if (Math.abs(list[i] - requested) < Math.abs(list[best] - requested)) best = i
        if (Math.abs(list[best] - mon.scale) < 1e-6 && Math.abs(requested - mon.scale) > 1e-6) {
            const next = best + (requested > mon.scale ? 1 : -1)
            if (next >= 0 && next < list.length) best = next
        }
        return list[best]
    }

    function scaleToSlider(scale) {
        return Math.max(0, Math.min(1, (scale - scaleMin) / (scaleMax - scaleMin)))
    }

    // Any other path: snap against the dimensions of the mode that will actually be applied.
    function scaleForMode(mode, mon, scale) {
        const m = String(mode).match(/^(\d+)x(\d+)/)
        const w = m ? parseInt(m[1]) : (mon ? mon.width : 0)
        const h = m ? parseInt(m[2]) : (mon ? mon.height : 0)
        return snapScale(w, h, scale)
    }

    function fixedScale(mon) { return scaleForMode(monitorMode(mon), mon, mon.scale) }

    function setScale(mon, scale, isRetry = false) {
        const applied = validScale(mon, scale)

        const idx = page.monitors.findIndex(m => m.name === mon.name)
        if (idx !== -1) {
            const updated = page.monitors.slice()
            updated[idx] = Object.assign({}, updated[idx], { scale: applied })
            // The model now differs from the last hyprctl output, so the next refresh must apply.
            page.lastMonitorsJson = ""
            page.monitors = updated
        }

        rememberMonitor(mon, { mode: monitorMode(mon), scale: applied, position: monitorPosition(mon) })

        pApply.pendingMon = mon
        pApply.retried = isRetry
        pApply.command = [
            "hyprctl", "eval",
            monitorLua(mon, { mode: monitorMode(mon), position: mon.x + "x" + mon.y, scale: applied })
        ]
        pApply.running = true
    }

    Process {
        id: pResolution
        onExited: exitCode => {
            refreshTimer.restart()
        }
    }

    function resolutionList(mon) {
        if (!mon || !mon.availableModes) return []
        const seen = {}
        const items = []
        for (let i = 0; i < mon.availableModes.length; i++) {
            const match = String(mon.availableModes[i]).match(/^(\d+)x(\d+)@/)
            if (!match) continue
            const key = match[1] + "x" + match[2]
            if (seen[key]) continue
            seen[key] = true
            items.push({ key: key, width: parseInt(match[1]), height: parseInt(match[2]) })
        }
        items.sort((a, b) => (b.width * b.height - a.width * a.height) || (b.width - a.width))
        return items.slice(0, 6).map(item => item.key)
    }

    function bestMode(mon, resolution) {
        if (!mon || !mon.availableModes) return null
        const prefix = resolution + "@"
        let bestRate = null
        let bestDistance = Infinity
        for (let i = 0; i < mon.availableModes.length; i++) {
            const mode = String(mon.availableModes[i])
            if (mode.indexOf(prefix) !== 0) continue
            const rate = parseFloat(mode.substring(prefix.length))
            if (isNaN(rate)) continue
            const distance = Math.abs(rate - mon.refreshRate)
            if (distance < bestDistance || (distance === bestDistance && rate > bestRate)) {
                bestRate = rate
                bestDistance = distance
            }
        }
        return bestRate === null ? null : prefix + bestRate.toFixed(2)
    }

    // Applies a mode (resolution + refresh rate) while keeping position and a valid scale.
    function applyMode(mon, mode) {
        const scale = scaleForMode(mode, mon, mon.scale !== undefined ? mon.scale : 1)
        rememberMonitor(mon, { mode: mode, scale: scale, position: monitorPosition(mon) })
        pResolution.command = [
            "hyprctl", "eval",
            monitorLua(mon, { mode: mode, position: mon.x + "x" + mon.y, scale: scale })
        ]
        pResolution.running = true
    }

    function setResolution(mon, resolution) {
        if (!mon || !mon.name || !resolution) return
        applyMode(mon, resolution)
    }

    function refreshRates(mon) {
        if (!mon || !mon.availableModes) return []
        const prefix = mon.width + "x" + mon.height + "@"
        const seen = {}
        const rates = []
        for (let i = 0; i < mon.availableModes.length; i++) {
            const mode = String(mon.availableModes[i])
            if (mode.indexOf(prefix) !== 0) continue
            const match = mode.match(/@([\d.]+)/)
            if (!match) continue
            const rate = parseFloat(match[1])
            if (isNaN(rate)) continue
            const key = rate.toFixed(2)
            if (seen[key]) continue
            seen[key] = true
            rates.push(rate)
        }
        rates.sort((a, b) => b - a)
        return rates
    }

    function setRefreshRate(mon, rate) {
        if (!mon || !mon.name || rate === undefined) return
        applyMode(mon, mon.width + "x" + mon.height + "@" + rate.toFixed(2))
    }

    Timer { id: refreshTimer; interval: 250; onTriggered: page.refresh() }
    Timer { id: lateRefreshTimer; interval: 1500; onTriggered: page.refresh() }
    Timer { id: identifyTimer; interval: 2500; onTriggered: page.identifying = false }

    // ValueSlider preset for the scale row (value shown inside the row, click to type)
    component DispSlider: ValueSlider {
        inline: true
        valueFontSize: Theme.textSizeBody
        valueColor: Theme.text
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // Small outlined button used by the project-mode row.
    component ActionButton: Rectangle {
        id: ab
        property string label: ""
        property bool current: false
        signal clicked()
        width: 112; height: 28; radius: Theme.radius
        color: current ? Theme.alpha(Theme.accent, 0.10) : (abMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: current || abMouse.containsMouse ? Theme.accent : Theme.border
        Text {
            anchors.centerIn: parent
            text: ab.label
            color: ab.current ? Theme.accent : Theme.text
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
        }
        MouseArea {
            id: abMouse
            anchors.fill: parent; hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ab.clicked()
        }
    }

    // "Identify" overlay: a number on every screen for a couple of seconds. The windows exist
    // only while identifying, so there is no idle cost.
    Variants {
        model: page.identifying ? Quickshell.screens : []
        delegate: PanelWindow {
            id: idWin
            required property var modelData
            readonly property int number: page.monitors.findIndex(m => m.name === modelData.name) + 1
            screen: modelData
            anchors { top: true; left: true }
            margins { top: 40; left: 40 }
            implicitWidth: 120
            implicitHeight: 120
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius
                color: "#E6000000"
                border.width: 2; border.color: Theme.accent
                Text {
                    anchors.centerIn: parent
                    text: idWin.number > 0 ? idWin.number : "?"
                    color: Theme.text
                    font.family: Theme.fontFamily; font.pixelSize: 64; font.bold: true
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: page.marginLeft; anchors.rightMargin: page.marginRight
        anchors.topMargin: page.marginTop; anchors.bottomMargin: page.marginBottom
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            background: Rectangle {
                color: "transparent"
                radius: width / 2
            }

            contentItem: Rectangle {
                color: "transparent"
                radius: width / 2
            }
        }

        Column {
            id: content
            width: flick.width
            spacing: 14

            Text {
                text: "DISPLAY"; color: Theme.text
                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeTitle; font.letterSpacing: 3
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            // ---- Arrangement preview + project mode (only with 2+ monitors) ----
            Column {
                visible: page.monitors.length > 1
                width: parent.width; spacing: 8

                Rectangle {
                    width: parent.width; height: 240
                    radius: Theme.radius
                    color: "#00000000"; border.width: 1; border.color: Theme.border
                    clip: true

                    // Zoom buttons. Above 1x the preview can be panned by dragging empty space.
                    Row {
                        anchors.top: parent.top; anchors.right: parent.right
                        anchors.margins: 6
                        spacing: 4
                        z: 20
                        ActionButton {
                            width: 28; height: 24; label: "−"
                            onClicked: {
                                const z = page.previewZoom / 1.5
                                page.previewZoom = z < 1.05 ? 1 : z
                            }
                        }
                        ActionButton {
                            width: 28; height: 24; label: "+"
                            onClicked: page.previewZoom = Math.min(4, page.previewZoom * 1.1)
                        }
                    }

                    Flickable {
                        id: pfl
                        anchors.fill: parent
                        contentWidth: preview.width
                        contentHeight: preview.height
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: page.previewZoom > 1
                        clip: true

                    Item {
                        id: preview
                        width: Math.max(pfl.width, box.w * s + 16)
                        height: Math.max(pfl.height, box.h * s + 16)

                        // Bounding box of the layout, padded so there is room to drop a monitor around it.
                        readonly property var box: {
                            const list = page.layoutMonitors
                            if (list.length === 0) return { x: 0, y: 0, w: 1, h: 1 }
                            let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity, big = 0
                            for (let i = 0; i < list.length; i++) {
                                const w = page.logicalWidth(list[i])
                                const h = page.logicalHeight(list[i])
                                minX = Math.min(minX, list[i].x); minY = Math.min(minY, list[i].y)
                                maxX = Math.max(maxX, list[i].x + w); maxY = Math.max(maxY, list[i].y + h)
                                big = Math.max(big, w, h)
                            }
                            // Quarter of the largest side as drop room on each edge (was half), so monitors fill more of the preview.
                            return { x: minX - big / 4, y: minY - big / 4, w: (maxX - minX) + big / 2, h: (maxY - minY) + big / 2 }
                        }
                        // Fit to the visible area (not the content size), then apply the zoom.
                        readonly property real s: Math.max(0.0001, Math.min((pfl.width - 16) / box.w, (pfl.height - 16) / box.h)) * page.previewZoom
                        readonly property real offX: (width - box.w * s) / 2
                        readonly property real offY: (height - box.h * s) / 2
                        function toX(lx) { return (lx - box.x) * s + offX }
                        function toY(ly) { return (ly - box.y) * s + offY }

                        Repeater {
                            model: page.layoutMonitors
                            delegate: Rectangle {
                                id: pm
                                required property var modelData
                                property bool dragging: false
                                property real dx: 0
                                property real dy: 0
                                readonly property bool selected: page.selectedMon !== undefined && page.selectedMon.name === modelData.name
                                x: preview.toX(modelData.x) + dx
                                y: preview.toY(modelData.y) + dy
                                width: page.logicalWidth(modelData) * preview.s
                                height: page.logicalHeight(modelData) * preview.s
                                z: dragging ? 10 : 0
                                radius: 3
                                color: selected ? Theme.alpha(Theme.accent, 0.18) : Theme.alpha(Theme.accent, 0.05)
                                border.width: selected ? 2 : 1
                                border.color: selected || dragging ? Theme.accent : Theme.border

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: page.monitors.findIndex(m => m.name === pm.modelData.name) + 1
                                        color: Theme.text
                                        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeTitle; font.bold: true
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        visible: pm.width > 70
                                        text: pm.modelData.name + (page.isMain(pm.modelData) ? " · MAIN" : "")
                                        color: Theme.textDim
                                        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                    }
                                }

                                MouseArea {
                                    id: dragArea
                                    anchors.fill: parent
                                    cursorShape: pm.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    preventStealing: true
                                    property point start: Qt.point(0, 0)

                                    onPressed: mouse => {
                                        page.selectedName = pm.modelData.name
                                        start = mapToItem(preview, mouse.x, mouse.y)
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed) return
                                        const p = mapToItem(preview, mouse.x, mouse.y)
                                        const ddx = p.x - start.x
                                        const ddy = p.y - start.y
                                        // Ignore tiny movements so a plain click only selects.
                                        if (!pm.dragging && Math.abs(ddx) + Math.abs(ddy) < 5) return
                                        pm.dragging = true
                                        pm.dx = ddx
                                        pm.dy = ddy
                                    }
                                    onReleased: {
                                        if (!pm.dragging) return
                                        const mon = pm.modelData
                                        const nx = mon.x + pm.dx / preview.s
                                        const ny = mon.y + pm.dy / preview.s
                                        pm.dragging = false
                                        pm.dx = 0
                                        pm.dy = 0
                                        page.dropMonitor(mon, nx, ny)
                                    }
                                }
                            }
                        }
                    }
                    }
                }

                // Monitors that are off or mirrored have no place in the preview; they are listed here.
                Flow {
                    visible: page.sideMonitors.length > 0
                    width: parent.width; spacing: 6
                    Repeater {
                        model: page.sideMonitors
                        delegate: Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool selected: page.selectedMon !== undefined && page.selectedMon.name === modelData.name
                            width: chipText.implicitWidth + 20; height: 26; radius: Theme.radius
                            color: selected ? Theme.alpha(Theme.accent, 0.10) : "#00000000"
                            border.width: 1
                            border.color: selected || chipMouse.containsMouse ? Theme.accent : Theme.border
                            Text {
                                id: chipText
                                anchors.centerIn: parent
                                text: (page.monitors.findIndex(m => m.name === chip.modelData.name) + 1) + "  " + chip.modelData.name
                                      + (chip.modelData.disabled ? "  ·  OFF" : "  ·  MIRRORS " + page.mirrorName(chip.modelData))
                                color: chip.modelData.disabled ? Theme.textDim : Theme.text
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                            }
                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.selectedName = chip.modelData.name
                            }
                        }
                    }
                }

                // Project modes on the left, IDENTIFY pinned to the right edge.
                Item {
                    width: parent.width
                    height: Math.max(modeFlow.implicitHeight, identifyButton.height)

                    Flow {
                        id: modeFlow
                        anchors.left: parent.left
                        width: parent.width - identifyButton.width - 8
                        spacing: 6
                        ActionButton { label: "MAIN ONLY"; current: page.projectionMode === "main"; onClicked: page.mainOnly() }
                        ActionButton { label: "DUPLICATE"; current: page.projectionMode === "duplicate"; onClicked: page.duplicateDisplays() }
                        ActionButton { label: "EXTEND"; current: page.projectionMode === "extend"; onClicked: page.extendDisplays() }
                        ActionButton { label: "SECOND ONLY"; current: page.projectionMode === "second"; onClicked: page.secondOnly() }
                    }

                    ActionButton {
                        id: identifyButton
                        anchors.right: parent.right
                        anchors.top: parent.top
                        label: "IDENTIFY"
                        onClicked: page.identify()
                    }
                }
            }

            // ---- Settings of the selected monitor ----
            Column {
                width: parent.width; spacing: 8

                Repeater {
                    model: page.selectedMon ? [page.selectedMon] : []

                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        property bool off: modelData.disabled === true
                        property bool main: page.isMain(modelData)
                        width: parent.width
                        height: cardColumn.implicitHeight + 20
                        radius: Theme.radius
                        color: "#00000000"; border.width: 1
                        border.color: modelData.focused && !off ? "#454545" : Theme.border

                        Column {
                            id: cardColumn
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 6

                            Item {
                                width: parent.width; height: 24

                                Row {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8

                                    Text {
                                        text: card.modelData.name
                                        color: card.off ? Theme.textDim : Theme.text
                                        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSection; font.bold: true
                                    }

                                    Text {
                                        visible: !card.off
                                        text: card.modelData.width + "x" + card.modelData.height + " @ " + Math.round(card.modelData.refreshRate) + "Hz"
                                        color: Theme.textDim; font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeGroup
                                    }
                                }

                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Rectangle {
                                        visible: !card.off && page.activeMonitors.length > 1
                                        width: 84; height: 24; radius: Theme.radius
                                        color: card.main ? Theme.alpha(Theme.accent, 0.10) : (mainMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
                                        border.width: 1
                                        border.color: card.main || mainMouse.containsMouse ? Theme.accent : Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: card.main ? "MAIN" : "SET MAIN"
                                            color: card.main ? Theme.accent : Theme.text
                                            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
                                        }

                                        MouseArea {
                                            id: mainMouse
                                            anchors.fill: parent; hoverEnabled: true
                                            enabled: !card.main
                                            cursorShape: card.main ? Qt.ArrowCursor : Qt.PointingHandCursor
                                            onClicked: page.setMainMonitor(card.modelData)
                                        }
                                    }

                                    Rectangle {
                                        visible: card.off || page.activeMonitors.length > 1
                                        width: 72; height: 24; radius: Theme.radius
                                        color: toggleMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000"
                                        border.width: 1
                                        border.color: toggleMouse.containsMouse ? Theme.accent : Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: card.off ? "ENABLE" : "DISABLE"
                                            color: Theme.text
                                            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
                                        }

                                        MouseArea {
                                            id: toggleMouse
                                            anchors.fill: parent; hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: page.setMonitorEnabled(card.modelData, card.off)
                                        }
                                    }
                                }
                            }

                            Row {
                                visible: !card.off
                                width: parent.width; spacing: 8

                                Text {
                                    width: 36; anchors.verticalCenter: parent.verticalCenter
                                    text: "SCALE"; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }
                                DispSlider {
                                    width: parent.width - 36 - 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: page.scaleMin; to: page.scaleMax; step: 0
                                    unit: "x"; decimals: 2; valueWidth: 44

                                    // While dragging, show the dragged value. Otherwise follow the applied scale.
                                    property real live: 0
                                    onDraggingChanged: if (dragging) live = card.modelData.scale
                                    value: dragging ? live : card.modelData.scale
                                    onMoved: v => { if (dragging) live = v }

                                    // Apply once: on release, or right away for typed values and arrow keys.
                                    onCommitted: v => {
                                        const target = page.pickScale(card.modelData, v)
                                        if (Math.abs(target - card.modelData.scale) > 1e-6)
                                            page.setScale(card.modelData, target)
                                    }
                                }
                            }

                            Row {
                                visible: !card.off
                                width: parent.width; spacing: 8
                                Text {
                                    width: 36; height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    text: "RES"; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }
                                Flow {
                                    width: parent.width - 36 - 8; spacing: 6
                                    Repeater {
                                        model: card.off ? [] : page.resolutionList(card.modelData)
                                        delegate: Rectangle {
                                            id: resButton
                                            required property string modelData
                                            property bool current: modelData === card.modelData.width + "x" + card.modelData.height
                                            width: 92; height: 28; radius: Theme.radius
                                            color: current ? Theme.alpha(Theme.accent, 0.10) : (resMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
                                            border.width: 1
                                            border.color: current || resMouse.containsMouse ? Theme.accent : Theme.border
                                            Text {
                                                anchors.centerIn: parent
                                                text: resButton.modelData
                                                color: Theme.text
                                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true
                                            }
                                            MouseArea {
                                                id: resMouse
                                                anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const mode = page.bestMode(card.modelData, resButton.modelData)
                                                    if (mode) page.setResolution(card.modelData, mode)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                visible: !card.off
                                width: parent.width; spacing: 8
                                Text {
                                    width: 36; height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    text: "HZ"; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }

                                Flow {
                                    width: parent.width - 36 - 8; spacing: 6
                                    Repeater {
                                        model: card.off ? [] : page.refreshRates(card.modelData)
                                        delegate: Rectangle {
                                            id: rateButton
                                            required property var modelData
                                            property bool current: Math.abs(modelData - card.modelData.refreshRate) < 0.05
                                            width: 76; height: 28; radius: Theme.radius
                                            color: current ? Theme.alpha(Theme.accent, 0.10) : (rateMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
                                            border.width: 1
                                            border.color: current || rateMouse.containsMouse ? Theme.accent : Theme.border
                                            Text {
                                                anchors.centerIn: parent
                                                text: rateButton.modelData.toFixed(2)
                                                color: Theme.text
                                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true
                                            }
                                            MouseArea {
                                                id: rateMouse
                                                anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: page.setRefreshRate(card.modelData, rateButton.modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            // Rotation: 0 / 90 / 180 / 270 degrees (Hyprland transform 0-3).
                            Row {
                                visible: !card.off
                                width: parent.width; spacing: 8
                                Text {
                                    width: 36; height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    text: "ROT"; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }

                                Flow {
                                    width: parent.width - 36 - 8; spacing: 6
                                    Repeater {
                                        model: card.off ? [] : [
                                            { label: "0°", value: 0 },
                                            { label: "90°", value: 1 },
                                            { label: "180°", value: 2 },
                                            { label: "270°", value: 3 }
                                        ]
                                        delegate: Rectangle {
                                            id: rotButton
                                            required property var modelData
                                            property bool current: (card.modelData.transform || 0) === modelData.value
                                            width: 76; height: 28; radius: Theme.radius
                                            color: current ? Theme.alpha(Theme.accent, 0.10) : (rotMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
                                            border.width: 1
                                            border.color: current || rotMouse.containsMouse ? Theme.accent : Theme.border
                                            Text {
                                                anchors.centerIn: parent
                                                text: rotButton.modelData.label
                                                color: Theme.text
                                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true
                                            }
                                            MouseArea {
                                                id: rotMouse
                                                anchors.fill: parent; hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: page.setTransform(card.modelData, rotButton.modelData.value)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width; height: 34; radius: Theme.radius
                color: resetMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000"
                border.width: 1
                border.color: resetMouse.containsMouse ? Theme.accent : Theme.border
                Text {
                    anchors.centerIn: parent; text: "RESET TO CONFIG"; color: Theme.text
                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeGroup; font.bold: true; font.letterSpacing: 1
                }
                MouseArea {
                    id: resetMouse
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.resetToConfig()
                }
            }
        }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        loadState()
    }
}