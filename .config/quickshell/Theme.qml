pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

QtObject {
    id: root

    property int radius: 10
    property real tiltStrength: 4
    property real settingsScale: 1.0
    property bool settingsBorder: true
    property string fontFamily: "JetBrains Mono"
    property string iconFont: "JetBrainsMono Nerd Font"
    property FontLoader tablerLoader: FontLoader {
    source: "file://" + Quickshell.env("HOME") + "/.config/quickshell/fonts/TablerIconsBar.ttf"
    onStatusChanged: console.log("[tabler] status:", status, "name:", name)
    }
    property string tablerFont: tablerLoader.name
    readonly property int animFast: 100
    readonly property int animMed: 200
    readonly property int animSlow: 280

    // ---- Global text sizes (px) ----
    readonly property int textSizeTitle: 18
    readonly property int textSizeSection: 15
    readonly property int textSizeGroup: 12
    readonly property int textSizeBody: 11
    readonly property int textSizeSmall: 10

    property real bgAlpha: 0.7

    // ---- Global border opacity (Hyprland window borders + Theme.accent) ----
    property real borderOpacity: 1.0

    // ---- Global border width (px) for cards, buttons and collapse buttons ----
    property real borderWidth: 1

    // ---- Hyprland window border style ----
    property string hyprBorderStyle: "full"   // "full" | "corner"

    // ---- Cursor trail (comet overlay, see CursorTrail.qml) ----
    property bool trailEnabled: false
    property string trailColorMode: "accent"  // "accent" | "accent2" | "custom" | "rainbow"
    property string trailColorHex: "#ffffff"  // used by "custom"
    property real trailLength: 0.5            // seconds until the tail fades out
    property real trailWidth: 8               // px, thickness at the head
    property real trailOpacity: 1.0           // 0.1..1, overall trail opacity

    // ---- Background picture (rendered by BackgroundImage.qml) ----
    // All values are persisted to state/hub.json together with the other hub settings.
    property bool bgImageEnabled: false
    property string bgImagePath: ""           // absolute path or file:// URL
    property real bgImageOpacity: 1.0         // 0..1, overall picture opacity
    property real bgImageBlur: 0.0            // 0..1, 0 = sharp (blur pass is skipped entirely)
    property real bgImageFadeTop: 1.0         // 0..1, picture opacity at the top edge
    property real bgImageFadeBottom: 0.0      // 0..1, picture opacity at the bottom edge
    property real bgImageZoom: 1.0            // 0.5..3, 1 = fills the panel
    property real bgImagePosX: 0.0            // -1..1, shift as a fraction of panel width
    property real bgImagePosY: 0.0            // -1..1, shift as a fraction of panel height

    // file:// URL for the Image element ("" when no usable path is set).
    readonly property string bgImageSource: {
        const p = bgImagePath.trim()
        if (p === "") return ""
        if (p.indexOf("file://") === 0) return p
        if (p.charAt(0) !== "/") return ""
        return "file://" + encodeURI(p).replace(/#/g, "%23")
    }
    readonly property bool bgImageActive: bgImageEnabled && bgImageSource !== ""

    property color _bgBase: palette.bg || '#000000'
    property color bg: alpha(_bgBase, bgAlpha)
    property real imageOpacity: palette.imageOpacity !== undefined ? Math.max(0, Math.min(1, Number(palette.imageOpacity))) : 0.8
    property color text: palette.text || '#ffffff'
    property color textDim: palette.textDim || '#c2c2c2'
    property color danger: palette.danger || '#ff003c'

    // accentSolid = raw palette accent (full opacity). Use it where you need an
    // opaque accent (text, icons, Hyprland colour generation).
    // accent      = accentSolid * borderOpacity. This is what your components use
    // for borders, so the global border opacity slider affects all of them.
    property color accentSolid: palette.accent || '#ffffff'
    property color accent: alpha(accentSolid, borderOpacity)

    property color accent2: palette.accent2 || '#ffffff'
    property color border: palette.border || '#151515'
    property color bgPanel: palette.bgPanel || '#050505'
    property color bgCard: palette.bgCard || '#0d0d0d'
    property color borderAccent: palette.borderAccent || '#2a2a2a'
    property color textFaint: palette.textFaint || '#4a4a4a'
    property color ok: palette.ok || '#00ff9c'
    property color trackBg: palette.trackBg || '#161616'

    // ---- Hub appearance settings (persisted to state/hub.json) ----
    property bool hideSettingsIcons: false

    readonly property var hubKeys: [
        "tiltStrength", "settingsScale", "settingsBorder", "bgAlpha", "radius", "hideSettingsIcons",
        "borderOpacity", "borderWidth", "hyprBorderStyle", "fontFamily",
        "bgImageEnabled", "bgImagePath", "bgImageOpacity", "bgImageBlur",
        "bgImageFadeTop", "bgImageFadeBottom",
        "bgImageZoom", "bgImagePosX", "bgImagePosY",
        "trailEnabled", "trailColorMode", "trailColorHex", "trailLength", "trailWidth", "trailOpacity"
    ]

    function setHub(key, value) {
        if (hubKeys.indexOf(key) < 0) return
        root[key] = value
        hubSaveTimer.restart()
    }

    function resetHub() {
        tiltStrength = 7
        settingsScale = 1.0
        settingsBorder = true
        bgAlpha = 0.7
        radius = 10
        borderOpacity = 1.0
        borderWidth = 1
        hyprBorderStyle = "full"
        fontFamily = "JetBrains Mono"
        hideSettingsIcons = false
        // The picture path is kept on purpose; only the look is reset.
        bgImageEnabled = false
        bgImageOpacity = 1.0
        bgImageBlur = 0.0
        bgImageFadeTop = 1.0
        bgImageFadeBottom = 0.0
        bgImageZoom = 1.0
        bgImagePosX = 0.0
        bgImagePosY = 0.0
        hubSaveTimer.restart()
    }

    function saveHub() {
        hubFile.setText(JSON.stringify({
            tiltStrength: tiltStrength,
            settingsScale: settingsScale,
            settingsBorder: settingsBorder,
            bgAlpha: bgAlpha,
            radius: radius,
            borderOpacity: borderOpacity,
            borderWidth: borderWidth,
            hyprBorderStyle: hyprBorderStyle,
            fontFamily: fontFamily,
            hideSettingsIcons: hideSettingsIcons,
            bgImageEnabled: bgImageEnabled,
            bgImagePath: bgImagePath,
            bgImageOpacity: bgImageOpacity,
            bgImageBlur: bgImageBlur,
            bgImageFadeTop: bgImageFadeTop,
            bgImageFadeBottom: bgImageFadeBottom,
            bgImageZoom: bgImageZoom,
            bgImagePosX: bgImagePosX,
            bgImagePosY: bgImagePosY,
            trailEnabled: trailEnabled,
            trailColorMode: trailColorMode,
            trailColorHex: trailColorHex,
            trailLength: trailLength,
            trailWidth: trailWidth,
            trailOpacity: trailOpacity
        }, null, 2))
    }

    // Keeps the background picture decoded in memory so panels show it instantly.
    // Same source + sourceSize as BackgroundImage.qml => shared pixmap cache entry.
    property Image bgImagePreload: Image {
        source: root.bgImageActive ? root.bgImageSource : ""
        asynchronous: true
        cache: true
        sourceSize.width: 1920
    }

    property Timer hubSaveTimer: Timer {
        interval: 300
        onTriggered: root.saveHub()
    }

    property FileView hubFile: FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"
        printErrors: false
        // live reload: a restored profile (or any external edit) updates the hub at once
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const s = JSON.parse(text())
                const clamp01 = v => Math.max(0, Math.min(1, v))
                if (typeof s.tiltStrength === "number") root.tiltStrength = Math.max(0, Math.min(15, s.tiltStrength))
                if (typeof s.settingsScale === "number") root.settingsScale = Math.max(0.6, Math.min(1.2, s.settingsScale))
                if (typeof s.settingsBorder === "boolean") root.settingsBorder = s.settingsBorder
                if (typeof s.bgAlpha === "number") root.bgAlpha = Math.max(0, Math.min(1, s.bgAlpha))
                if (typeof s.radius === "number") root.radius = Math.round(Math.max(0, Math.min(50, s.radius)))
                if (typeof s.borderOpacity === "number") root.borderOpacity = Math.max(0.1, Math.min(1, s.borderOpacity))
                if (typeof s.borderWidth === "number") root.borderWidth = Math.round(Math.max(1, Math.min(4, s.borderWidth)))
                if (s.hyprBorderStyle === "full" || s.hyprBorderStyle === "corner") root.hyprBorderStyle = s.hyprBorderStyle
                if (typeof s.hideSettingsIcons === "boolean") root.hideSettingsIcons = s.hideSettingsIcons
                if (typeof s.fontFamily === "string" && s.fontFamily.trim() !== "") root.fontFamily = s.fontFamily
                if (typeof s.bgImageEnabled === "boolean") root.bgImageEnabled = s.bgImageEnabled
                if (typeof s.bgImagePath === "string") root.bgImagePath = s.bgImagePath
                if (typeof s.bgImageOpacity === "number") root.bgImageOpacity = clamp01(s.bgImageOpacity)
                if (typeof s.bgImageBlur === "number") root.bgImageBlur = clamp01(s.bgImageBlur)
                if (typeof s.bgImageFadeTop === "number") root.bgImageFadeTop = clamp01(s.bgImageFadeTop)
                if (typeof s.bgImageFadeBottom === "number") root.bgImageFadeBottom = clamp01(s.bgImageFadeBottom)
                if (typeof s.bgImageZoom === "number") root.bgImageZoom = Math.max(0.5, Math.min(3, s.bgImageZoom))
                if (typeof s.bgImagePosX === "number") root.bgImagePosX = Math.max(-1, Math.min(1, s.bgImagePosX))
                if (typeof s.bgImagePosY === "number") root.bgImagePosY = Math.max(-1, Math.min(1, s.bgImagePosY))
                if (typeof s.trailEnabled === "boolean") root.trailEnabled = s.trailEnabled
                if (["accent", "accent2", "custom", "rainbow"].indexOf(s.trailColorMode) >= 0) root.trailColorMode = s.trailColorMode
                if (typeof s.trailColorHex === "string" && /^#[0-9a-fA-F]{6}$/.test(s.trailColorHex)) root.trailColorHex = s.trailColorHex
                if (typeof s.trailLength === "number") root.trailLength = Math.max(0.1, Math.min(1.5, s.trailLength))
                if (typeof s.trailWidth === "number") root.trailWidth = Math.max(2, Math.min(16, s.trailWidth))
                if (typeof s.trailOpacity === "number") root.trailOpacity = Math.max(0.1, Math.min(1, s.trailOpacity))
            } catch (e) {
                console.warn("Theme.qml: malformed hub.json: " + e)
            }
            root.hubReady = true
            root.borderTimer.restart()
        }
        onLoadFailed: error => {
            root.hubReady = true
            root.borderTimer.restart()
        }
    }

    // `qs ipc call theme setBgAlpha 0.8` updates every component that uses Theme.bg, live,
    // and saves the value to hub.json (so the Hub page slider stays in sync).
    // `qs ipc call theme setBorderOpacity 0.6` does the same for border opacity.
    // `qs ipc call theme setSettingsScale 0.8` scales the settings window.
    // `qs ipc call theme setBgImage /path/to/pic.jpg` sets the picture and turns it on.
    // `qs ipc call theme setBgImageEnabled false` turns the picture off.
    property IpcHandler ipc: IpcHandler {
        target: "theme"
        function setBgAlpha(value: real): void {
            root.setHub("bgAlpha", Math.max(0, Math.min(1, value)))
        }
        function setBorderStyle(style: string): void {
            if (style === "full" || style === "corner") root.setHub("hyprBorderStyle", style)
        }
        function setBorderOpacity(value: real): void {
            root.setHub("borderOpacity", Math.max(0.1, Math.min(1, value)))
        }
        function setBorderWidth(value: real): void {
            root.setHub("borderWidth", Math.round(Math.max(1, Math.min(4, value))))
        }
        function setSettingsScale(value: real): void {
            root.setHub("settingsScale", Math.max(0.6, Math.min(1.2, value)))
        }
        function setSettingsBorder(on: bool): void {
            root.setHub("settingsBorder", on)
        }
        function setFont(family: string): void {
            if (family.trim() !== "") root.setHub("fontFamily", family)
        }
        function setBgImage(path: string): void {
            root.setHub("bgImagePath", path)
            root.setHub("bgImageEnabled", path.trim() !== "")
        }
        function setBgImageEnabled(on: bool): void {
            root.setHub("bgImageEnabled", on)
        }
        function setBgImageZoom(value: real): void {
            root.setHub("bgImageZoom", Math.max(0.5, Math.min(3, value)))
        }
        function setBgImagePos(x: real, y: real): void {
            root.setHub("bgImagePosX", Math.max(-1, Math.min(1, x)))
            root.setHub("bgImagePosY", Math.max(-1, Math.min(1, y)))
        }
        function reloadHub(): void {
            hubFile.reload()
        }
    }

    // ------------------------------------------------------------------
    // Hyprland window border colours
    // Lives here (not in a settings page) so it runs whenever the palette,
    // opacity or style changes, even if the settings window was never opened.
    // ------------------------------------------------------------------
    property bool hubReady: false
    property bool paletteReady: false
    property double lastApplyMs: 0
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    onAccentSolidChanged: borderTimer.restart()
    onBorderChanged: borderTimer.restart()
    onBorderOpacityChanged: borderTimer.restart()
    onHyprBorderStyleChanged: borderTimer.restart()

    function _hex2(v) {
        const h = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)
        return h.length < 2 ? "0" + h : h
    }

    function _hypr(c, a) {
        return "rgba(" + _hex2(c.r) + _hex2(c.g) + _hex2(c.b) + _hex2(a) + ")"
    }

    // Lua expression for one border colour.
    // "corner": 45deg gradient, solid at top-left / bottom-right, transparent between.
    function _borderLua(c) {
        const on = "\"" + _hypr(c, borderOpacity) + "\""
        if (hyprBorderStyle === "corner") {
            const off = "\"" + _hypr(c, 0) + "\""
            return "{ colors = { " + [on, on, off, off, off, on, on].join(", ") + " }, angle = 45 }"
        }
        return on
    }

    function borderLua() {
        return "hl.config({ general = { col = { active_border = " + _borderLua(accentSolid)
            + ", inactive_border = " + _borderLua(border) + " } } })"
    }

    function applyBorders() {
        if (!hubReady || !paletteReady) return
        if (borderApply.running) { borderTimer.restart(); return }
        lastApplyMs = Date.now()
        const lua = borderLua()
        borderFile.setText("-- generated by Theme.qml (border colours)\n" + lua + "\n")
        borderApply.command = ["sh", "-c", "hyprctl eval '" + lua + "'"]
        borderApply.running = true
    }

    // Hyprland drops hyprctl-eval'd settings on every config reload (the colour
    // generator / preset switcher usually triggers one), which resets borders to
    // the default white. Re-apply whenever a reload finishes.
    property Connections hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && Date.now() - root.lastApplyMs > 500)
                root.borderTimer.restart()
        }
    }

    property Timer borderTimer: Timer {
        interval: 150
        onTriggered: root.applyBorders()
    }
    property Timer settleTimer: Timer {
        interval: 1000
        onTriggered: root.applyBorders()
    }
    property Process mkStateDir: Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
    }

    // Load this from hyprland.lua after look.lua so colours survive reloads/reboots.
    property FileView borderFile: FileView {
        path: root.stateDir + "/border.lua"
        preload: false   // write-only
    }

    property Process borderApply: Process {
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[border] hyprctl error:", text.trim())
        }
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a)
    }

    property var palette: ({})

    // ---- Cursor restore (runs at startup, even if settings was never opened) ----
    property string savedCursorTheme: ""
    property int savedCursorSize: 24

    function restoreCursor() {
        if (savedCursorTheme === "") return
        if (cursorRestoreProc.running) { cursorRestoreTimer.restart(); return }
        cursorRestoreProc.command = [
            "sh", "-c",
            "hyprctl setcursor \"$1\" \"$2\" >/dev/null 2>&1; "
            + "gsettings set org.gnome.desktop.interface cursor-theme \"$1\" 2>/dev/null; "
            + "gsettings set org.gnome.desktop.interface cursor-size \"$2\" 2>/dev/null; true",
            "sh", savedCursorTheme, String(savedCursorSize)
        ]
        cursorRestoreProc.running = true
    }

    property Process cursorRestoreProc: Process {}

    property Timer cursorRestoreTimer: Timer {
        interval: 1000   // give Hyprland a moment to be ready at login
        onTriggered: root.restoreCursor()
    }

    property FileView cursorStateFile: FileView {
        path: root.stateDir + "/devices.json"
        printErrors: false
        onLoaded: {
            try {
                const c = JSON.parse(text()).cursor
                if (c && typeof c.theme === "string" && typeof c.size === "number") {
                    root.savedCursorTheme = c.theme
                    root.savedCursorSize = Math.round(c.size)
                    root.cursorRestoreTimer.restart()
                }
            } catch (e) {}
        }
    }

    // A config reload resets the cursor, so re-apply it afterwards.
    property Connections cursorHyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") root.cursorRestoreTimer.restart()
        }
    }

    property FileView themeFile: FileView {
        path: Qt.resolvedUrl(Quickshell.env("HOME") + "/.cache/43pr/quickshell-theme.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.palette = JSON.parse(text())
                root.paletteReady = true
            } catch (e) {
                console.warn("Theme.qml: malformed quickshell-theme.json: " + e)
            }
            root.borderTimer.restart()
            root.settleTimer.restart()   // <-- added
        }
    }
}