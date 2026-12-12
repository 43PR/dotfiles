pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.components

// Look & feel service: owns the Hyprland look state, applies it with hyprctl and persists it.
// The Appearance page is only a UI on top of this.
//
// A Singleton is created on first use, so shell.qml calls LookService.start() once at startup.
// That keeps game mode, low-power animations and the live blur threshold working with
// Settings closed.
Singleton {
    id: svc

    function start() {}    // touching the singleton instantiates it

    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    function round2(v) { return Math.round(v * 100) / 100 }

    // ---- Performance state ----
    property string animationMode: "auto"     // "auto" | "on" | "off"
    property int lowBatteryPercent: 20
    property string effectsLevel: "moderate"   // "off" | "moderate" | "high"
    // When false, opacity.sh leaves the Quickshell components alone (read by the script)
    property bool qsOpacityFollow: true
    property string lastLua: ""

    readonly property real blurAlphaCap: Math.max(0, round2(Theme.bgAlpha - 0.05))
    readonly property real effectiveBlurAlpha: Math.min(look.blurLayerAlpha, blurAlphaCap)

    // Battery + power profile come from UPower / power-profiles-daemon over D-Bus (event-driven).
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property int batteryPercent: hasBattery ? Math.round(UPower.displayDevice.percentage * 100) : 0
    readonly property string batteryStatus: hasBattery ? UPowerDeviceState.toString(UPower.displayDevice.state) : ""

    function profileId(p) {
        if (p === PowerProfile.PowerSaver) return "power-saver"
        if (p === PowerProfile.Performance) return "performance"
        return "balanced"
    }

    readonly property string currentProfile: profileId(PowerProfiles.profile)
    readonly property var availableProfiles: PowerProfiles.hasPerformanceProfile
        ? ["power-saver", "balanced", "performance"]
        : ["power-saver", "balanced"]

    readonly property bool lowPower: currentProfile === "power-saver"
        || (hasBattery && batteryStatus === "Discharging" && batteryPercent <= lowBatteryPercent)
    readonly property bool animationsEnabled: animationMode === "on" || (animationMode === "auto" && !lowPower)

    function setProfile(id) {
        if (id === "power-saver") PowerProfiles.profile = PowerProfile.PowerSaver
        else if (id === "balanced") PowerProfiles.profile = PowerProfile.Balanced
        else if (id === "performance" && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance
    }

    // ---- Persistence guards ----
    // Nothing is applied or written until the saved settings have been read,
    // so defaults can never overwrite what is on disk.
    property bool settingsReady: false
    property bool gameMode: false
    property string lastSavedJson: ""
    property string lastSavedLua: ""

    // ---- Look & feel state (mirrors look.lua) ----
    readonly property var lookDefaults: ({
        expandUndersized: false,
        gapsIn: 4,
        gapsTop: 11,
        gapsRight: 8,
        gapsBottom: 11,
        gapsLeft: 8,
        borderSize: 0,
        resizeOnBorder: true,
        allowTearing: false,
        layout: "dwindle",
        rounding: 8,
        blurSize: 4,
        blurPasses: 1,
        blurVibrancy: 0.2,
        blurNoise: 0.0117,
        blurContrast: 0.8916,
        blurBrightness: 1.0,
        blurVibrancyDarkness: 0.0,
        blurIgnoreOpacity: true,
        blurNewOptimizations: true,
        blurSpecial: false,
        blurPopups: false,
        blurVariant: "kawase",
        blurProportional: false,
        // Per-variant options, keyed "variant.option" (e.g. "drops.speed").
        blurOpts: {},
        blurLayers: true,
        blurLayerAlpha: 0.1,
        shadowRange: 4,
        shadowPower: 3,
        speedWindows: 5,
        speedBorder: 5,
        speedFade: 4,
        speedWorkspaces: 6,
        workspaceStyle: "slidefadevert",
    })
    property var look: Object.assign({}, lookDefaults)

    // ------------------------------------------------------------------
    // Blur variants (Hyprland 0.57+). type "float" -> slider, type "color" -> hex input.
    // A color spec with fmt: "argb" is written to Lua as a 0xAARRGGBB integer literal.
    // ------------------------------------------------------------------
    readonly property var variantSpecs: ({
        kawase: [],
        frost: [],
        acrylic: [
            { key: "aberration", label: "ABERRATION", type: "float", from: 0, to: 0.5, step: 0.01, dec: 2, unit: "", def: 0.04 },
            { key: "bulb",       label: "BULB",       type: "float", from: 0, to: 200, step: 1,    dec: 0, unit: "", def: 48 },
            { key: "clarity",    label: "CLARITY",    type: "float", from: 0, to: 1,   step: 0.01, dec: 2, unit: "", def: 0.82 },
            { key: "refraction", label: "REFRACTION", type: "float", from: 0, to: 100, step: 1,    dec: 0, unit: "", def: 24 },
            { key: "tint", label: "TINT (RRGGBBAA)", type: "color", fmt: "argb", def: "#ffffff20" }
        ],
        aurora: [
            { key: "speed",     label: "SPEED",     type: "float", from: 0, to: 10, step: 0.1,  dec: 1, unit: "", def: 1.0 },
            { key: "intensity", label: "INTENSITY", type: "float", from: 0, to: 1,  step: 0.01, dec: 2, unit: "", def: 0.35 },
            { key: "color1",    label: "COLOR 1 (RRGGBBAA)", type: "color", def: "#29f0a0ff" },
            { key: "color2",    label: "COLOR 2 (RRGGBBAA)", type: "color", def: "#7a4dffff" }
        ],
        drops: [
            { key: "speed", label: "SPEED", type: "float", from: 0, to: 10, step: 0.1, dec: 1, unit: "", def: 3.0 }
        ],
        haze: [
            { key: "intensity",   label: "INTENSITY",   type: "float", from: 0, to: 1, step: 0.01, dec: 2, unit: "", def: 0.35 },
            { key: "iridescence", label: "IRIDESCENCE", type: "float", from: 0, to: 1, step: 0.01, dec: 2, unit: "", def: 0.7 }
        ],
        heat_shimmer: [
            { key: "speed", label: "SPEED", type: "float", from: 0, to: 10, step: 0.1, dec: 1, unit: "", def: 1.0 }
        ],
        ripple: [
            { key: "strength", label: "STRENGTH", type: "float", from: 0,    to: 32,   step: 1,    dec: 0, unit: " px", def: 30 },
            { key: "radius",   label: "RADIUS",   type: "float", from: 1,    to: 1000, step: 1,    dec: 0, unit: " px", def: 400 },
            { key: "width",    label: "WAVE WIDTH", type: "float", from: 1,  to: 200,  step: 1,    dec: 0, unit: " px", def: 32 },
            { key: "duration", label: "DURATION", type: "float", from: 0.05, to: 5,    step: 0.05, dec: 2, unit: " s",  def: 0.45 }
        ],
        water: [
            { key: "strength", label: "STRENGTH", type: "float", from: 0,   to: 32,   step: 1,    dec: 0, unit: " px", def: 32 },
            { key: "radius",   label: "RADIUS",   type: "float", from: 1,   to: 1000, step: 1,    dec: 0, unit: " px", def: 20 },
            { key: "speed",    label: "SPEED",    type: "float", from: 0,   to: 10,   step: 0.01, dec: 2, unit: "",    def: 0.76 },
            { key: "damping",  label: "DAMPING",  type: "float", from: 0,   to: 1,    step: 0.01, dec: 2, unit: "",    def: 0.95 },
            { key: "duration", label: "DURATION", type: "float", from: 0.5, to: 60,   step: 0.5,  dec: 1, unit: " s",  def: 12 }
        ]
    })

    function optKey(variant, key) { return variant + "." + key }

    function optValue(variant, spec) {
        const o = look.blurOpts
        const k = optKey(variant, spec.key)
        return (o && o[k] !== undefined) ? o[k] : spec.def
    }

    // "#rrggbbaa" -> Lua integer literal "0xAARRGGBB"
    function argbLiteral(h) {
        const s = (typeof h === "string" && h.length === 9) ? h : "#ffffffff"
        return "0x" + (s.substring(7, 9) + s.substring(1, 7)).toUpperCase()
    }

    // "14EEF5FF", "#14eef5", "0x14eef5ff" -> "#14eef5ff" (6 digits get full alpha). "" if invalid.
    function normalizeHex(raw) {
        let s = String(raw).trim().replace(/^#/, "").replace(/^0x/i, "")
        if (/^[0-9a-fA-F]{6}$/.test(s)) s += "ff"
        return /^[0-9a-fA-F]{8}$/.test(s) ? "#" + s.toLowerCase() : ""
    }

    // "#rrggbbaa" -> Qt's "#aarrggbb" for swatches
    function hexToQt(h) {
        return (typeof h === "string" && h.length === 9) ? "#" + h.substring(7, 9) + h.substring(1, 7) : "#00000000"
    }

    // Lua sub-table for the active variant, or null when it has no options.
    function variantTable(variant) {
        const specs = variantSpecs[variant]
        if (!specs || specs.length === 0) return null
        const t = {}
        for (let i = 0; i < specs.length; i++) {
            const v = optValue(variant, specs[i])
            t[specs[i].key] = specs[i].fmt === "argb" ? { __lua: argbLiteral(v) } : v
        }
        return t
    }

    // ------------------------------------------------------------------
    // Lua generation
    // ------------------------------------------------------------------
    function luaString(value) { return String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") }

    function luaKey(key) {
        return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) ? key : "[\"" + luaString(key) + "\"]"
    }

    function luaValue(value, depth) {
        if (typeof value === "boolean") return value ? "true" : "false"
        if (typeof value === "number") return String(Number(value.toFixed(4)))
        if (Array.isArray(value)) {
            const items = []
            for (let i = 0; i < value.length; i++) items.push(luaValue(value[i], depth + 1))
            return "{ " + items.join(", ") + " }"
        }
        if (typeof value === "object" && value !== null && value.__lua !== undefined) return String(value.__lua)
        if (typeof value === "object" && value !== null) return luaTable(value, depth)
        return "\"" + luaString(value) + "\""
    }

    function luaTable(obj, depth) {
        const pad = "    ".repeat(depth + 1)
        const end = "    ".repeat(depth)
        const keys = Object.keys(obj)
        const parts = []
        for (let i = 0; i < keys.length; i++)
            parts.push(pad + luaKey(keys[i]) + " = " + luaValue(obj[keys[i]], depth + 1) + ",")
        return "{\n" + parts.join("\n") + "\n" + end + "}"
    }

    function animLine(leaf, speed, bezier, style) {
        let s = "hl.animation({ leaf = \"" + leaf + "\", enabled = true, speed = " + speed
            + ", bezier = \"" + bezier + "\""
        if (style) s += ", style = \"" + style + "\""
        return s + " })"
    }

    function lookStatements() {
        const l = look
        const fxOn = effectsLevel !== "off"
        const high = effectsLevel === "high"

        const blur = {
            enabled: true,
            size: high ? l.blurSize + 4 : l.blurSize,
            passes: high ? l.blurPasses + 1 : l.blurPasses,
            noise: l.blurNoise,
            contrast: l.blurContrast,
            brightness: l.blurBrightness,
            vibrancy: l.blurVibrancy,
            vibrancy_darkness: l.blurVibrancyDarkness,
            ignore_opacity: l.blurIgnoreOpacity,
            new_optimizations: l.blurNewOptimizations,
            special: l.blurSpecial,
            popups: l.blurPopups,
            variant: l.blurVariant,
            proportional: l.blurProportional
        }
        const vt = variantTable(l.blurVariant)
        if (vt) blur[l.blurVariant] = vt

        const cfg = {
            general: {
                gaps_in: l.gapsIn,
                gaps_out: { top: l.gapsTop, right: l.gapsRight, bottom: l.gapsBottom, left: l.gapsLeft },
                border_size: l.borderSize,
                resize_on_border: l.resizeOnBorder,
                allow_tearing: l.allowTearing,
                layout: l.layout
            },
            decoration: {
                rounding: l.rounding,
                blur: fxOn ? blur : { enabled: false },
                shadow: fxOn
                    ? { enabled: true, range: high ? l.shadowRange + 12 : l.shadowRange, render_power: l.shadowPower }
                    : { enabled: false }
            },
            animations: { enabled: animationsEnabled }
        }

        const blendOn = fxOn && l.blurProportional

        const stmts = []
        stmts.push("hl.config({ render = { expand_undersized_textures = " + (l.expandUndersized ? "true" : "false")
            + (blendOn ? ", use_shader_blur_blend = true" : "") + " } })")
        stmts.push("hl.config(" + luaTable(cfg, 0) + ")")
        stmts.push("hl.curve(\"easeOut\", { type = \"bezier\", points = { {0.05, 0.9}, {0.1, 1.0} } })")
        stmts.push(animLine("windows",    l.speedWindows,    "easeOut"))
        stmts.push(animLine("windowsOut", l.speedWindows,    "easeOut"))
        stmts.push(animLine("border",     l.speedBorder,     "default"))
        stmts.push(animLine("fade",       l.speedFade,       "default"))
        stmts.push(animLine("workspaces", l.speedWorkspaces, "default", l.workspaceStyle))
        const layerBlur = fxOn && l.blurLayers
        stmts.push("hl.layer_rule({ name = \"qs\", match = { namespace = \"^(quickshell|settings|notifications|powermenu|powermenu-settings|mediaosd|mediaosd-settings|recorder-osd|todo|wheel|colorpicker|colorpicker-editor)$\" }, blur = "
        + (layerBlur ? "true" : "false")
        + ", blur_popups = " + (layerBlur ? "true" : "false")
        + ", ignore_alpha = " + round2(effectiveBlurAlpha) + " })")
        return stmts
    }

    // Full file text for state/look.lua (hyprland.lua loads it at startup / reload).
    function lookLua() {
        const s = lookStatements()
        return "-- ---- LOOK AND FEEL ----\n\n" + s[0] + "\n" + s[1] + "\n\n" + s[2] + "\n\n" + s.slice(3).join("\n")
    }

    // One single-line statement per hyprctl call. Never start an argument with "-".
    function evalCommand() {
        const stmts = lookStatements().slice()
        if (gameMode) stmts.push(gameStatement())
        const cmds = stmts.map(s =>
            "hyprctl eval '" + s.replace(/\s*\n\s*/g, " ").replace(/'/g, "") + "'")
        return cmds.join("; ")
    }

    function gameStatement() {
        return "hl.config({ animations = { enabled = false }, "
            + "decoration = { rounding = 0, blur = { enabled = false }, shadow = { enabled = false } }, "
            + "general = { gaps_in = 0, gaps_out = { top = 0, right = 0, bottom = 0, left = 0 }, border_size = 0 } })"
    }

    // ------------------------------------------------------------------
    // Reactions (these are why the service must live without the page)
    // ------------------------------------------------------------------

    // Effective animation state depends on power state (battery, power profile).
    onAnimationsEnabledChanged: { applyTimer.restart(); saveTimer.restart() }

    // Background opacity affects the blur threshold cap.
    Connections {
        target: Theme
        function onBgAlphaChanged() { applyTimer.restart(); saveTimer.restart() }
    }

    // ------------------------------------------------------------------
    // Files
    // ------------------------------------------------------------------
    FileView {
        id: settingsFile
        path: svc.stateDir + "/performance.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (!svc.settingsReady) {
                svc.loadSettings()
                svc.markReady()
            } else if (settingsFile.text() !== svc.lastSavedJson) {
                // changed by something other than our own persist(): take it over
                svc.lastSavedJson = settingsFile.text()
                svc.loadSettings()
                svc.lastLua = ""
                applyTimer.restart()
            }
        }
        // Missing file on first run is normal: start from defaults.
        onLoadFailed: error => svc.markReady()
        onSaveFailed: error => svc.lastSavedJson = ""
    }

    // Game mode (shared with the side panel tile)
    FileView {
        id: gameFile
        path: svc.stateDir + "/gamemode.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const on = JSON.parse(gameFile.text()).on === true
                if (on !== svc.gameMode) {
                    svc.gameMode = on
                    svc.lastLua = ""
                    applyTimer.restart()
                }
            } catch (e) {}
        }
    }

    FileView {
        id: lookFile
        path: svc.stateDir + "/look.lua"
        preload: false   // write-only
        onSaveFailed: error => svc.lastSavedLua = ""
    }

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", svc.stateDir]
        running: true
    }

    Process {
        id: hyprApply
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (t.length > 0 && t.split("\n").some(l => l.trim() !== "" && l.trim() !== "ok"))
                    console.log("[look] hyprctl:", t)
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[look] hyprctl error:", text.trim())
        }
    }

    Timer { id: applyTimer; interval: 250; onTriggered: svc.applyLook() }
    Timer { id: saveTimer; interval: 300; onTriggered: svc.persist() }

    // ------------------------------------------------------------------
    // Actions
    // ------------------------------------------------------------------
    function markReady() {
        if (settingsReady) return
        settingsReady = true
        applyTimer.restart()
    }

    function applyLook() {
        if (!settingsReady) return
        if (hyprApply.running) { applyTimer.restart(); return }
        const cmd = evalCommand()
        if (cmd === lastLua) return
        lastLua = cmd
        hyprApply.command = ["sh", "-c", cmd]
        hyprApply.running = true
    }

    function loadSettings() {
        try {
            const saved = JSON.parse(settingsFile.text())
            if (["auto", "on", "off"].indexOf(saved.animations) !== -1) animationMode = saved.animations
            if (["off", "moderate", "high"].indexOf(saved.effects) !== -1) effectsLevel = saved.effects
            if (typeof saved.qsOpacityFollow === "boolean") qsOpacityFollow = saved.qsOpacityFollow

            if (saved.look && typeof saved.look === "object") {
                const n = Object.assign({}, lookDefaults)
                const keys = Object.keys(n)
                for (let i = 0; i < keys.length; i++) {
                    const k = keys[i]
                    if (k === "blurOpts") continue   // validated separately below
                    if (saved.look[k] !== undefined && typeof saved.look[k] === typeof n[k])
                        n[k] = saved.look[k]
                }
                if (["dwindle", "scrolling", "master"].indexOf(n.layout) === -1) n.layout = lookDefaults.layout
                if (["slide", "slidefade", "slidevert", "slidefadevert"].indexOf(n.workspaceStyle) === -1)
                    n.workspaceStyle = lookDefaults.workspaceStyle
                if (variantSpecs[n.blurVariant] === undefined) n.blurVariant = lookDefaults.blurVariant

                // Per-variant options: keep only known keys, clamp numbers, normalize colors.
                const opts = {}
                const savedOpts = (saved.look.blurOpts && typeof saved.look.blurOpts === "object") ? saved.look.blurOpts : {}
                const variants = Object.keys(variantSpecs)
                for (let vi = 0; vi < variants.length; vi++) {
                    const specs = variantSpecs[variants[vi]]
                    for (let si = 0; si < specs.length; si++) {
                        const s = specs[si]
                        const ok = optKey(variants[vi], s.key)
                        const raw = savedOpts[ok]
                        if (raw === undefined) continue
                        if (s.type === "color") {
                            const hex = normalizeHex(raw)
                            if (hex !== "") opts[ok] = hex
                        } else if (typeof raw === "number" && isFinite(raw)) {
                            opts[ok] = Math.max(s.from, Math.min(s.to, raw))
                        }
                    }
                }
                n.blurOpts = opts
                look = n
            }
        } catch (error) {
            console.warn("[look] could not parse performance.json, using defaults:", error)
        }
    }

    function setAnimationMode(mode) {
        animationMode = mode
        saveTimer.restart()
        applyTimer.restart()
    }

    function setEffectsLevel(level) {
        effectsLevel = level
        saveTimer.restart()
        applyTimer.restart()
    }

    function setQsOpacityFollow(v) {
        qsOpacityFollow = v
        saveTimer.restart()
    }

    function setGameMode(on) {
        gameMode = on
        gameFile.setText(JSON.stringify({ on: on }))
        lastLua = ""
        applyTimer.restart()
    }

    function setLook(key, value) {
        if (look[key] === value) return
        const n = Object.assign({}, look)
        n[key] = value
        look = n
        saveTimer.restart()
        applyTimer.restart()
    }

    // Sets one option of one blur variant (spec = entry from variantSpecs).
    function setBlurOpt(variant, spec, value) {
        const v = typeof value === "number" ? +value.toFixed(4) : value
        if (optValue(variant, spec) === v) return
        const opts = Object.assign({}, look.blurOpts)
        opts[optKey(variant, spec.key)] = v
        const n = Object.assign({}, look)
        n.blurOpts = opts
        look = n
        saveTimer.restart()
        applyTimer.restart()
    }

    // Only values that differ from lookDefaults are written to performance.json.
    function lookOverrides() {
        const out = {}
        const keys = Object.keys(lookDefaults)
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i]
            if (k === "blurOpts") continue
            if (look[k] !== lookDefaults[k]) out[k] = look[k]
        }
        if (look.blurOpts && Object.keys(look.blurOpts).length > 0)
            out.blurOpts = look.blurOpts
        return out
    }

    function resetLook() {
        look = Object.assign({}, lookDefaults)
        saveTimer.restart()
        applyTimer.restart()
    }

    // Writes performance.json (UI state) and look.lua. Skips writes whose content is unchanged.
    function persist() {
        if (!settingsReady) return

        const json = JSON.stringify({
            animations: animationMode,
            effects: effectsLevel,
            qsOpacityFollow: qsOpacityFollow,
            look: lookOverrides()
        }, null, 2)
        if (json !== lastSavedJson) {
            lastSavedJson = json
            settingsFile.setText(json)
        }

        const lua = lookLua() + "\n"
        if (lua !== lastSavedLua) {
            lastSavedLua = lua
            lookFile.setText(lua)
        }
    }
}
