pragma ComponentBehavior: Bound
import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris

// Lock screen (ext-session-lock) with a settings window.
//
//   qs ipc call lock lock       lock the session
//   qs ipc call lock settings   open a NON-locking preview + the settings window
//   qs ipc call lock preview    same preview, without the settings window
//
// Right-click anywhere on the screen (preview or real lock) opens the settings.
// Settings are cosmetic only. Saved to state/lock-state.json.
//
// Why the settings live inside the lock surface: while the session is locked
// the compositor only shows lock surfaces, so a separate PanelWindow (like the
// power menu's settings window) would be invisible. The preview mode exists so
// you can tweak the look without locking.
//
// SAFETY: a session lock stays active if quickshell crashes. Keep a TTY ready.

Scope {
    id: root

    // 12/24h comes from the Bar settings page (bar-state.json)
    property bool clock24: true
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (typeof j.clock24 === "boolean") root.clock24 = j.clock24
            } catch (e) {}
        }
    }

    // ======================================================================
    // runtime state
    // ======================================================================
    property string buffer: ""
    property bool checking: false
    property bool failed: false
    property string failText: ""

    property bool previewing: false
    property var previewScreen: null
    property bool wantSettings: false
    property string shotMode: "lock"
    property string startAction: ""
    signal idle()

    // true while anything exists that must NOT be destroyed
    readonly property bool busy: sessionLock.locked || previewing || shot.running || unlocking
    onBusyChanged: if (busy) idleCheck.stop(); else idleCheck.restart()
    // grace period so the unlock request reaches the compositor before we get destroyed
    Timer { id: idleCheck; interval: 1500; onTriggered: if (!root.busy) root.idle() }

    function dispatch(a) {
        switch (a) {
        case "lock":     lockNow(); break
        case "unlock":   if (checking) cancelAuth(); unlock(); break
        case "toggle":   sessionLock.locked ? unlock() : lockNow(); break
        case "preview":  previewing ? closePreview() : previewNow(false); break
        case "settings": previewing ? closePreview() : previewNow(true); break
        }
    }

    // PAM service from /etc/pam.d ("login" doesn't depend on hyprlock being installed)
    readonly property string pamConfig: "login"

    // users offered by the switch button (regular accounts, you first)
    property var users: []
    property int userIdx: 0
    readonly property string activeUser: users.length > 0 ? users[userIdx % users.length] : sysUser
    readonly property bool ownUser: activeUser === sysUser

    function cycleUser() {
        if (users.length < 2 || checking) return
        userIdx = (userIdx + 1) % users.length
        buffer = ""
        failed = false
    }

    Process {
        id: usersProc
        running: true
        command: ["sh", "-c",
            "getent passwd | awk -F: '$3>=1000 && $3<60000 && $7 !~ /(nologin|false)$/ {print $1}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").map(s => s.trim()).filter(s => s !== "")
                const me = root.sysUser
                root.users = me !== "" ? [me].concat(l.filter(u => u !== me)) : l
                root.userIdx = 0
            }
        }
    }

    // hyprlock used Roboto Mono; use Theme.fontFamily to follow the hub font
    readonly property string fontFamily: cfg.font === "theme" ? Theme.fontFamily : (cfg.font ?? "Roboto Mono")
    readonly property string iconFont: Theme.iconFont

    // profile picture (same files as the system page) + name
    readonly property string imgDir: Quickshell.env("HOME") + "/.config/quickshell/assets/imgs"
    readonly property string pfpCustom: imgDir + "/pfp_custom"
    readonly property string pfpDefault: imgDir + "/pfp3.png"
    readonly property string sysUser: Quickshell.env("USER") || ""
    readonly property string userDisplay: (cfg.userText !== "" && ownUser) ? cfg.userText : activeUser

    // layout name -> short label (hyprlock's $LAYOUT[en,ru])
    readonly property var layoutShort: ({
        "English (US)": "en",
        "Russian": "ru"
    })

    // ======================================================================
    // settings spec
    // ======================================================================
    readonly property var numSpec: ({
        // general
        fadeMs:         { min: 0,    max: 1000, def: 350, step: 50, unit: " ms" },
        fadeOutMs:      { min: 0,    max: 1000, def: 450, step: 50, unit: " ms" },
        slideMs:        { min: 0,    max: 1500, def: 400, step: 50, unit: " ms" },
        revealMs:       { min: 0,    max: 1000, def: 300, step: 50, unit: " ms" },
        blur:           { min: 0,    max: 100,  def: 85,  step: 5,  unit: "%" },
        dim:            { min: 0,    max: 100,  def: 0,   step: 5,  unit: "%" },
        // input field
        fieldScale:     { min: 50,   max: 200,  def: 90,  step: 5,  unit: "%" },
        fieldWidth:     { min: 8,    max: 60,   def: 20,  step: 1,  unit: "%" },
        fieldHeight:    { min: 2,    max: 12,   def: 5,   step: 1,  unit: "%" },
        outlineWidth:   { min: 0,    max: 10,   def: 1,   step: 1,  unit: "px" },
        fieldRadius:    { min: 0,    max: 60,   def: 25,  step: 1,  unit: "px" },
        dotSize:        { min: 5,    max: 60,   def: 18,  step: 1,  unit: "%" },
        dotSpacing:     { min: 0,    max: 100,  def: 30,  step: 5,  unit: "%" },
        fieldOffsetY:   { min: -400, max: 400,  def: 0,   step: 5,  unit: "px" },
        fieldBgOpacity: { min: 0,    max: 100,  def: 15,  step: 5,  unit: "%" },
        // text sizes
        timeSize:       { min: 20,   max: 160,  def: 70,  step: 2,  unit: "px" },
        dateSize:       { min: 8,    max: 48,   def: 18,  step: 1,  unit: "px" },
        layoutSize:     { min: 8,    max: 40,   def: 14,  step: 1,  unit: "px" },
        mediaSize:      { min: 8,    max: 40,   def: 15,  step: 1,  unit: "px" },
        controlSize:    { min: 10,   max: 48,   def: 18,  step: 1,  unit: "px" },
        // positions (px at 1080p; top-based for time/date, centre-based for the rest)
        timeY:          { min: 0,    max: 600,  def: 130, step: 5,  unit: "px" },
        dateY:          { min: 0,    max: 700,  def: 250, step: 5,  unit: "px" },
        layoutY:        { min: -540, max: 540,  def: 70,  step: 5,  unit: "px" },
        mediaY:         { min: -540, max: 540,  def: 300, step: 5,  unit: "px" },
        controlsY:      { min: -540, max: 540,  def: 345, step: 5,  unit: "px" },
        mediaWidth:     { min: 10,   max: 60,   def: 15,  step: 1,  unit: "%" },
        controlSpacing: { min: 30,   max: 120,  def: 50,  step: 2,  unit: "px" },
        // spacing between clock, date and profile
        stackGap:       { min: 0,    max: 100,  def: 10,  step: 1,  unit: "px" },
        ampmGap:        { min: 0,    max: 60,   def: 14,   step: 1,  unit: "px" },
        // clock extras
        minuteSize:     { min: 20,   max: 160,  def: 70,  step: 2,  unit: "px" },
        secondsSize:    { min: 8,    max: 160,  def: 40,  step: 2,  unit: "px" },
        vertSpacing:    { min: -80,  max: 40,   def: -10, step: 1,  unit: "px" },
        letterSpacing:  { min: 0,    max: 20,   def: 0,   step: 1,  unit: "px" },
        hourOpacity:    { min: 0,    max: 100,  def: 100, step: 5,  unit: "%" },
        minuteOpacity:  { min: 0,    max: 100,  def: 100, step: 5,  unit: "%" },
        secondsOpacity: { min: 0,    max: 100,  def: 100, step: 5,  unit: "%" },
        dateOpacity:    { min: 0,    max: 100,  def: 100, step: 5,  unit: "%" },
        gradStart:      { min: 0,    max: 100,  def: 0,   step: 5,  unit: "%" },
        gradEnd:        { min: 0,    max: 100,  def: 70,  step: 5,  unit: "%" },
        dotGradStart:   { min: 0,    max: 100,  def: 0,   step: 5,  unit: "%" },
        dotGradEnd:     { min: 0,    max: 100,  def: 100, step: 5,  unit: "%" },
        outlineGradStart: { min: 0,  max: 100,  def: 0,   step: 5,  unit: "%" },
        outlineGradEnd:   { min: 0,  max: 100,  def: 100, step: 5,  unit: "%" },
        // profile
        pfpSize:        { min: 40,   max: 300,  def: 100, step: 5,  unit: "px" },
        pfpY:           { min: 0,    max: 1000, def: 330, step: 5,  unit: "px" },
        pfpOpacity:     { min: 10,   max: 100,  def: 75,  step: 5,  unit: "%" },
        userSize:       { min: 8,    max: 48,   def: 16,  step: 1,  unit: "px" },
        userGap:        { min: 0,    max: 60,   def: 10,  step: 1,  unit: "px" }
    })

    readonly property var boolDefaults: ({
        useScreenshot: true,
        showTime: true,
        showDate: true,
        showLayout: true,
        showCaps: true,
        showMedia: true,
        showControls: true,
        clockSeconds: false,
        fadeOnEmpty: false,
        showFailText: true,
        dateMonthFirst: true,
        ampmLower: false,
        showPfp: true,
        showUser: true,
        showSwitchUser: true,
        hideUntilKey: true,
        clockVertical: false,
        clockBold: false,
        showAmPm: true,
        clockGradient: true,
        dotGradient: true,
        outlineGradient: false,
        dotAnim: true,
        settleZoom: true,
        centerClock: true
    })

    readonly property var colorChoices: [
        { id: "accent",  label: "Accent" },
        { id: "accent2", label: "Accent 2" },
        { id: "text",    label: "Text" },
        { id: "textDim", label: "Dim text" },
        { id: "danger",  label: "Danger" },
        { id: "ok",      label: "OK" },
        { id: "bg",      label: "Background" },
        { id: "black",   label: "Black" },
        { id: "white",   label: "White" }
    ]

    readonly property var colorDefaults: ({
        outlineColor: "accent2",    // $lock_outline
        checkColor:   "accent2",    // $lock_check
        failColor:    "danger",     // $lock_fail
        dotColor:     "text",       // $lock_font
        timeColor:    "text",       // $lock_time
        dateColor:    "textDim",    // $lock_date
        layoutColor:  "textDim",    // $lock_layout
        mediaColor:   "textDim",
        userColor:    "textDim",
        minuteColor:  "text",
        secondsColor: "text",
        gradColorA:   "white",
        gradColorB:   "textDim",
        dotGradColorA: "white",
        dotGradColorB: "accent2",
        outlineGradColorA: "accent",
        outlineGradColorB: "accent2"
    })

    // fonts we would like to offer (exact family names); only installed ones are shown.
    // "theme" (always offered) follows Theme.fontFamily. Add more names here.
    readonly property var fontCandidates: [
        "Roboto Mono", "JetBrains Mono", "JetBrainsMono Nerd Font", "Iosevka Nerd Font",
        "Fira Code", "Hack", "IBM Plex Mono", "Source Code Pro", "Cascadia Code",
        "FiraCode Nerd Font", "Hack Nerd Font", "CaskaydiaCove Nerd Font",
        "Inter", "Roboto", "Ubuntu", "Noto Sans", "Verdana"
    ]
    property var installedFonts: ({})
    readonly property var fontChoices:
        [{ id: "theme", label: "Theme font" }].concat(
            fontCandidates.filter(f => installedFonts[f] === true).map(f => ({ id: f, label: f })))

    // fc-list prints one line per face, e.g. "JetBrains Mono,JetBrains Mono NL"
    Process {
        id: fontsProc
        command: ["sh", "-c", "fc-list : family"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                text.split("\n").forEach(line => {
                    line.split(",").forEach(n => { n = n.trim(); if (n !== "") found[n] = true })
                })
                root.installedFonts = found
            }
        }
    }

    readonly property var defaults: {
        const o = {}
        for (const k in numSpec) o[k] = numSpec[k].def
        for (const k in boolDefaults) o[k] = boolDefaults[k]
        for (const k in colorDefaults) o[k] = colorDefaults[k]
        o.font = "Roboto Mono"
        o.userText = ""
        o.dateFormat = "short"
        return o
    }

    // current values (reassigned as a whole so bindings update)
    property var cfg: defaults

    function setCfg(k, v) {
        if (cfg[k] === v) return
        const o = Object.assign({}, cfg)
        o[k] = v
        cfg = o
    }

    readonly property bool modified: {
        for (const k in defaults)
            if (cfg[k] !== defaults[k]) return true
        return false
    }

    function themeColor(id) {
        switch (id) {
        case "accent":  return Theme.accentSolid
        case "accent2": return Theme.accent2
        case "text":    return Theme.text
        case "textDim": return Theme.textDim
        case "danger":  return Theme.danger
        case "ok":      return Theme.ok
        case "bg":      return Theme.bgPanel
        case "black":   return Qt.rgba(0, 0, 0, 1)
        case "white":   return Qt.rgba(1, 1, 1, 1)
        }
        return Theme.text
    }
    function colorOf(key) { return themeColor(cfg[key]) }
    function colorLabel(id) {
        const c = colorChoices.find(x => x.id === id)
        return c ? c.label : id
    }

    function clampNum(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function fmt(k, v) { return v + numSpec[k].unit }

    function setNumber(k, v) {
        const s = numSpec[k]
        const snapped = Math.round((v - s.min) / s.step) * s.step + s.min
        setCfg(k, clampNum(Math.round(snapped), s.min, s.max))
    }
    function toggleBool(k) { setCfg(k, !cfg[k]); saveState() }
    function cycleColor(k, dir) {
        const n = colorChoices.length
        let i = colorChoices.findIndex(c => c.id === cfg[k])
        if (i < 0) i = 0
        setCfg(k, colorChoices[((i + dir) % n + n) % n].id)
        saveState()
    }
    function fontLabel(id) {
        const f = fontChoices.find(x => x.id === id)
        return f ? f.label : id
    }
    function cycleFont(dir) {
        const n = fontChoices.length
        let i = fontChoices.findIndex(f => f.id === cfg.font)
        if (i < 0) i = 0
        setCfg("font", fontChoices[((i + dir) % n + n) % n].id)
        saveState()
    }
    function resetAll() { cfg = defaults; saveState() }

    readonly property var dateFormatChoices: [
        { id: "long",    label: "Long" },
        { id: "short",   label: "Short" },
        { id: "numeric", label: "Numeric" }
    ]
    function dateFormatLabel() {
        const c = dateFormatChoices.find(x => x.id === cfg.dateFormat)
        return c ? c.label : "Long"
    }
    function cycleDateFormat(dir) {
        const n = dateFormatChoices.length
        let i = dateFormatChoices.findIndex(x => x.id === cfg.dateFormat)
        if (i < 0) i = 0
        setCfg("dateFormat", dateFormatChoices[((i + dir) % n + n) % n].id)
        saveState()
    }

    // clock pieces (the view lays them out horizontally or stacked)
    function hourText(d) { return clock24 ? Qt.formatDateTime(d, "hh") : String(d.getHours() % 12 || 12) }
    function ampmText(d) { return Qt.formatDateTime(d, cfg.ampmLower ? "ap" : "AP") }

    // theme colour with its own opacity slider applied
    function fadeOf(colorKey, opKey) {
        const c = colorOf(colorKey)
        return Qt.rgba(c.r, c.g, c.b, c.a * clampNum(cfg[opKey], 0, 100) / 100)
    }

    function dateFmt() {
        const m = cfg.dateMonthFirst
        switch (cfg.dateFormat) {
        case "short":   return m ? "ddd MMM d" : "ddd d MMM"
        case "numeric": return m ? "MM/dd/yyyy" : "dd/MM/yyyy"
        }
        return m ? "dddd, MMMM dd, yyyy" : "dddd, dd MMMM yyyy"
    }

    // ======================================================================
    // settings window state (position / zoom / folded sections)
    // ======================================================================
    readonly property real zoomMin: 0.6
    readonly property real zoomMax: 2.0
    readonly property real zoomStep: 0.05
    readonly property int keepVisible: 40

    property bool settingsOpen: false
    property string settingsScreenName: ""
    property real settingsScreenW: 1920
    property real settingsScreenH: 1080
    property real settingsZoom: 1.0
    property bool settingsPosSet: false
    property real settingsX: 0
    property real settingsY: 0
    property bool settingsDragging: false
    property var collapsedSections: ({ general: true, layout: true, sizes: true, field: true, appearance: true, colors: true, gradient: true, content: true })

    // same source as the power menu: settingsScale from state/hub.json (clamped 0.6-1.2)
    property real hubScale: 1.0
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const h = JSON.parse(text())
                if (typeof h.settingsScale === "number")
                    root.hubScale = Math.max(0.6, Math.min(1.2, h.settingsScale))
            } catch (e) {}
        }
    }

    readonly property real settingsU: (settingsScreenH / 1080) * hubScale * settingsZoom
    readonly property real settingsWinW: Math.round(Math.min(440 * settingsU, settingsScreenW * 0.95))
    readonly property real settingsWinH: Math.round(Math.min(640 * settingsU, settingsScreenH * 0.88))

    function clampSX(x) {
        return Math.round(Math.max(keepVisible - settingsWinW, Math.min(settingsScreenW - keepVisible, x)))
    }
    function clampSY(y) {
        return Math.round(Math.max(0, Math.min(settingsScreenH - keepVisible, y)))
    }
    readonly property real settingsEffX: settingsPosSet
        ? clampSX(settingsX) : Math.round((settingsScreenW - settingsWinW) / 2)
    readonly property real settingsEffY: settingsPosSet
        ? clampSY(settingsY) : Math.round((settingsScreenH - settingsWinH) / 2)

    function setSettingsPos(x, y) {
        settingsX = clampSX(x)
        settingsY = clampSY(y)
        settingsPosSet = true
    }
    function setSettingsZoom(z) {
        const nz = Math.max(zoomMin, Math.min(zoomMax, Math.round(z * 100) / 100))
        if (nz === settingsZoom) return
        if (settingsPosSet) {
            const cx = settingsEffX + settingsWinW / 2
            const cy = settingsEffY + settingsWinH / 2
            settingsZoom = nz
            settingsX = clampSX(cx - settingsWinW / 2)
            settingsY = clampSY(cy - settingsWinH / 2)
        } else {
            settingsZoom = nz
        }
        saveTimer.restart()
    }
    function resetSettingsWindow() {
        settingsPosSet = false
        settingsZoom = 1.0
        saveState()
    }
    function isCollapsed(k) { return collapsedSections[k] === true }
    function toggleSection(k) {
        const o = Object.assign({}, collapsedSections)
        if (o[k]) delete o[k]; else o[k] = true
        collapsedSections = o
        saveTimer.restart()
    }
    function cellW(p) {
        if (!p) return 0
        if (p.columns !== undefined && p.columns > 1 && p.columnSpacing !== undefined)
            return Math.floor((p.width - (p.columns - 1) * p.columnSpacing) / p.columns)
        return p.width
    }

    function openSettings(screenName, w, h) {
        settingsScreenName = screenName
        settingsScreenW = w
        settingsScreenH = h
        settingsDragging = false
        settingsOpen = true
    }
    function closeSettings() {
        settingsOpen = false
        settingsDragging = false
    }

    Timer { id: saveTimer; interval: 400; onTriggered: root.saveState() }

    // ======================================================================
    // persistence
    // ======================================================================
    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/lock-state.json"

    function saveState() {
        const s = Object.assign({}, cfg)
        s.settingsZoom = settingsZoom
        s.collapsed = collapsedSections
        if (settingsPosSet) { s.settingsX = settingsX; s.settingsY = settingsY }
        stateFile.setText(JSON.stringify(s))
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(stateFile.text())
                const o = Object.assign({}, root.defaults)
                for (const k in root.numSpec)
                    if (typeof s[k] === "number")
                        o[k] = root.clampNum(Math.round(s[k]), root.numSpec[k].min, root.numSpec[k].max)
                for (const k in root.boolDefaults)
                    if (typeof s[k] === "boolean") o[k] = s[k]
                for (const k in root.colorDefaults)
                    if (typeof s[k] === "string" && root.colorChoices.some(c => c.id === s[k]))
                        o[k] = s[k]
                if (typeof s.font === "string" && s.font !== "")
                    o.font = s.font
                if (typeof s.userText === "string")
                    o.userText = s.userText.slice(0, 40)
                if (["long", "short", "numeric"].indexOf(s.dateFormat) >= 0)
                    o.dateFormat = s.dateFormat
                root.cfg = o
                if (s.collapsed && typeof s.collapsed === "object" && !Array.isArray(s.collapsed))
                    root.collapsedSections = s.collapsed
                if (typeof s.settingsZoom === "number")
                    root.settingsZoom = root.clampNum(s.settingsZoom, root.zoomMin, root.zoomMax)
                if (typeof s.settingsX === "number" && typeof s.settingsY === "number") {
                    root.settingsX = s.settingsX
                    root.settingsY = s.settingsY
                    root.settingsPosSet = true
                }
            } catch (e) {
                console.warn("lock: could not read saved state:", e)
            }
        }
    }

    // ======================================================================
    // wallpaper (written by commands.sh -> ~/.cache/43pr/last-wallpaper)
    // videos / GIFs use the first-frame PNG that commands.sh already extracts
    // ======================================================================
    property string wallpaperSrc: ""

    function fileUrl(p) {
        return "file://" + encodeURI(p).replace(/#/g, "%23")
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/43pr/last-wallpaper"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const p = text().trim()
            if (p === "") return
            const low = p.toLowerCase()
            const base = p.split("/").pop().replace(/\.[^.]*$/, "")
            const animated = /\.(mp4|mkv|webm|mov|gif)$/.test(low)
            root.wallpaperSrc = animated
                ? Quickshell.env("HOME") + "/.cache/43pr/gif-frames/" + base + ".png"
                : p
        }
    }

    // ======================================================================
    // services
    // ======================================================================
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // same player selection as the bar's media module
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying)
            ?? ps.find(p => (p.trackTitle ?? "") !== "")
            ?? ps[0] ?? null
    }
    readonly property bool playing: player !== null && player.isPlaying === true
    readonly property string nowPlaying: player
        ? ((player.trackArtist ? player.trackArtist + " - " : "") + (player.trackTitle ?? ""))
        : ""

    function mediaAct(kind) {
        const p = root.player
        if (!p) return
        if (kind === "toggle") {
            if (p.canTogglePlaying) p.togglePlaying()
            else if (p.isPlaying && p.canPause) p.pause()
            else if (p.canPlay) p.play()
        }
        else if (kind === "next") { if (p.canGoNext) p.next() }
        else { if (p.canGoPrevious) p.previous() }
    }

    // ======================================================================
    // keyboard layout + Caps Lock (HyprlandXkb is not available in every
    // Quickshell build, so ask hyprctl instead)
    // ======================================================================
    property string layoutName: ""
    property bool capsLock: false

    Process {
        id: kbProc
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const kb = j.keyboards.find(k => k.main) ?? j.keyboards[0]
                    if (kb) {
                        root.layoutName = kb.active_keymap ?? ""
                        root.capsLock = kb.capsLock === true
                    }
                } catch (e) {}
            }
        }
    }
    Timer {
        id: kbTimer
        interval: 60
        onTriggered: if (!kbProc.running) kbProc.running = true
    }
    function refreshKb() { kbTimer.restart() }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") root.refreshKb()
        }
    }
    Component.onCompleted: {
        refreshKb()
        fontsProc.running = true
        if (startAction !== "") dispatch(startAction)
        if (!busy) idleCheck.restart()   // a no-op action must not keep us loaded forever
    }

    // ======================================================================
    // lock / preview lifecycle
    // ======================================================================
    function shotPath(name) {
        return (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qslock-" + name + ".png"
    }

    function pickScreen() {
        const mon = Hyprland.focusedMonitor
        if (mon) {
            const s = Quickshell.screens.find(x => x.name === mon.name)
            if (s) return s
        }
        return Quickshell.screens[0]
    }

    function resetInput() {
        buffer = ""
        failed = false
        checking = false
        awake = false
        idleTimer.stop()
        previewTimer.stop()
        userIdx = 0
    }

    // ---- hide until key press ----
    property bool awake: false
    readonly property bool uiShown: !cfg.hideUntilKey || awake || settingsOpen
                                    || buffer !== "" || checking

    // true once the user interacts: the centred clock moves up
    readonly property bool typing: awake || settingsOpen || buffer !== "" || checking || failed

    function wake() {
        if (!cfg.hideUntilKey) return
        awake = true
        idleTimer.restart()
    }
    // a failed attempt wakes the UI so the fail text is seen
    onFailedChanged: if (failed) wake()

    Timer {
        id: idleTimer
        interval: 5000
        onTriggered: {
            if (root.buffer !== "" || root.checking) restart()
            else root.awake = false
        }
    }

    // grab every output first, then lock/preview, so the background is the desktop
    function startShot(mode) {
        resetInput()
        refreshKb()
        shotMode = mode
        shotTaken = false
        shotDone = false
        shotTimeout.restart()
        const names = Quickshell.screens.map(s => s.name)
        const dir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
        shot.command = ["sh", "-c",
            "d=\"$1\"; shift; for o in \"$@\"; do grim -o \"$o\" \"$d/qslock-$o.png\" & done; wait",
            "sh", dir].concat(names)
        shot.running = true
    }

    property bool unlocking: false
    property bool shotTaken: false
    property bool shotDone: false

    function lockNow() {
        if (sessionLock.locked || shot.running || unlocking) return
        if (previewing) doClosePreview()
        startShot("lock")
    }

    // fade the view out first, then actually release the lock
    function beginFadeOut() {
        if (unlocking) return
        if (cfg.fadeOutMs <= 0) { finishFadeOut(); return }
        unlocking = true
        fadeOutTimer.interval = cfg.fadeOutMs + 80
        fadeOutTimer.restart()
    }
    function finishFadeOut() {
        if (sessionLock.locked) sessionLock.locked = false
        else previewing = false
        settingsOpen = false
        unlocking = false
        resetInput()
    }
    Timer { id: fadeOutTimer; onTriggered: root.finishFadeOut() }

    function unlock() { beginFadeOut() }

    function previewNow(withSettings) {
        if (sessionLock.locked || shot.running || previewing) return
        previewScreen = pickScreen()
        wantSettings = withSettings
        startShot("preview")
    }

    function closePreview() { beginFadeOut() }

    // immediate close, no animation (used when locking from a preview)
    function doClosePreview() {
        previewing = false
        settingsOpen = false
        resetInput()
    }

    function afterShot() {
        if (shotDone) return
        shotDone = true
        shotTimeout.stop()
        if (shotMode === "lock") {
            sessionLock.locked = true
        } else {
            previewing = true
            if (wantSettings && previewScreen)
                openSettings(previewScreen.name, previewScreen.width, previewScreen.height)
        }
    }

    // grim can stall on an idle (empty) workspace, so don't wait for it forever
    Timer {
        id: shotTimeout
        interval: 150
        onTriggered: {
            if (root.shotDone) return
            root.shotTaken = false          // fade from the wallpaper instead
            root.afterShot()
            shot.running = false
            Quickshell.execDetached(["pkill", "-x", "grim"])
        }
    }

    Process {
        id: shot
        onExited: (code, status) => {
            if (root.shotDone) return       // deadline already passed
            root.shotTaken = (code === 0)
            root.afterShot()
        }
    }

    // ======================================================================
    // authentication
    // ======================================================================
    function submit(isPreview) {
        if (checking || buffer === "") return
        checking = true
        failed = false
        if (isPreview) { previewTimer.restart(); return }   // fake attempt
        authWatchdog.restart()
        if (!pam.start()) failAuth("Could not start authentication")
    }

    function failAuth(msg) {
        authWatchdog.stop()
        failText = msg
        buffer = ""
        checking = false
        failed = true
    }

    function cancelAuth() {
        authWatchdog.stop()
        pam.abort()
        checking = false
    }

    Timer {
        id: authWatchdog
        interval: 15000
        onTriggered: {
            pam.abort()
            root.failAuth("Authentication timed out")
        }
    }

    Timer {
        id: previewTimer
        interval: 700
        onTriggered: {
            root.checking = false
            root.failText = "Authentication failed (preview)"
            root.buffer = ""
            root.failed = true
        }
    }

    PamContext {
        id: pam
        config: root.pamConfig
        user: root.activeUser

        onPamMessage: {
            if (this.responseRequired)
                this.respond(root.buffer)
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                authWatchdog.stop()
                root.unlock()
                return
            }
            root.failAuth((pam.message && pam.message !== "") ? pam.message : "Authentication failed")
        }
        onError: root.failAuth("Authentication error")
    }

    function handleKey(event, isPreview) {
        event.accepted = true
        if (unlocking) return
        wake()
        refreshKb()
        if (event.key === Qt.Key_Escape) {
            if (settingsOpen) closeSettings()
            else if (isPreview) closePreview()
            else { if (checking) cancelAuth(); buffer = ""; failed = false }
            return
        }
        if (checking) return

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            submit(isPreview)
            return
        }
        if (event.key === Qt.Key_Backspace) {
            failed = false
            buffer = (event.modifiers & Qt.ControlModifier) ? "" : buffer.slice(0, -1)
            return
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) {
            if (event.key === Qt.Key_U) buffer = ""
            return
        }
        if (event.text.length > 0 && event.text.charCodeAt(0) >= 32
                && event.text.charCodeAt(0) !== 127) {
            failed = false
            buffer += event.text
        }
    }

    // ======================================================================
    // inline components (declared before use, in dependency order)
    // settings rows are mouse-only: the keyboard types the password
    // ======================================================================
    component SecHeader: Item {
        id: sh
        property string skey: ""
        property string label: ""
        readonly property real u: root.settingsU
        width: parent.width
        height: 34 * u

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 3 * sh.u
            text: sh.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeSection * sh.u
            font.bold: true
            color: Theme.text
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 4 * sh.u
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 3 * sh.u
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody * sh.u
            color: Theme.textDim
            rotation: root.isCollapsed(sh.skey) ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleSection(sh.skey)
        }
    }

    component SliderRow: Item {
        id: sr
        property string key: ""
        property string label: ""
        readonly property real u: root.settingsU
        readonly property var spec: root.numSpec[key]
        readonly property real value: root.cfg[key]
        readonly property real frac: (value - spec.min) / (spec.max - spec.min)

        width: root.cellW(parent)
        height: 42 * u
        opacity: enabled ? 1 : 0.4

        Text {
            y: 4 * sr.u
            width: parent.width - valueText.implicitWidth - 6 * sr.u
                   - (srReset.visible ? srReset.width + 8 * sr.u : 0)
            elide: Text.ElideRight
            text: sr.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * sr.u
            color: Theme.text
        }
        Text {
            id: valueText
            y: 4 * sr.u
            anchors.right: parent.right
            text: root.fmt(sr.key, sr.value)
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * sr.u
            color: Theme.textDim
        }
        // Reset this slider to its default (only shown when it was changed)
        Text {
            id: srReset
            visible: sr.value !== sr.spec.def
            anchors.right: valueText.left
            anchors.rightMargin: 8 * sr.u
            y: 4 * sr.u
            text: "\uf0e2"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody * sr.u
            color: srResetArea.containsMouse ? Theme.accentSolid : Theme.textDim

            MouseArea {
                id: srResetArea
                anchors.fill: parent
                anchors.margins: -5 * sr.u
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: sr.enabled
                onClicked: {
                    root.setCfg(sr.key, sr.spec.def)
                    root.saveState()
                }
            }
        }

        Rectangle {
            id: track
            y: 28 * sr.u
            width: parent.width
            height: 4 * sr.u
            radius: height / 2
            color: Theme.alpha(Theme.text, 0.12)

            Rectangle {
                width: parent.width * sr.frac
                height: parent.height
                radius: parent.radius
                color: Theme.accentSolid
            }
            Rectangle {
                x: parent.width * sr.frac - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 12 * sr.u
                height: width
                radius: width / 2
                color: Theme.accentSolid
            }
        }
        MouseArea {
            x: 0
            y: 20 * sr.u
            width: parent.width
            height: 22 * sr.u
            cursorShape: Qt.PointingHandCursor
            function apply(mx) {
                const f = Math.max(0, Math.min(1, mx / width))
                root.setNumber(sr.key, sr.spec.min + f * (sr.spec.max - sr.spec.min))
            }
            onPressed: mouse => apply(mouse.x)
            onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
            onReleased: root.saveState()
            onDoubleClicked: { root.setCfg(sr.key, sr.spec.def); root.saveState() }
        }
    }

    component ToggleRow: Item {
        id: tr
        property string key: ""
        property string label: ""
        readonly property real u: root.settingsU
        readonly property bool on: root.cfg[key] === true

        width: root.cellW(parent)
        height: 30 * u
        opacity: enabled ? 1 : 0.4

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 42 * tr.u
            elide: Text.ElideRight
            text: tr.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * tr.u
            color: Theme.text
        }
        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 32 * tr.u
            height: 16 * tr.u
            radius: height / 2
            color: tr.on ? Theme.alpha(Theme.accentSolid, 0.35) : Theme.alpha(Theme.text, 0.12)
            border.width: 1
            border.color: tr.on ? Theme.accentSolid : Theme.alpha(Theme.text, 0.2)
            Behavior on color { ColorAnimation { duration: 100 } }

            Rectangle {
                x: tr.on ? parent.width - width - 2 * tr.u : 2 * tr.u
                anchors.verticalCenter: parent.verticalCenter
                width: 10 * tr.u
                height: width
                radius: width / 2
                color: tr.on ? Theme.accentSolid : Theme.textDim
                Behavior on x { NumberAnimation { duration: 100 } }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleBool(tr.key)
        }
    }

    component ColorPickRow: Item {
        id: cr
        property string key: ""
        property string label: ""
        readonly property real u: root.settingsU

        width: root.cellW(parent)
        height: 30 * u

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: cr.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * cr.u
            color: Theme.text
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * cr.u
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 10 * cr.u
                height: width
                radius: width / 2
                color: root.colorOf(cr.key)
                border.width: 1
                border.color: Theme.alpha(Theme.text, 0.25)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.colorLabel(root.cfg[cr.key])
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textSizeBody * cr.u
                color: Theme.textDim
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => root.cycleColor(cr.key, mouse.button === Qt.RightButton ? -1 : 1)
        }
    }

    component FontPickRow: Item {
        id: fr
        readonly property real u: root.settingsU

        width: root.cellW(parent)
        height: 30 * u

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Font"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * fr.u
            color: Theme.text
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.fontLabel(root.cfg.font)
            font.family: root.fontFamily
            font.pixelSize: Theme.textSizeBody * fr.u
            color: Theme.textDim
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => root.cycleFont(mouse.button === Qt.RightButton ? -1 : 1)
        }
    }
    component ActionButton: Rectangle {
        id: ab
        property string label: ""
        property bool primary: false
        signal clicked()
        readonly property real u: root.settingsU

        implicitWidth: abText.implicitWidth + 24 * u
        implicitHeight: 28 * u
        radius: Math.min(8 * u, Theme.radius * u)
        opacity: enabled ? 1 : 0.4
        color: primary ? Theme.alpha(Theme.accentSolid, abArea.containsMouse ? 0.35 : 0.22)
                       : (abArea.containsMouse ? Theme.alpha(Theme.text, 0.1) : "transparent")
        border.width: 1
        border.color: primary ? Theme.accentSolid : Theme.alpha(Theme.text, 0.2)

        Text {
            id: abText
            anchors.centerIn: parent
            text: ab.label
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody * ab.u
            font.bold: ab.primary
            color: Theme.text
        }
        MouseArea {
            id: abArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: ab.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: ab.clicked()
        }
    }

    component LockMarquee: Item {
        id: m
        property string text: ""
        property bool playing: false
        property real maxW: 300
        property color color: "white"
        property real pixelSize: 15
        property int stepPx: 1
        property bool scrollOn: true

        readonly property int gap: 20
        readonly property int interval: 33
        readonly property int holdMs: 2500

        readonly property real textW: measure.implicitWidth
        readonly property bool animating: scrollOn && playing && textW > maxW
        readonly property real titleW: Math.min(textW, maxW)

        property int scrollX: 0
        property bool hold: true

        implicitWidth: titleW
        implicitHeight: measure.implicitHeight

        Text {
            id: measure
            visible: false
            text: m.text
            font.family: root.fontFamily
            font.pixelSize: m.pixelSize
        }

        onAnimatingChanged: { scrollX = 0; hold = true }
        onTextChanged: { scrollX = 0; hold = true }
        onMaxWChanged: { scrollX = 0; hold = true }

        Timer {
            interval: m.holdMs
            repeat: false
            running: m.animating && m.hold
            onTriggered: m.hold = false
        }
        Timer {
            interval: m.interval
            repeat: true
            running: m.animating && !m.hold
            onTriggered: {
                m.scrollX -= m.stepPx
                if (m.scrollX <= -(m.textW + m.gap)) {
                    m.scrollX = 0
                    m.hold = true
                }
            }
        }

        Item {
            width: m.titleW
            height: parent.height
            clip: true

            Row {
                x: m.animating ? m.scrollX : 0
                spacing: m.gap
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: m.animating ? 2 : 1
                    delegate: Text {
                        required property int index
                        text: m.text
                        color: m.color
                        font.family: root.fontFamily
                        font.pixelSize: m.pixelSize
                        renderType: Text.NativeRendering
                        width: index === 0 ? (m.animating ? m.textW : m.titleW) : implicitWidth
                        elide: index === 0 && !m.animating ? Text.ElideRight : Text.ElideNone
                    }
                }
            }
        }
    }

    component SettingsCard: Item {
        id: card
        property Item view: null
        readonly property real u: root.settingsU

        x: root.settingsEffX
        y: root.settingsEffY
        Component.onDestruction: if (view) view.forceActiveFocus()
        width: root.settingsWinW
        height: root.settingsWinH

        // swallows clicks so they never reach the lock screen behind
        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.AllButtons
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius * card.u
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.text, 0.12)
        }

        // ---- header (drag handle) ----------------------------------------
        Item {
            id: head
            anchors.top: parent.top
            width: parent.width
            height: 52 * card.u

            MouseArea {
                id: headDrag
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real pressX: 0
                property real pressY: 0
                property real startX: 0
                property real startY: 0

                onPressed: mouse => {
                    const p = headDrag.mapToItem(card.view, mouse.x, mouse.y)
                    pressX = p.x
                    pressY = p.y
                    startX = root.settingsEffX
                    startY = root.settingsEffY
                    root.settingsDragging = true
                }
                onPositionChanged: mouse => {
                    if (!root.settingsDragging) return
                    const p = headDrag.mapToItem(card.view, mouse.x, mouse.y)
                    root.setSettingsPos(startX + (p.x - pressX), startY + (p.y - pressY))
                }
                onReleased: {
                    if (!root.settingsDragging) return
                    root.settingsDragging = false
                    root.saveState()
                }
                onCanceled: {
                    if (!root.settingsDragging) return
                    root.settingsDragging = false
                    root.saveState()
                }
                onDoubleClicked: root.resetSettingsWindow()
            }

            Text {
                x: 20 * card.u; y: 8 * card.u
                text: "Lock screen settings"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textSizeSection * card.u
                font.bold: true
                color: Theme.text
            }
            Text {
                x: 20 * card.u; y: 30 * card.u
                text: "Drag · Shift+scroll · Esc"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textSizeSmall * card.u
                color: Theme.textDim
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16 * card.u
                y: 8 * card.u
                width: 26 * card.u; height: 26 * card.u
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "×"
                font.family: Theme.fontFamily
                font.pixelSize: 22 * card.u
                color: closeArea.containsMouse ? Theme.text : Theme.textDim
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: root.closeSettings()
                }
            }
        }

        // ---- scrolling content --------------------------------------------
        Flickable {
            id: flick
            anchors.top: head.bottom
            anchors.topMargin: 2 * card.u
            anchors.bottom: foot.top
            anchors.left: parent.left
            anchors.right: parent.right
            contentWidth: width
            contentHeight: contentCol.height + 12 * card.u
            clip: true
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: contentCol
                x: 20 * card.u
                width: flick.width - 48 * card.u

                // ---------------- GENERAL ----------------
                SecHeader { skey: "general"; label: "General" }
                Column {
                    visible: !root.isCollapsed("general")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Background"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "useScreenshot"; label: "Blurred wallpaper" }
                        FontPickRow {}
                        SliderRow { key: "blur"; label: "Blur"; enabled: root.cfg.useScreenshot }
                        SliderRow { key: "dim"; label: "Dim" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Animation speed"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "fadeMs"; label: "Fade in (lock)" }
                        SliderRow { key: "fadeOutMs"; label: "Fade out (unlock)" }
                        SliderRow { key: "slideMs"; label: "Clock slide (on typing)"; enabled: root.cfg.centerClock }
                        SliderRow { key: "revealMs"; label: "UI reveal (on typing)"; enabled: root.cfg.hideUntilKey }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Behaviour"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "centerClock"; label: "Center clock until key press" }
                        ToggleRow { key: "hideUntilKey"; label: "Hide UI until key press" }
                        ToggleRow { key: "settleZoom"; label: "Settle zoom on lock" }
                    }
                }

                // ---------------- APPEARANCE ----------------
                SecHeader { skey: "appearance"; label: "Appearance" }
                Column {
                    visible: !root.isCollapsed("appearance")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Clock"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "clockVertical"; label: "Vertical clock" }
                        ToggleRow { key: "clockBold"; label: "Bold" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Opacity"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "hourOpacity"; label: "Hour opacity" }
                        SliderRow { key: "minuteOpacity"; label: "Minutes opacity" }
                        SliderRow { key: "secondsOpacity"; label: "Seconds opacity" }
                        SliderRow { key: "dateOpacity"; label: "Date opacity" }
                        SliderRow { key: "pfpOpacity"; label: "Picture opacity"; enabled: root.cfg.showPfp }
                    }
                }

                // ---------------- LAYOUT ----------------
                SecHeader { skey: "layout"; label: "Layout" }
                Column {
                    visible: !root.isCollapsed("layout")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Position"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "timeY"; label: "Time (from top)" }
                        SliderRow { key: "dateY"; label: "Date (min. from top)" }
                        SliderRow { key: "pfpY"; label: "Position (min. from top)" }
                        SliderRow { key: "layoutY"; label: "Layout (from mid)" }
                        SliderRow { key: "mediaY"; label: "Now playing" }
                        SliderRow { key: "controlsY"; label: "Controls" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Spacing"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "stackGap"; label: "Spacing below clock" }
                        SliderRow { key: "userGap"; label: "Name spacing"; enabled: root.cfg.showUser && root.cfg.showPfp }
                        SliderRow { key: "ampmGap"; label: "AM/PM spacing" }
                        SliderRow { key: "vertSpacing"; label: "Line spacing (vertical)"; enabled: root.cfg.clockVertical }
                        SliderRow { key: "letterSpacing"; label: "Letter spacing" }
                        SliderRow { key: "controlSpacing"; label: "Control spacing" }
                    }
                }

                // ---------------- CONTENT ----------------
                SecHeader { skey: "content"; label: "Content" }
                Column {
                    visible: !root.isCollapsed("content")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Clock and date"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "showTime"; label: "Time" }
                        ToggleRow { key: "showDate"; label: "Date" }
                        ToggleRow { key: "clockSeconds"; label: "Seconds" }
                        ToggleRow { key: "showAmPm"; label: "Show AM/PM"; enabled: !root.clock24 }
                        ToggleRow { key: "ampmLower"; label: "Lowercase am/pm"; enabled: !root.clock24 }
                        ToggleRow { key: "dateMonthFirst"; label: "Month first (date)" }
                        Item {
                            width: root.cellW(parent)
                            height: 30 * card.u

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Date format"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody * card.u
                                color: Theme.text
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.dateFormatLabel()
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody * card.u
                                color: Theme.textDim
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => root.cycleDateFormat(mouse.button === Qt.RightButton ? -1 : 1)
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Profile"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "showPfp"; label: "Profile picture" }
                        ToggleRow { key: "showUser"; label: "Name" }
                    }
                    Item {
                        width: parent.width
                        height: 34 * card.u
                        opacity: root.cfg.showUser ? 1 : 0.4

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Name text"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.textSizeBody * card.u
                            color: Theme.text
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.55
                            height: 24 * card.u
                            radius: 6 * card.u
                            color: Theme.alpha(Theme.text, nameInput.activeFocus ? 0.1 : 0.05)
                            border.width: 1
                            border.color: nameInput.activeFocus ? Theme.accentSolid : Theme.alpha(Theme.text, 0.2)

                            TextInput {
                                id: nameInput
                                anchors.fill: parent
                                anchors.leftMargin: 8 * card.u
                                anchors.rightMargin: 8 * card.u
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                enabled: root.cfg.showUser
                                maximumLength: 40
                                selectByMouse: true
                                text: root.cfg.userText
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody * card.u
                                color: Theme.text
                                selectionColor: Theme.accentSolid
                                onTextEdited: { root.setCfg("userText", text); saveTimer.restart() }
                                onAccepted: { nameInput.focus = false; if (card.view) card.view.forceActiveFocus() }
                                Keys.onEscapePressed: event => {
                                    nameInput.focus = false
                                    if (card.view) card.view.forceActiveFocus()
                                    event.accepted = true
                                }
                            }
                            Text {
                                anchors.fill: nameInput
                                verticalAlignment: Text.AlignVCenter
                                visible: nameInput.text === "" && !nameInput.activeFocus
                                text: root.sysUser
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody * card.u
                                color: Theme.textDim
                                opacity: 0.6
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Media and labels"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "showMedia"; label: "Now playing" }
                        ToggleRow { key: "showControls"; label: "Media controls" }
                        ToggleRow { key: "showLayout"; label: "Layout label" }
                        ToggleRow { key: "showCaps"; label: "Caps Lock hint" }
                    }
                }

                // ---------------- SIZE ----------------
                SecHeader { skey: "sizes"; label: "Size" }
                Column {
                    visible: !root.isCollapsed("sizes")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Clock and date"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "timeSize"; label: "Time" }
                        SliderRow { key: "minuteSize"; label: "Minutes size" }
                        SliderRow { key: "secondsSize"; label: "Seconds / AM-PM size" }
                        SliderRow { key: "dateSize"; label: "Date" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Profile"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "pfpSize"; label: "Picture size"; enabled: root.cfg.showPfp }
                        SliderRow { key: "userSize"; label: "Name size"; enabled: root.cfg.showUser }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Media and labels"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "mediaSize"; label: "Now playing" }
                        SliderRow { key: "mediaWidth"; label: "Marquee width" }
                        SliderRow { key: "controlSize"; label: "Media controls" }
                        SliderRow { key: "layoutSize"; label: "Layout label" }
                    }
                }

                // ---------------- COLORS ----------------
                SecHeader { skey: "colors"; label: "Colors" }
                Column {
                    visible: !root.isCollapsed("colors")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Clock and date"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 1
                        ColorPickRow { key: "timeColor"; label: "Hour / time" }
                        ColorPickRow { key: "minuteColor"; label: "Minutes" }
                        ColorPickRow { key: "secondsColor"; label: "Seconds / AM-PM" }
                        ColorPickRow { key: "dateColor"; label: "Date" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Password field"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 1
                        ColorPickRow { key: "dotColor"; label: "Dots" }
                        ColorPickRow { key: "outlineColor"; label: "Outline" }
                        ColorPickRow { key: "checkColor"; label: "Checking" }
                        ColorPickRow { key: "failColor"; label: "Failed" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Other"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 1
                        ColorPickRow { key: "userColor"; label: "Name" }
                        ColorPickRow { key: "layoutColor"; label: "Layout label" }
                        ColorPickRow { key: "mediaColor"; label: "Now playing / controls" }
                    }
                }

                // ---------------- GRADIENTS ----------------
                SecHeader { skey: "gradient"; label: "Gradients" }
                Column {
                    visible: !root.isCollapsed("gradient")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Clock"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "clockGradient"; label: "Clock gradient" }
                        Item { width: root.cellW(parent); height: 30 * card.u }
                        ColorPickRow { key: "gradColorA"; label: "Clock color A" }
                        ColorPickRow { key: "gradColorB"; label: "Clock color B" }
                        SliderRow { key: "gradStart"; label: "Clock start"; enabled: root.cfg.clockGradient }
                        SliderRow { key: "gradEnd"; label: "Clock end"; enabled: root.cfg.clockGradient }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Dots"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "dotGradient"; label: "Dots gradient" }
                        Item { width: root.cellW(parent); height: 30 * card.u }
                        ColorPickRow { key: "dotGradColorA"; label: "Dots color A" }
                        ColorPickRow { key: "dotGradColorB"; label: "Dots color B" }
                        SliderRow { key: "dotGradStart"; label: "Dots start"; enabled: root.cfg.dotGradient }
                        SliderRow { key: "dotGradEnd"; label: "Dots end"; enabled: root.cfg.dotGradient }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Outline"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "outlineGradient"; label: "Outline gradient" }
                        Item { width: root.cellW(parent); height: 30 * card.u }
                        ColorPickRow { key: "outlineGradColorA"; label: "Outline color A" }
                        ColorPickRow { key: "outlineGradColorB"; label: "Outline color B" }
                        SliderRow { key: "outlineGradStart"; label: "Outline start"; enabled: root.cfg.outlineGradient }
                        SliderRow { key: "outlineGradEnd"; label: "Outline end"; enabled: root.cfg.outlineGradient }
                    }
                }

                // ---------------- PASSWORD FIELD ----------------
                SecHeader { skey: "field"; label: "Password field" }
                Column {
                    visible: !root.isCollapsed("field")
                    width: parent.width
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Shape"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "fieldScale"; label: "Scale" }
                        SliderRow { key: "fieldWidth"; label: "Width" }
                        SliderRow { key: "fieldHeight"; label: "Height" }
                        SliderRow { key: "fieldRadius"; label: "Roundness" }
                        SliderRow { key: "outlineWidth"; label: "Outline" }
                        SliderRow { key: "fieldOffsetY"; label: "Vertical offset" }
                        SliderRow { key: "fieldBgOpacity"; label: "Background opacity" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Dots"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        SliderRow { key: "dotSize"; label: "Dot size" }
                        SliderRow { key: "dotSpacing"; label: "Dot spacing" }
                        ToggleRow { key: "dotAnim"; label: "Dot pop animation" }
                    }
                    Text {
                        width: parent.width
                        height: 28 * card.u
                        verticalAlignment: Text.AlignBottom
                        bottomPadding: 3 * card.u
                        text: "Options"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall * card.u
                        font.bold: true
                        color: Theme.textDim
                    }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 18 * card.u
                        ToggleRow { key: "fadeOnEmpty"; label: "Fade input when empty" }
                        ToggleRow { key: "showFailText"; label: "Fail text" }
                        ToggleRow { key: "showSwitchUser"; label: "Switch user button" }
                    }
                }
            }
        }

        // scroll indicator
        Rectangle {
            visible: flick.contentHeight > flick.height
            x: flick.x + flick.width - 14 * card.u
            y: flick.y + flick.visibleArea.yPosition * flick.height
            width: 4 * card.u
            height: Math.max(24 * card.u, flick.height * flick.visibleArea.heightRatio)
            radius: width / 2
            color: Theme.text
            opacity: flick.moving ? 0.7 : 0.3
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        // ---- footer --------------------------------------------------------
        Item {
            id: foot
            anchors.bottom: parent.bottom
            width: parent.width
            height: 50 * card.u

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.alpha(Theme.text, 0.08)
            }

            Row {
                x: 20 * card.u
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * card.u

                ActionButton {
                    label: "Reset all"
                    enabled: root.modified
                    onClicked: root.resetAll()
                }
            }

            ActionButton {
                anchors.right: parent.right
                anchors.rightMargin: 20 * card.u
                anchors.verticalCenter: parent.verticalCenter
                label: "Done"
                primary: true
                onClicked: root.closeSettings()
            }
        }

        // Shift + scroll = zoom the settings window; plain scroll falls through to the list
        MouseArea {
            anchors.fill: parent
            z: 100
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                if (wheel.modifiers & Qt.ShiftModifier) {
                    const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                    if (d !== 0) root.setSettingsZoom(root.settingsZoom + (d / 120) * root.zoomStep)
                    wheel.accepted = true
                } else {
                    wheel.accepted = false
                }
            }
        }
    }

    component LockView: Item {
        id: lv
        property string screenName: ""
        property bool preview: false

        readonly property real ui: height / 1080
        // ---- lock / unlock transition ------------------------------------
        // reveal: 0 = you see the desktop screenshot, 1 = full lock screen
        readonly property bool useWall: root.wallpaperSrc !== ""
        // wait for the wallpaper to decode so the blur never pops in late
        readonly property bool bgReady: !(root.cfg.useScreenshot && useWall)
                                        || bgImg.status !== Image.Loading
        property bool started: false          // latches, so toggling settings can't re-trigger it
        property bool firstFrame: false       // true once the surface has really been drawn
        property bool safety: false
        function tryStart() { if (firstFrame && (bgReady || safety)) started = true }
        onBgReadyChanged: tryStart()
        onFirstFrameChanged: tryStart()
        Timer { interval: 500; running: true; onTriggered: { lv.safety = true; lv.tryStart() } }   // safety net
        Connections {
            target: lv.Window.window
            enabled: !lv.firstFrame
            function onFrameSwapped() { lv.firstFrame = true }
        }

        property real reveal: (started && !root.unlocking) ? 1 : 0
        Behavior on reveal {
            NumberAnimation {
                duration: root.unlocking ? root.cfg.fadeOutMs : root.cfg.fadeMs
                easing.type: root.unlocking ? Easing.InOutCubic : Easing.OutCubic
            }
        }
        // background leads, UI follows (and leaves first on unlock)
        readonly property real bgP: reveal
        readonly property real uiFade: Math.max(0, Math.min(1, (reveal - 0.3) / 0.7))

        // reveal-on-key animation (1 = shown, 0 = hidden)
        property real uiP: root.uiShown ? 1 : 0
        Behavior on uiP { NumberAnimation { duration: root.cfg.revealMs; easing.type: Easing.Linear } }

        // centre-clock mode: 1 = clock + date in the middle, 0 = normal positions
        property real cP: (root.cfg.centerClock && !root.typing) ? 1 : 0
        Behavior on cP { NumberAnimation { duration: root.cfg.slideMs; easing.type: Easing.InOutCubic } }

        readonly property real timeYNormal: root.cfg.timeY * lv.ui
        readonly property real dateYNormal: Math.max(root.cfg.dateY * lv.ui,
            root.cfg.showTime ? timeYNormal + timeLbl.height + root.cfg.stackGap * lv.ui : 0)
        // the clock + date group, at its normal position
        readonly property real groupTop: root.cfg.showTime ? timeYNormal : dateYNormal
        readonly property real groupBottom: root.cfg.showDate
            ? dateYNormal + dateLbl.height
            : timeYNormal + timeLbl.height
        // one shared shift that puts the middle of the group on the middle of the screen
        // fraction of the screen height to sit above the true middle (0.10 = 10%)
        readonly property real centerLift: 0.10
        readonly property real centerShift:
            (lv.height - (groupBottom - groupTop)) / 2 - groupTop - lv.height * centerLift

        focus: true
        Component.onCompleted: {
            lv.forceActiveFocus()
            tryStart()
        }
        Keys.onPressed: event => root.handleKey(event, lv.preview)

        // 1) the desktop exactly as it was when you pressed the keybind.
        //    Sharp and opaque: this is frame one, so nothing jumps.
        Image {
            id: shotImg
            anchors.fill: parent
            source: root.shotTaken
                ? "file://" + root.shotPath(lv.screenName)
                : (root.wallpaperSrc !== "" ? root.fileUrl(root.wallpaperSrc) : "")
            fillMode: Image.PreserveAspectCrop
            cache: false
            asynchronous: false        // loaded before the first frame -> no black flash
        }

        // 2) blurred / dimmed background, crossfaded over the desktop
        Item {
            id: bgLayer
            anchors.fill: parent
            opacity: Math.max(lv.bgP, 0.003)   // never fully 0, so the blur shader is warmed up
            visible: true

            Rectangle {
                anchors.fill: parent
                color: Theme.bgPanel
                visible: !root.cfg.useScreenshot
            }
            Image {
                id: bgImg
                anchors.fill: parent
                source: lv.useWall ? root.fileUrl(root.wallpaperSrc) : ""
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: lv.useWall ? bgImg : shotImg
                visible: root.cfg.useScreenshot && opacity > 0
                opacity: (lv.useWall ? bgImg.status === Image.Ready
                                     : shotImg.status === Image.Ready) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                autoPaddingEnabled: false
                blurEnabled: root.cfg.blur > 0
                blurMax: 48
                blur: root.cfg.blur / 100
            }
            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: root.cfg.dim / 100
                visible: opacity > 0
            }
            // extra dim while the UI is revealed by a key press (only when "Hide until key press" is on)
            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: root.cfg.hideUntilKey ? lv.uiP * 0.25 : 0
                visible: opacity > 0
            }
        }

        // 3) all the UI (clock, field, settings...) fades + settles in slightly later
        Item {
            id: content
            anchors.fill: parent
            opacity: lv.uiFade
            scale: root.cfg.settleZoom ? 1.02 - 0.02 * lv.uiFade : 1
            transformOrigin: Item.Center

            // click handling: right-click = settings, left-click outside = close settings
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    lv.forceActiveFocus()
                    if (mouse.button === Qt.RightButton)
                        root.openSettings(lv.screenName, lv.width, lv.height)
                    else if (root.settingsOpen)
                        root.closeSettings()
                }
            }

            // ---- TIME ----------------------------------------------------
            // hour / minutes / seconds / AM-PM are separate items, placed side by side
            // (shared baseline) or stacked. Everything below reads timeLbl.y + height.
            Item {
                id: timeLbl
                visible: root.cfg.showTime
                anchors.horizontalCenter: parent.horizontalCenter
                y: lv.timeYNormal + lv.centerShift * lv.cP

                readonly property bool vert: root.cfg.clockVertical
                readonly property real vgap: root.cfg.vertSpacing * lv.ui
                readonly property real hgap: root.cfg.ampmGap * lv.ui

                readonly property real base: Math.max(
                    hourT.baselineOffset, minT.baselineOffset,
                    secT.visible ? secT.baselineOffset : 0,
                    apT.visible ? apT.baselineOffset : 0)
                readonly property real below: Math.max(
                    hourT.implicitHeight - hourT.baselineOffset,
                    minT.implicitHeight - minT.baselineOffset,
                    secT.visible ? secT.implicitHeight - secT.baselineOffset : 0,
                    apT.visible ? apT.implicitHeight - apT.baselineOffset : 0)

                width: vert
                    ? Math.max(hourT.implicitWidth, minT.implicitWidth,
                               secT.visible ? secT.implicitWidth : 0,
                               apT.visible ? apT.implicitWidth : 0)
                    : hourT.implicitWidth + colonT.implicitWidth + minT.implicitWidth
                      + (secT.visible ? secT.implicitWidth : 0)
                      + (apT.visible ? hgap + apT.implicitWidth : 0)
                height: vert
                    ? hourT.implicitHeight + vgap + minT.implicitHeight
                      + (secT.visible ? vgap + secT.implicitHeight : 0)
                      + (apT.visible ? vgap + apT.implicitHeight : 0)
                    : base + below

                readonly property real gradS: Math.min(root.cfg.gradStart, root.cfg.gradEnd) / 100
                readonly property real gradE: Math.max(root.cfg.gradStart, root.cfg.gradEnd) / 100

                // the text pieces; with the gradient on they only act as a mask
                Item {
                    id: clockSrc
                    anchors.fill: parent

                Text {
                    id: hourT
                    x: timeLbl.vert ? (timeLbl.width - width) / 2 : 0
                    y: timeLbl.vert ? 0 : timeLbl.base - baselineOffset
                    text: root.hourText(clock.date)
                    font.family: root.fontFamily
                    font.pixelSize: root.cfg.timeSize * lv.ui
                    font.bold: root.cfg.clockBold
                    font.letterSpacing: root.cfg.letterSpacing * lv.ui
                    color: root.fadeOf("timeColor", "hourOpacity")
                }
                Text {
                    id: colonT
                    visible: !timeLbl.vert
                    x: hourT.implicitWidth
                    y: timeLbl.base - baselineOffset
                    text: ":"
                    font: hourT.font
                    color: hourT.color
                }
                Text {
                    id: minT
                    x: timeLbl.vert ? (timeLbl.width - width) / 2
                                    : hourT.implicitWidth + colonT.implicitWidth
                    y: timeLbl.vert ? hourT.implicitHeight + timeLbl.vgap
                                    : timeLbl.base - baselineOffset
                    text: Qt.formatDateTime(clock.date, "mm")
                    font.family: root.fontFamily
                    font.pixelSize: root.cfg.minuteSize * lv.ui
                    font.bold: root.cfg.clockBold
                    font.letterSpacing: root.cfg.letterSpacing * lv.ui
                    color: root.fadeOf("minuteColor", "minuteOpacity")
                }
                Text {
                    id: secT
                    visible: root.cfg.clockSeconds
                    x: timeLbl.vert ? (timeLbl.width - width) / 2 : minT.x + minT.implicitWidth
                    y: timeLbl.vert ? minT.y + minT.implicitHeight + timeLbl.vgap
                                    : timeLbl.base - baselineOffset
                    text: (timeLbl.vert ? "" : ":") + Qt.formatDateTime(clock.date, "ss")
                    font.family: root.fontFamily
                    font.pixelSize: root.cfg.secondsSize * lv.ui
                    font.bold: root.cfg.clockBold
                    font.letterSpacing: root.cfg.letterSpacing * lv.ui
                    color: root.fadeOf("secondsColor", "secondsOpacity")
                }
                Text {
                    id: apT
                    visible: !root.clock24 && root.cfg.showAmPm
                    x: timeLbl.vert ? (timeLbl.width - width) / 2
                                    : (secT.visible ? secT.x + secT.implicitWidth
                                                    : minT.x + minT.implicitWidth) + timeLbl.hgap
                    y: timeLbl.vert ? (secT.visible ? secT.y + secT.implicitHeight
                                                    : minT.y + minT.implicitHeight) + timeLbl.vgap
                                    : timeLbl.base - baselineOffset
                    text: root.ampmText(clock.date)
                    font.family: root.fontFamily
                    font.pixelSize: root.cfg.secondsSize * lv.ui
                    font.bold: root.cfg.clockBold
                    font.letterSpacing: root.cfg.letterSpacing * lv.ui
                    color: root.fadeOf("secondsColor", "secondsOpacity")
                }
                }   // end of clockSrc

                // gradient fill, drawn through the text shapes
                Rectangle {
                    id: clockFill
                    anchors.fill: parent
                    visible: root.cfg.clockGradient      // hidden again when the gradient is off
                    gradient: Gradient {
                        GradientStop { position: 0.0;           color: root.colorOf("gradColorA") }
                        GradientStop { position: timeLbl.gradS; color: root.colorOf("gradColorA") }
                        GradientStop { position: timeLbl.gradE; color: root.colorOf("gradColorB") }
                        GradientStop { position: 1.0;           color: root.colorOf("gradColorB") }
                    }
                }

                // 2x textures so the text edges stay sharp
                ShaderEffectSource {
                    id: clockMaskTex
                    anchors.fill: parent
                    sourceItem: root.cfg.clockGradient ? clockSrc : null
                    hideSource: root.cfg.clockGradient
                    textureSize: Qt.size(Math.max(1, Math.ceil(width * 2)), Math.max(1, Math.ceil(height * 2)))
                    smooth: true
                    live: true
                    visible: false
                }
                ShaderEffectSource {
                    id: clockFillTex
                    anchors.fill: parent
                    sourceItem: root.cfg.clockGradient ? clockFill : null
                    hideSource: root.cfg.clockGradient
                    textureSize: Qt.size(Math.max(1, Math.ceil(width * 2)), Math.max(1, Math.ceil(height * 2)))
                    smooth: true
                    live: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    visible: root.cfg.clockGradient
                    source: clockFillTex
                    maskEnabled: true
                    maskSource: clockMaskTex
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                    autoPaddingEnabled: false
                }
            }
            // ---- DATE ----------------------------------------------------
            Text {
                id: dateLbl
                visible: root.cfg.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                // the Y slider is the minimum: the date moves down when the clock grows (vertical layout)
                y: lv.dateYNormal + lv.centerShift * lv.cP
                text: Qt.formatDateTime(clock.date, root.dateFmt())
                font.family: root.fontFamily
                font.pixelSize: root.cfg.dateSize * lv.ui
                color: root.fadeOf("dateColor", "dateOpacity")
            }

            // ---- PROFILE PICTURE + NAME ----------------------------------
            // sits under the date (or the clock if the date is hidden)
            Column {
                id: userCol
                visible: root.cfg.showPfp || (root.cfg.showUser && root.userDisplay !== "")
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property real above: root.cfg.showDate ? lv.dateYNormal + dateLbl.height
                                            : root.cfg.showTime ? lv.timeYNormal + timeLbl.height : 0
                y: Math.max(root.cfg.pfpY * lv.ui, above + root.cfg.stackGap * lv.ui)
                spacing: root.cfg.userGap * lv.ui
                opacity: lv.uiP * (1 - lv.cP)

                Item {
                    id: pfpBox
                    visible: root.cfg.showPfp
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.cfg.pfpSize * lv.ui
                    height: width

                    AnimatedImage {
                        id: pfpImg
                        anchors.fill: parent
                        property bool useDefault: false
                        source: root.ownUser
                                ? "file://" + (useDefault ? root.pfpDefault : root.pfpCustom)
                                : ""
                        sourceSize: Qt.size(512, 512)
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        cache: false
                        playing: true
                        visible: false          // drawn through the circular mask below
                        // no custom picture (or unreadable) -> default one
                        onStatusChanged: if (status === Image.Error) useDefault = true
                    }
                    Item {
                        id: pfpMask
                        anchors.fill: pfpImg
                        layer.enabled: true
                        visible: false
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                        }
                    }
                    MultiEffect {
                        anchors.fill: pfpImg
                        source: pfpImg
                        maskEnabled: true
                        maskSource: pfpMask
                        visible: root.ownUser
                        opacity: root.cfg.pfpOpacity / 100
                    }

                    // placeholder for users without a picture: circle outline
                    Rectangle {
                        anchors.fill: parent
                        visible: !root.ownUser
                        radius: width / 2
                        color: "transparent"
                        border.width: Math.max(2, Math.round(3 * lv.ui))
                        border.color: root.colorOf("userColor")
                        opacity: root.cfg.pfpOpacity / 100
                    }
                }

                Text {
                    visible: root.cfg.showUser && root.userDisplay !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.userDisplay
                    font.family: root.fontFamily
                    font.pixelSize: root.cfg.userSize * lv.ui
                    color: root.colorOf("userColor")
                }
            }

            // ---- INPUT FIELD --------------------------------------------
            Rectangle {
                id: field
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 + root.cfg.fieldOffsetY * lv.ui - height / 2
                width: parent.width * root.cfg.fieldWidth / 100
                height: parent.height * root.cfg.fieldHeight / 100
                radius: root.cfg.fieldRadius * lv.ui
                color: Qt.rgba(0, 0, 0, root.cfg.fieldBgOpacity / 100)
                scale: root.cfg.fieldScale / 100
                transformOrigin: Item.Center
                border.width: Math.round(root.cfg.outlineWidth * lv.ui)
                // gradient ring replaces the solid border, except while checking / failed
                readonly property bool outlineGradOn: root.cfg.outlineGradient && !root.checking && !root.failed
                border.color: outlineGradOn ? "transparent"
                            : root.checking ? root.colorOf("checkColor")
                            : root.failed   ? root.colorOf("failColor")
                            :                 root.colorOf("outlineColor")
                Behavior on border.color { ColorAnimation { duration: 120 } }

                // "fade when empty" animates on its own; the reveal fade multiplies with it
                property real emptyFade: (root.cfg.fadeOnEmpty && root.buffer === "" && !root.failed && !root.checking) ? 0 : 1
                Behavior on emptyFade { NumberAnimation { duration: 150 } }
                opacity: emptyFade * lv.uiP * (1 - lv.cP)

                readonly property real dotPx: height * root.cfg.dotSize / 100
                readonly property real dotGap: dotPx * root.cfg.dotSpacing / 100
                readonly property int maxDots: Math.max(1, Math.floor(
                    (width - 2 * radius) / Math.max(1, dotPx + dotGap)))
                readonly property int dotCount: Math.min(root.buffer.length, maxDots)
                readonly property real dgS: Math.min(root.cfg.dotGradStart, root.cfg.dotGradEnd) / 100
                readonly property real dgE: Math.max(root.cfg.dotGradStart, root.cfg.dotGradEnd) / 100
                readonly property real ogS: Math.min(root.cfg.outlineGradStart, root.cfg.outlineGradEnd) / 100
                readonly property real ogE: Math.max(root.cfg.outlineGradStart, root.cfg.outlineGradEnd) / 100

                // outline gradient: gradient fill, masked by a ring the width of the border
                Item {
                    id: ringMask
                    anchors.fill: parent
                    layer.enabled: true
                    visible: false
                    Rectangle {
                        anchors.fill: parent
                        radius: field.radius
                        color: "transparent"
                        border.width: field.border.width
                        border.color: "white"
                    }
                }
                Rectangle {
                    id: ringFill
                    anchors.fill: parent
                    radius: field.radius
                    layer.enabled: true
                    visible: false
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0;      color: root.colorOf("outlineGradColorA") }
                        GradientStop { position: field.ogS; color: root.colorOf("outlineGradColorA") }
                        GradientStop { position: field.ogE; color: root.colorOf("outlineGradColorB") }
                        GradientStop { position: 1.0;      color: root.colorOf("outlineGradColorB") }
                    }
                }
                MultiEffect {
                    anchors.fill: parent
                    visible: field.outlineGradOn
                    source: ringFill
                    maskEnabled: true
                    maskSource: ringMask
                    autoPaddingEnabled: false
                }

                Row {
                    anchors.centerIn: parent
                    spacing: field.dotGap
                    visible: !root.failed || !root.cfg.showFailText

                    Repeater {
                        model: field.dotCount
                        delegate: Rectangle {
                            required property int index
                            width: field.dotPx
                            height: field.dotPx
                            radius: width / 2
                            // always a gradient: with the toggle off, all stops are the plain dot colour
                            gradient: Gradient {
                                GradientStop { position: 0.0
                                    color: root.cfg.dotGradient ? root.colorOf("dotGradColorA") : root.colorOf("dotColor") }
                                GradientStop { position: field.dgS
                                    color: root.cfg.dotGradient ? root.colorOf("dotGradColorA") : root.colorOf("dotColor") }
                                GradientStop { position: field.dgE
                                    color: root.cfg.dotGradient ? root.colorOf("dotGradColorB") : root.colorOf("dotColor") }
                                GradientStop { position: 1.0
                                    color: root.cfg.dotGradient ? root.colorOf("dotGradColorB") : root.colorOf("dotColor") }
                            }
                            scale: root.cfg.dotAnim ? 0.4 : 1
                            opacity: root.cfg.dotAnim ? 0 : 1
                            Component.onCompleted: { scale = 1; opacity = 1 }
                            Behavior on scale {
                                enabled: root.cfg.dotAnim
                                NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                            }
                            Behavior on opacity {
                                enabled: root.cfg.dotAnim
                                NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                            }
                        }
                    }
                }

                // fail text replaces the dots, like $PAMFAIL in hyprlock
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 2 * parent.radius
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: root.failed && root.cfg.showFailText
                    text: root.failText
                    font.family: root.fontFamily
                    font.pixelSize: 14 * lv.ui
                    color: root.colorOf("failColor")
                }

                // switch user: minimal arrow, right-aligned, no background
                Item {
                    id: switchBtn
                    visible: root.cfg.showSwitchUser && !root.unlocking
                    anchors.right: parent.right
                    anchors.rightMargin: Math.max(8 * lv.ui, field.radius * 0.6)
                    anchors.verticalCenter: parent.verticalCenter
                    width: field.height * 0.6
                    height: width

                    Text {
                        anchors.centerIn: parent
                        text: "\uedca"
                        font.family: root.iconFont
                        font.pixelSize: switchBtn.height * 0.4
                        color: root.colorOf("dotColor")
                        opacity: switchArea.containsMouse ? 1.0 : 0.5
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                    MouseArea {
                        id: switchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: field.opacity > 0.5      // not clickable while faded out
                        onClicked: root.cycleUser()
                    }
                }
            }

            // ---- KEYBOARD LAYOUT (click = next layout) -------------------
            Text {
                visible: root.cfg.showLayout
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 + root.cfg.layoutY * lv.ui - height / 2
                readonly property string raw: root.layoutName
                text: root.layoutShort[raw] ?? (raw !== "" ? raw.slice(0, 2).toLowerCase() : "")
                font.family: root.fontFamily
                font.pixelSize: root.cfg.layoutSize * lv.ui
                color: root.colorOf("layoutColor")
                opacity: (layoutArea.containsMouse ? 1.0 : 0.8) * lv.uiP * (1 - lv.cP)

                MouseArea {
                    id: layoutArea
                    anchors.fill: parent
                    anchors.margins: -8 * lv.ui
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: lv.uiP > 0.5 && lv.cP < 0.5
                    onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 + (root.cfg.fieldOffsetY + 100) * lv.ui
                visible: root.cfg.showCaps && root.capsLock
                text: "Caps Lock"
                font.family: root.fontFamily
                font.pixelSize: 12 * lv.ui
                color: root.colorOf("failColor")
            }

            // ---- NOW PLAYING (the bar's marquee) -------------------------
            LockMarquee {
                visible: root.cfg.showMedia && root.player !== null && root.nowPlaying !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 + root.cfg.mediaY * lv.ui - height / 2
                text: root.nowPlaying
                playing: root.playing
                maxW: lv.width * root.cfg.mediaWidth / 100
                color: root.colorOf("mediaColor")
                pixelSize: root.cfg.mediaSize * lv.ui
                stepPx: Math.max(1, Math.round(lv.ui))
            }

            // ---- MEDIA CONTROLS ------------------------------------------
            Row {
                visible: root.cfg.showControls && root.player !== null
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height / 2 + root.cfg.controlsY * lv.ui - height / 2
                spacing: Math.max(0, root.cfg.controlSpacing - 28) * lv.ui

                Repeater {
                    model: ["previous", "toggle", "next"]
                    delegate: Item {
                        id: btn
                        required property string modelData
                        width: 28 * lv.ui
                        height: 28 * lv.ui

                        Text {
                            anchors.centerIn: parent
                            font.family: root.iconFont
                            font.pixelSize: root.cfg.controlSize * lv.ui
                            color: root.colorOf("mediaColor")
                            opacity: btnArea.containsMouse ? 1.0 : 0.8
                            // nf-md: skip_previous / pause / play / skip_next
                            text: btn.modelData === "previous" ? "\udb81\udcae"
                                : btn.modelData === "next"     ? "\udb81\udcad"
                                : (root.playing ? "\udb80\udfe4" : "\udb81\udc0a")
                        }
                        MouseArea {
                            id: btnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.mediaAct(btn.modelData)
                        }
                    }
                }
            }

            // preview-only hint
            Text {
                visible: lv.preview && !root.settingsOpen
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24 * lv.ui
                text: "Preview · right-click: settings · Enter: fake attempt · Esc: close"
                font.family: Theme.fontFamily
                font.pixelSize: 12 * lv.ui
                color: Theme.textDim
            }

            // ---- settings window (only on the screen it was opened on) ---
            // no anchors.fill: a sized Loader would resize the card to the full screen
            Loader {
                id: cardLoader
                active: root.settingsOpen && root.settingsScreenName === lv.screenName
                sourceComponent: SettingsCard {}
                onLoaded: item.view = lv
            }
        }
    }

    // ======================================================================
    // windows
    // ======================================================================
    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            id: surf
            color: "black"

            LockView {
                anchors.fill: parent
                screenName: surf.screen ? surf.screen.name : ""
                preview: false
            }
        }
    }

    // non-locking preview, so the look can be tweaked without locking the session
    LazyLoader {
        active: root.previewing

        PanelWindow {
            id: pw
            screen: root.previewScreen
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            LockView {
                anchors.fill: parent
                screenName: pw.screen ? pw.screen.name : ""
                preview: true
            }
        }
    }
}