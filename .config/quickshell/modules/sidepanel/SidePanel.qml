pragma ComponentBehavior: Bound
import qs.modules.osd
import qs.components
import qs.services
import QtQuick
import Qt5Compat.GraphicalEffects
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import qs.modules.bar

Scope {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // ───────────────────────── Settings (the important ones) ─────────────────────────
    readonly property var numSpec: ({
        uiScale:        { min: 70,   max: 160,  def: 90,   step: 5,   unit: "%" },
        textSize:       { min: 70,   max: 160,  def: 80,   step: 5,   unit: "%" },
        panelWidth:     { min: 280,  max: 520,  def: 340,  step: 5,   unit: "px" },
        panelHeight:    { min: 30,   max: 100,  def: 100,  step: 1,   unit: "%" },
        notifsHeight:   { min: 0,    max: 800,  def: 775,  step: 1,   unit: "px" },
        cornerRadius:   { min: 0,    max: 40,   def: 16,   step: 2,   unit: "px" },
        bgOpacity:      { min: 0,    max: 100,  def: 70,   step: 5,   unit: "%" },
        borderOpacity:  { min: 0,    max: 100,  def: 5,    step: 5,   unit: "%" },
        animMs:         { min: 0,    max: 500,  def: 200,  step: 20,  unit: " ms" },
        groupLimit:     { min: 2,    max: 8,    def: 3,    step: 1,   unit: "" },
        notifBgOpacity: { min: 0,    max: 100,  def: 30,   step: 5,   unit: "%" },
        notifBgFadeTop:    { min: 0, max: 100,  def: 100,  step: 5,   unit: "%" },
        notifBgFadeBottom: { min: 0, max: 100,  def: 100,  step: 5,   unit: "%" },
        notifBgZoom:       { min: 30, max: 300, def: 100,  step: 2,   unit: "%" },
        notifBgPosX:       { min: -100, max: 100, def: 0,  step: 1,   unit: "%" },
        notifBgPosY:       { min: -100, max: 100, def: 0,  step: 1,   unit: "%" },
        brightnessStep: { min: 1,    max: 20,   def: 5,    step: 1,   unit: "%" },
        nightTemp:      { min: 2500, max: 6500, def: 4800, step: 100, unit: " K" },
        nightStep:      { min: 50,   max: 500,  def: 100,  step: 50,  unit: " K" },
        tiltStrength:   { min: 0,    max: 15,   def: 0,    step: 1,   unit: "" },
        notifTextSize:  { min: 70,   max: 200,  def: 130,  step: 5,   unit: "%" },
        quickColumns:   { min: 2,    max: 8,    def: 6,    step: 1,   unit: "" },
        quickTileOpacity: { min: 0,  max: 60,   def: 5,    step: 1,   unit: "%" },
        edgeMargin:     { min: 0,    max: 60,   def: 8,    step: 1,   unit: "px" },
        borderWidth:    { min: 0,    max: 4,    def: 1,    step: 1,   unit: "px" },
        notifCardOpacity: { min: 0,  max: 20,   def: 2,    step: 1,   unit: "%" }
    })
    readonly property var numKeys: Object.keys(numSpec)
    readonly property var boolDefaults: ({
        showCalendar: true,
        showQuick: true,
        showNotifs: true,
        showTileLabels: false,
        weekMonday: true,
        clock24: true,
        clockSeconds: false,
        toasts: true,
        soundEnabled: true,
        notifBgEnabled: false,
        syncOpacity: true,
        scrollSwitch: true,
        showCity: true,
        notifTitleUpper: true,
        quickAutoFit: true,
        calUpper: true,
        showDate: false,
        showTooltips: false
    })
    readonly property var boolKeys: Object.keys(boolDefaults)

    property int uiScale: numSpec.uiScale.def
    property int textSize: numSpec.textSize.def
    property int panelWidth: numSpec.panelWidth.def
    property int panelHeight: numSpec.panelHeight.def
    property int notifsHeight: numSpec.notifsHeight.def
    property int cornerRadius: numSpec.cornerRadius.def
    property int bgOpacity: numSpec.bgOpacity.def
    property int borderOpacity: numSpec.borderOpacity.def
    property int animMs: numSpec.animMs.def
    property int groupLimit: numSpec.groupLimit.def
    property int notifBgOpacity: numSpec.notifBgOpacity.def
    property int notifBgFadeTop: numSpec.notifBgFadeTop.def
    property int notifBgFadeBottom: numSpec.notifBgFadeBottom.def
    property int notifBgZoom: numSpec.notifBgZoom.def
    property int notifBgPosX: numSpec.notifBgPosX.def
    property int notifBgPosY: numSpec.notifBgPosY.def
    property int brightnessStep: numSpec.brightnessStep.def
    property int nightTemp: numSpec.nightTemp.def
    property int nightStep: numSpec.nightStep.def
    property int tiltStrength: numSpec.tiltStrength.def
    property int notifTextSize: numSpec.notifTextSize.def
    property int quickColumns: numSpec.quickColumns.def
    property int quickTileOpacity: numSpec.quickTileOpacity.def
    property int edgeMargin: numSpec.edgeMargin.def
    property int borderWidth: numSpec.borderWidth.def
    property int notifCardOpacity: numSpec.notifCardOpacity.def
    property bool showCalendar: boolDefaults.showCalendar
    property bool showQuick: boolDefaults.showQuick
    property bool showNotifs: boolDefaults.showNotifs
    property bool showTileLabels: boolDefaults.showTileLabels
    property bool weekMonday: boolDefaults.weekMonday
    property bool clock24: boolDefaults.clock24
    property bool clockSeconds: boolDefaults.clockSeconds
    property bool toasts: boolDefaults.toasts
    property bool soundEnabled: boolDefaults.soundEnabled
    property bool notifBgEnabled: boolDefaults.notifBgEnabled
    property bool syncOpacity: boolDefaults.syncOpacity
    property bool scrollSwitch: boolDefaults.scrollSwitch
    property bool showCity: boolDefaults.showCity
    property bool notifTitleUpper: boolDefaults.notifTitleUpper
    property bool quickAutoFit: boolDefaults.quickAutoFit
    property bool calUpper: boolDefaults.calUpper
    property bool showDate: boolDefaults.showDate
    property bool showTooltips: boolDefaults.showTooltips
    // columns actually used by the tile grid
    readonly property int effectiveColumns: quickAutoFit
                                            ? Math.max(1, visibleTiles.length)
                                            : quickColumns
    // background picture shown centered behind the notification list
    readonly property string defaultNotifBg: ""
    property string notifBgPath: defaultNotifBg
    property bool toastSet: false
    property real toastFx: 0.5
    property real toastY: 0
    // highlight colour: accent | accent2 | text
    property string accentSource: "accent"
    property string notifIconColor: "accent"   // normal | accent
    property string panelSide: "auto"
    property string defaultView: "last"       // last | calendar | weather
    readonly property var accentChoices: [
        { id: "accent",  label: "Accent" },
        { id: "accent2", label: "Accent 2" },
        { id: "text",    label: "Text" }
    ]
    function accentColorOf(id) {
        switch (id) {
        case "accent2": return Theme.accent2 !== undefined ? Theme.accent2 : Theme.accent
        case "text":    return Theme.text
        }
        return Theme.accent
    }
    readonly property color cAccent: accentColorOf(accentSource)
    readonly property color cText: Theme.text
    readonly property color cDim: Theme.textDim
    readonly property real bgFrac: (syncOpacity && Theme.bgAlpha !== undefined)
                                   ? Theme.bgAlpha : bgOpacity / 100

    // quick actions that can be shown / hidden
    readonly property var allActions: [
        { name: "wifi",   label: "Wi-Fi",          short: "Wi-Fi" },
        { name: "bt",     label: "Bluetooth",      short: "Bluetooth" },
        { name: "dnd",    label: "Do not disturb", short: "DND" },
        { name: "game",   label: "Game mode",      short: "Game" },
        { name: "night",  label: "Night light",    short: "Night" },
        { name: "bright", label: "Brightness",     short: "Brightness" }
    ]
    property var hiddenNames: ["bright"]
    readonly property var visibleTiles: allActions.filter(a => hiddenNames.indexOf(a.name) < 0)
    readonly property bool brightVisible: hiddenNames.indexOf("bright") < 0
    readonly property bool nightVisible: hiddenNames.indexOf("night") < 0
    // order of the three body sections
    readonly property var sectionIds: ["calendar", "quick", "notifs"]
    readonly property var defaultSectionOrder: ["notifs", "quick", "calendar"]
    property var sectionOrder: defaultSectionOrder.slice()

    readonly property bool modified:
        numKeys.some(k => root[k] !== numSpec[k].def)
        || boolKeys.some(k => root[k] !== boolDefaults[k])
        || accentSource !== "accent"
        || notifIconColor !== "accent"
        || defaultView !== "last"
        || panelSide !== "auto"
        || notifBgPath !== defaultNotifBg
        || toastSet
        || hiddenNames.join(",") !== "bright"
        || sectionOrder.join(",") !== defaultSectionOrder.join(",")
    // ───────────────────────── Scale helpers ─────────────────────────
    readonly property real ui: uiScale / 100
    readonly property real tx: textSize / 100
    readonly property real ntx: notifTextSize / 100
    function px(n) { return Math.round(n * ui); }              // layout sizes
    function fs(n) { return Math.round(n * ui * tx); }         // font sizes
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, Math.round(v))); }
    function fmtValue(key, v) { return v + numSpec[key].unit; }
    // ───────────────────────── Bar geometry (fallback anchor) ─────────────────────────
    property string barPos: "left"
    property string barStyle: "joined"
    property int barThickness: 20
    property int barMargin: 4
    property real barScale: 0.9
    property bool barAutoFit: true
    property int barFrameMargin: 0
    property bool barStripFrame: true
    property string barStripDivide: "sections"
    property real barBorderW: 1
    property string barLayoutRaw: ""
    property string barHiddenStr: ""

    FileView {
        path: root.home + "/.config/quickshell/state/bar-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const b = JSON.parse(text())
                if (typeof b.position === "string") root.barPos = b.position
                if (typeof b.style === "string") root.barStyle = b.style
                if (typeof b.thickness === "number") root.barThickness = b.thickness
                if (typeof b.margin === "number") root.barMargin = b.margin
                if (typeof b.barScale === "number") root.barScale = b.barScale
                if (typeof b.autoFit === "boolean") root.barAutoFit = b.autoFit
                if (typeof b.frameMargin === "number") root.barFrameMargin = b.frameMargin
                if (typeof b.stripFrame === "boolean") root.barStripFrame = b.stripFrame
                if (typeof b.stripDivide === "string") root.barStripDivide = b.stripDivide
                if (typeof b.borderWidth === "number") root.barBorderW = b.borderWidth
                root.barLayoutRaw = typeof b.layout === "string" ? b.layout : ""
                root.barHiddenStr = typeof b.hidden === "string" ? b.hidden : ""
            } catch (e) {}
        }
    }
    // ───────────────────────── Reminders (shared with the todo panel) ─────────────────────────
    FileView {
        path: root.home + "/.config/quickshell/state/todo-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text())
                const arr = Array.isArray(d) ? d : (d.items || [])
                root.reminders = arr
                    .filter(e => typeof e.remindAt === "number" && e.remindAt > 0 && e.done !== true)
                    .map(e => ({ ts: e.remindAt, text: String(e.heading || e.title || ""), notified: e.notified === true }))
            } catch (err) { root.reminders = [] }
        }
    }
    function remindersOnDay(dayTs) {
        const s = new Date(dayTs)
        const e = new Date(s.getFullYear(), s.getMonth(), s.getDate() + 1).getTime()
        return reminders.filter(r => r.ts >= dayTs && r.ts < e).sort((a, b) => a.ts - b.ts)
    }
    // "14:30" "9" "2pm" "2:30 pm" -> { h, m } or null
    function parseClock(s) {
        const m = s.trim().toLowerCase().match(/^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$/)
        if (!m) return null
        let h = parseInt(m[1])
        const mi = m[2] !== undefined ? parseInt(m[2]) : 0
        if (mi > 59) return null
        if (m[3]) {
            if (h < 1 || h > 12) return null
            h = (h % 12) + (m[3] === "pm" ? 12 : 0)
        } else if (h > 23) return null
        return { h: h, m: mi }
    }
    // returns false when the time is invalid or already in the past
    function addReminder(dayTs, clockStr, text) {
        const c = parseClock(clockStr)
        if (!c) return false
        const d = new Date(dayTs)
        d.setHours(c.h, c.m, 0, 0)
        if (d.getTime() <= Date.now()) return false
        Quickshell.execDetached(["qs", "ipc", "call", "todo", "remind", text, String(d.getTime())])
        return true
    }

    // bar thickness + outer margin = distance from the screen edge to the bar's inner edge
    readonly property int barEdge: {
        const v = barPos === "left" || barPos === "right"
        const thick = Math.round((v ? barThickness + 12 : barThickness) * barScale)
        return thick + (barStyle === "strip" ? stripExtra(thick) : Math.round(barMargin * barScale))
    }

    // ───── screen frame awareness: how far in the frame reaches on each side ─────
    readonly property bool frameMode: barStyle === "strip" && barStripFrame
                                      && (barStripDivide === "sections" || barStripDivide === "wings")
    readonly property int frameGap: 4        // breathing room between frame and panel
    function stripExtra(b) { return (barAutoFit ? Math.round(b * 0.4) : 0) + (frameMode ? barFrameMargin : 0) }
    function edgeHasMods(e) {
        if (barLayoutRaw === "") return e === barPos          // old layout: everything on the home edge
        try {
            const l = JSON.parse(barLayoutRaw)[e]
            if (!l) return false
            const hid = barHiddenStr.split(",")
            for (const k in l) {
                const ids = String(l[k] || "").split(",")
                for (let i = 0; i < ids.length; i++)
                    if (ids[i] !== "" && hid.indexOf(ids[i]) < 0) return true
            }
        } catch (err) {}
        return false
    }
    function frameBand(e) {
        if (!frameMode) return 0
        let d = Math.round(barBorderW) / 2 + 1 + barFrameMargin      // bare frame line
        if (edgeHasMods(e)) {                                         // edge with strip tabs
            const b = Math.round(((e === "left" || e === "right") ? barThickness + 12 : barThickness) * barScale)
            d = b + stripExtra(b)
        }
        return d + frameGap
    }
    readonly property real bandL: frameBand("left")
    readonly property real bandR: frameBand("right")
    readonly property real bandT: frameBand("top")
    readonly property real bandB: frameBand("bottom")
    // same gap the side uses: frame line + (edge margin - 2)
    readonly property real frameBare: frameMode ? Math.round(barBorderW) / 2 + 1 + barFrameMargin + Math.max(0, edgeMargin - 2) : 0

    property bool anchorSet: false
    property string anchorPosition: ""
    property real anchorAlong: -1
    property int anchorEdge: -1
    readonly property string sidePos: anchorSet && anchorPosition !== "" ? anchorPosition : barPos
    readonly property bool vert: sidePos === "left" || sidePos === "right"
    readonly property int edgePx: anchorSet && anchorEdge >= 0 ? anchorEdge : barEdge

    property var targetScreen: Quickshell.screens[0]

    function pickScreen() {
        const mon = Hyprland.focusedMonitor
        if (!mon) return
        const scr = Quickshell.screens.find(s => s.name === mon.name)
        if (scr) targetScreen = scr
    }
    function setAnchor(screenName, pos, along, edge) {
        const scr = Quickshell.screens.find(s => s.name === screenName)
        if (scr) targetScreen = scr
        else pickScreen()
        anchorPosition = pos
        anchorAlong = along
        anchorEdge = edge
        anchorSet = true
    }
    function clearAnchor() {
        anchorSet = false
        anchorAlong = -1
        anchorEdge = -1
        anchorPosition = ""
        pickScreen()
    }
    // ───────────────────────── Lifecycle ─────────────────────────
    property bool panelOpen: false
    property int calMonthOffset: 0
    property string calMode: "calendar"   // "calendar" | "weather"
    property bool viewPinned: false       // set when the bar asks for a specific view
    property real selTs: -1          // local-midnight epoch ms of the selected day, -1 = none
    property var reminders: []       // pending reminders read from the todo state file

    // window is needed while the panel is open or toasts are showing
    readonly property bool wanted: panelOpen || (toasts && server.trackedNotifications.values.length > 0)

    // mount / keep-alive / "ready to animate" logic lives in PopupLifecycle.qml
    PopupLifecycle {
        id: life
        showing: root.wanted
        keepAliveMs: 20000
    }
    readonly property bool mounted: life.mounted

    function openPanel() {
        if (!anchorSet) pickScreen()
        calMonthOffset = 0
        selTs = -1
        if (!viewPinned && defaultView !== "last") calMode = defaultView
        viewPinned = false
        refreshStates()
        panelOpen = true
    }
    function closePanel() { panelOpen = false }
    function togglePanel() { panelOpen ? closePanel() : openPanel() }
    // Settings live on the SidePanel page of the settings app.
    function openSettings() { Quickshell.execDetached(["qs", "ipc", "call", "settings", "sidepanel"]) }

    // ───────────────────────── Clock / calendar ─────────────────────────
    SystemClock {
        id: clk
        enabled: root.mounted
        precision: root.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    function pad2(n) { return String(n).padStart(2, "0"); }
    function clockText(d) {
        const h = clock24 ? d.getHours() : (d.getHours() % 12 || 12)
        let t = pad2(h) + ":" + pad2(d.getMinutes())
        if (clockSeconds) t += ":" + pad2(d.getSeconds())
        return clock24 ? t : t + " " + (d.getHours() >= 12 ? "pm" : "am")
    }
    // ───────────────────────── Keyboard-focus helpers ─────────────────────────
    function focusStep(item, forward) {
        const n = item.nextItemInFocusChain(forward)
        if (n && n.activeFocusOnTab)
            n.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }
    // scrolls the enclosing Flickable (if any) so `item` is fully visible
    function ensureVisible(item, margin) {
        let f = item.parent
        while (f && !(f.contentY !== undefined && f.contentHeight !== undefined))
            f = f.parent
        if (!f) return
        const p = item.mapToItem(f.contentItem, 0, 0)
        const top = p.y - margin
        const bottom = p.y + item.height + margin / 2
        const maxY = Math.max(0, f.contentHeight - f.height)
        if (top < f.contentY) f.contentY = Math.max(0, top)
        else if (bottom > f.contentY + f.height) f.contentY = Math.min(maxY, bottom - f.height)
    }
    // ───────────────────────── Persisted state ─────────────────────────
    property bool stateReady: false
    property bool dirsReady: false

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.home + "/.config/quickshell/state", root.home + "/.cache/43pr"]
        running: true
        onExited: root.dirsReady = true
    }

    function saveState() { stateTimer.restart() }
    Timer {
        id: stateTimer
        interval: 200
        onTriggered: {
            if (!root.stateReady || !root.dirsReady) { stateTimer.restart(); return }
            const s = {
                hidden: root.hiddenNames,
                dnd: root.dnd,
                night: root.nightOn,
                accentSource: root.accentSource,
                notifIconColor: root.notifIconColor,
                panelSide: root.panelSide,
                defaultView: root.defaultView,
                notifBgPath: root.notifBgPath,
                sectionOrder: root.sectionOrder,
                toastSet: root.toastSet,
                toastFx: root.toastFx,
                toastY: root.toastY
            }
            root.numKeys.forEach(k => s[k] = root[k])
            root.boolKeys.forEach(k => s[k] = root[k])
            const coll = []
            for (const k in root.collapsedApps) if (root.collapsedApps[k]) coll.push(k)
            s.collapsed = coll
            stateFile.setText(JSON.stringify(s))
        }
    }

    FileView {
        id: stateFile
        path: root.home + "/.config/quickshell/state/sidepanel-state.json"
        printErrors: false
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        onSaveFailed: error => console.warn("sidepanel: could not save state: " + error)
        onLoaded: {
            try {
                const s = JSON.parse(stateFile.text())
                const valid = root.allActions.map(a => a.name)
                if (Array.isArray(s.hidden))
                    root.hiddenNames = s.hidden.filter(n => valid.indexOf(n) >= 0)
                root.numKeys.forEach(k => {
                    if (typeof s[k] === "number") root[k] = root.clamp(s[k], root.numSpec[k].min, root.numSpec[k].max)
                })
                root.boolKeys.forEach(k => { if (typeof s[k] === "boolean") root[k] = s[k] })
                if (typeof s.borderWidth !== "number" && s.border === true) root.borderWidth = 1
                if (typeof s.accentSource === "string" && root.accentChoices.some(c => c.id === s.accentSource))
                    root.accentSource = s.accentSource
                if (s.notifIconColor === "normal" || s.notifIconColor === "accent")
                    root.notifIconColor = s.notifIconColor
                if (s.panelSide === "auto" || s.panelSide === "left" || s.panelSide === "right")
                    root.panelSide = s.panelSide
                if (s.defaultView === "last" || s.defaultView === "calendar" || s.defaultView === "weather")
                    root.defaultView = s.defaultView
                if (typeof s.notifBgPath === "string") root.notifBgPath = s.notifBgPath
                if (typeof s.toastSet === "boolean") root.toastSet = s.toastSet
                if (typeof s.toastFx === "number") root.toastFx = Math.max(0, Math.min(1, s.toastFx))
                if (typeof s.toastY === "number") root.toastY = s.toastY
                // section order from the settings page (validated, missing ids appended)
                {
                    const next = []
                    if (Array.isArray(s.sectionOrder))
                        for (let i = 0; i < s.sectionOrder.length; i++) {
                            const id = s.sectionOrder[i]
                            if (root.sectionIds.indexOf(id) >= 0 && next.indexOf(id) < 0) next.push(id)
                        }
                    for (let i = 0; i < root.defaultSectionOrder.length; i++)
                        if (next.indexOf(root.defaultSectionOrder[i]) < 0) next.push(root.defaultSectionOrder[i])
                    if (next.join(",") !== root.sectionOrder.join(",")) root.sectionOrder = next
                }
                if (typeof s.dnd === "boolean") root.dnd = s.dnd
                if (Array.isArray(s.collapsed)) {
                    const c = {}
                    for (let i = 0; i < s.collapsed.length; i++) c[String(s.collapsed[i])] = true
                    root.collapsedApps = c
                    root.scheduleRebuild()
                }
                // restore night light after reboot / logout / shell restart (first load only)
                if (typeof s.night === "boolean") {
                    root.nightOn = s.night
                    if (!root.stateReady) {
                        root.nightWasOn = false
                        root.nightRetries = 0
                        sessionProbe.running = true
                    }
                }
            } catch (e) { console.warn("sidepanel: could not read saved state:", e) }
            root.stateReady = true
        }
        onLoadFailed: root.stateReady = true
    }

    function setNumber(key, v) {
        const s = numSpec[key]
        root[key] = clamp(v, s.min, s.max)
        if (key === "nightTemp") nightApplyTimer.restart()
        else saveState()
    }
    function toggleSetting(key) { root[key] = !root[key]; saveState() }
    function toggleAction(name) {
        const h = hiddenNames.slice()
        const i = h.indexOf(name)
        if (i >= 0) h.splice(i, 1)
        else h.push(name)
        hiddenNames = h
        saveState()
    }
    function cycleAccent(dir) {
        const n = accentChoices.length
        let i = accentChoices.findIndex(c => c.id === accentSource)
        if (i < 0) i = 0
        accentSource = accentChoices[((i + dir) % n + n) % n].id
        saveState()
    }
    function resetAll() {
        numKeys.forEach(k => root[k] = numSpec[k].def)
        boolKeys.forEach(k => root[k] = boolDefaults[k])
        accentSource = "accent"
        notifIconColor = "accent"
        panelSide = "auto"
        defaultView = "last"
        notifBgPath = defaultNotifBg
        sectionOrder = defaultSectionOrder.slice()
        toastSet = false
        hiddenNames = ["bright"]
        saveState()
        nightApplyTimer.restart()
    }

    // ═════════════════════════ QUICK ACTIONS ═════════════════════════
    property bool wifiOn: false
    property bool nightOn: false           // desired / displayed night light state
    property bool nightWasOn: false        // what was last actually applied
    property int nightRetries: 0
    property real brightness: 0.6          // 0..1 (brightnessctl)
    property bool dnd: false
    property bool gameOn: false            // game mode (animations/blur/gaps off)

    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    readonly property bool btConnecting: {
        const a = Bluetooth.defaultAdapter
        if (!a || !a.enabled || !a.devices) return false
        const devs = a.devices.values !== undefined ? a.devices.values : a.devices
        for (let i = 0; i < devs.length; i++)
            if (devs[i].state === BluetoothDeviceState.Connecting) return true
        return false
    }
    readonly property bool btConnected: {
        const a = Bluetooth.defaultAdapter
        if (!a || !a.enabled || !a.devices) return false
        const devs = a.devices.values !== undefined ? a.devices.values : a.devices
        for (let i = 0; i < devs.length; i++)
            if (devs[i].state === BluetoothDeviceState.Connected) return true
        return false
    }

    function isOn(name) {
        switch (name) {
        case "wifi":  return wifiOn
        case "bt":    return btOn
        case "night": return nightOn
        case "dnd":   return dnd
        case "game":  return gameOn
        }
        return false
    }
    function iconFor(name) {
        switch (name) {
        case "wifi":  return wifiOn ? "\udb81\udda9" : "\udb81\uddaa"
        case "bt":    return !btOn ? "\udb80\udcb2" : (btConnected ? "\udb80\udcb1" : "\udb80\udcaf")
        case "night": return "\uf186"
        case "dnd":   return "\udb80\udf77" 
        case "bright": return "\uf185"
        case "game":  return "\uec17"
        }
        return ""
    }
    function subText(name) {
        switch (name) {
        case "wifi":  return wifiOn ? "ON" : "OFF"
        case "bt":    return !btOn ? "OFF" : (btConnecting ? "Connecting…" : (btConnected ? "Connected" : "ON"))
        case "dnd":   return dnd ? "ON" : "OFF"
        case "night":  return nightOn ? nightTemp + " K" : "OFF"
        case "bright": return Math.round(brightness * 100) + "%"
        case "game":  return gameOn ? "ON" : "OFF"
        }
        return ""
    }

    Process {
        id: wifiCheck
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiOn = text.trim() === "enabled" }
    }
    Process {
        id: brightCheck
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(",")
                if (parts.length >= 4) {
                    const pct = parseInt(parts[3])
                    if (!isNaN(pct)) root.brightness = pct / 100
                }
            }
        }
    }
    // Ignored while a night-light change is pending or settling, so a check that races with
    // the apply script can't flip the state back. If night light should be ON but nothing is
    // running, it is started again (a few attempts) instead of silently switching off.
    Process {
        id: nightCheck
        command: ["pgrep", "-x", "gammastep"]
        onExited: function (code) {
            if (nightApplyTimer.running || nightSettleTimer.running) return
            if (code === 0) {
                root.nightOn = true
                root.nightWasOn = true
                root.nightRetries = 0
            } else if (root.nightOn && root.nightRetries < 5) {
                root.nightRetries++
                root.nightWasOn = false
                root.applyNight()
            } else {
                root.nightOn = false
                root.nightWasOn = false
            }
        }
    }
    function refreshStates() {
        wifiCheck.running = true
        brightCheck.running = true
        if (!nightApplyTimer.running && !nightSettleTimer.running) nightCheck.running = true
    }
    Timer { id: recheckTimer; interval: 700; onTriggered: { wifiCheck.running = true; brightCheck.running = true } }

    // brightness (throttled so dragging doesn't spawn a process per pixel; floor 1%)
    Timer {
        id: brightApplyTimer
        interval: 60
        onTriggered: Quickshell.execDetached({ command: ["brightnessctl", "set", Math.round(root.brightness * 100) + "%"] })
    }
    function setBrightness(pct) {
        brightness = Math.max(0.01, Math.min(1, pct / 100))
        brightApplyTimer.restart()
    }
    function adjustBrightness(deltaPct) { setBrightness(brightness * 100 + deltaPct) }

    // Night light restore at login: a marker in XDG_RUNTIME_DIR tells a fresh login from a
    // plain shell reload. On a fresh login the apply is forced twice, a few seconds apart.
    Process {
        id: sessionProbe
        command: ["sh", "-c",
            "m=\"${XDG_RUNTIME_DIR:-/tmp}/qa-night-restored-${HYPRLAND_INSTANCE_SIGNATURE:-nosig}\"; "
            + "if [ -e \"$m\" ]; then echo reload; else : > \"$m\"; echo fresh; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "fresh" && root.nightOn) {
                    bootApplyTimer.count = 0
                    bootApplyTimer.start()
                } else {
                    nightCheck.running = true
                }
            }
        }
    }
    Timer {
        id: bootApplyTimer
        interval: 2500
        repeat: true
        property int count: 0
        onTriggered: {
            count++
            if (!root.nightOn || count > 2) { stop(); return }
            root.nightWasOn = false
            root.nightRetries = 0
            root.applyNight()
            if (count >= 2) stop()
        }
    }
    Timer {
        id: monitorReapplyTimer
        interval: 1200
        onTriggered: {
            if (!root.nightOn) return
            root.nightWasOn = false
            root.nightRetries = 0
            root.applyNight()
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "monitoradded" || event.name === "monitoraddedv2")
                monitorReapplyTimer.restart()
        }
    }
    // gammastep: changes are debounced, the apply script runs under flock, kills the old
    // gammastep and WAITS until it is gone before starting a new one.
    readonly property string nightScript:
        "exec 9>/tmp/qa-gammastep.lock; flock 9; "
        + "pkill -x gammastep; "
        + "i=0; while pgrep -x gammastep >/dev/null && [ $i -lt 40 ]; do sleep 0.05; i=$((i+1)); done; "
        + "pkill -9 -x gammastep 2>/dev/null; "
        + "sleep \"${2:-0.15}\"; "
        + "[ \"$1\" = off ] && exit 0; "
        + "setsid -f gammastep -O \"$1\" 9>&- >/dev/null 2>&1"

    function applyNight() {
        if (!nightOn && !nightWasOn) return
        const tempOnly = nightOn && nightWasOn
        Quickshell.execDetached({
            command: ["sh", "-c", root.nightScript, "sh",
                      nightOn ? String(nightTemp) : "off",
                      tempOnly ? "0.03" : "0.15"]
        })
        nightWasOn = nightOn
        nightSettleTimer.restart()
    }
    Timer {
        id: nightApplyTimer
        interval: 150
        onTriggered: { root.applyNight(); root.saveState() }
    }
    // toggling applies quickly; temperature scrolling waits until the scrolling stops
    function queueNight(tempChange) {
        nightApplyTimer.interval = (tempChange && nightOn && nightWasOn) ? 450 : 150
        nightApplyTimer.restart()
    }
    Timer {
        id: nightSettleTimer
        interval: 1500
        onTriggered: if (root.nightOn) nightCheck.running = true
    }
    function setNightTemp(k) {
        const s = numSpec.nightTemp
        nightTemp = clamp(k, s.min, s.max)
        nightRetries = 0
        queueNight(true)
    }
    function adjustNight(deltaK) { setNightTemp(nightTemp + deltaK) }
    function scrollTile(name, dir) {
        if (name === "night") adjustNight(dir * nightStep)
        else if (name === "bright") adjustBrightness(dir * brightnessStep)
    }
    property bool gameLoaded: false
    function applyGame() {
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.config({ animations = { enabled = false }, "
            + "decoration = { rounding = 0, blur = { enabled = false }, shadow = { enabled = false } }, "
            + "general = { gaps_in = 0, gaps_out = { top = 0, right = 0, bottom = 0, left = 0 }, border_size = 0 } })"])
    }
    function setGame(on) {
        gameOn = on
        gameFile.setText(JSON.stringify({ on: on }))
        if (on) applyGame()
        else Quickshell.execDetached(["hyprctl", "reload"])   // reloads look.lua
    }
    function toggleGame() { setGame(!gameOn) }

    // shared with the Appearance page
    FileView {
        id: gameFile
        path: root.home + "/.config/quickshell/state/gamemode.json"
        printErrors: false
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const on = JSON.parse(text()).on === true
                const first = !root.gameLoaded
                root.gameLoaded = true
                if (on !== root.gameOn) {
                    root.gameOn = on
                    if (on) root.applyGame()
                } else if (first && on) {
                    root.applyGame()   // Hyprland restarted while the file still said ON
                }
            } catch (e) {}
        }
    }
    function toggleDnd() { dnd = !dnd; saveState() }
    function toggleSound() { soundEnabled = !soundEnabled; saveState() }

    function toggleItem(name) {
        switch (name) {
        case "wifi":
            Quickshell.execDetached({ command: ["nmcli", "radio", "wifi", wifiOn ? "off" : "on"] })
            wifiOn = !wifiOn
            break
        case "bt":
            BluetoothState.togglePower()
            break
        case "night":
            bootApplyTimer.stop()
            nightOn = !nightOn
            nightRetries = 0
            nightSettleTimer.restart()
            queueNight(false)
            break
        case "bright": {
            const p = Math.round(brightness * 100)
            setBrightness(p < 25 ? 25 : p < 50 ? 50 : p < 75 ? 75 : p < 100 ? 100 : 25)
            break
        }
        case "dnd":
            toggleDnd()
            break
        case "game":
            toggleGame()
            break
        }
        recheckTimer.restart()
    }
    function runAction(name) { toggleItem(name) }

    // ═════════════════════════ NOTIFICATIONS ═════════════════════════
    property int maxHistory: 100
    property bool historyReady: false

    readonly property int normalTimeout: 3000
    readonly property int criticalTimeout: 6000

    property var collapsedApps: ({})
    property var expandedSet: ({})
    property int groupCount: 0
    property bool allCollapsed: false
    property var groupOffsets: ({})

    // DND lets critical notifications through, except from apps that mark everything
    // critical (lowercase substrings of appName)
    property var dndMuteCritical: ["discord", "vesktop", "webcord", "armcord"]

    readonly property string icDown: "\uDB80\uDD40"
    readonly property string icRight: "\uDB80\uDD42"
    readonly property string icUp: "\uDB80\uDD43"
    readonly property string icLeft: "\uDB80\uDD41"
    readonly property string icCopy: "\uDB80\uDD8F"
    readonly property string icCheck: "\uDB80\uDD2C"

    signal rowsAboutToRebuild()
    signal rowsRebuilt()

    function imgSrc(p) { return !p ? "" : (p.startsWith("/") ? "file://" + p : p); }
    function canExpand(body) { return body.length > 70 || body.indexOf("\n") >= 0; }
    function groupKey(app) { return app && app !== "" ? app : "Other"; }

    function guessKind(app, summary) {
        const s = ((app || "") + " " + (summary || "")).toLowerCase()
        if (/todo|remind/.test(s)) return "reminder"
        if (/usb|disk|drive|device|mount|eject|removed|unplug|storage|udisks|udiskie/.test(s)) return "usb"
        if (/batter/.test(s)) return "battery"
        return ""
    }
    function resolveIcon(image, icon, app, summary) {
        const kind = guessKind(app, summary)
        if (kind === "reminder") return ""
        if (image && image !== "" && !String(image).startsWith("image://icon"))
            return imgSrc(image)
        const cands = []
        if (icon && icon !== "") cands.push(icon)
        if (app && app !== "") { cands.push(app); cands.push(app.toLowerCase()) }
        if (kind === "usb")
            cands.push("drive-removable-media-usb", "drive-removable-media", "media-removable", "usb-creator-gtk", "drive-harddisk-usb")
        else if (kind === "battery")
            cands.push("battery-caution", "battery")
        for (let i = 0; i < cands.length; i++) {
            const c = cands[i]
            if (c.startsWith("/")) return "file://" + c
            if (c.startsWith("image://")) return c
            const p = String(Quickshell.iconPath(c, true) || "")
            if (p !== "" && p.indexOf("missing") === -1) return p
        }
        return ""
    }
    function glyphFor(app, summary) {
        return guessKind(app, summary) === "reminder" ? "󰂞" : "\uDB80\uDC9C";
    }
    function fmtTime(ms) {
        const d = new Date(ms)
        return d.toDateString() === new Date().toDateString()
            ? Qt.formatDateTime(d, "HH:mm")
            : Qt.formatDateTime(d, "dd MMM HH:mm")
    }
    function copyText(s, b) { Quickshell.execDetached(["wl-copy", b !== "" ? s + "\n" + b : s]); }
    function copyRaw(s) { Quickshell.execDetached(["wl-copy", s]); }

// Click-to-open: raise the sending app, or launch it if it isn't running.
// `n` is a Notification, or any object with desktopEntry / appName / actions.
function openApp(n) {
    // 1) Apps that offer a "default" action know how to raise themselves best.
    const acts = n.actions || []
    for (let i = 0; i < acts.length; i++) {
        if (acts[i].identifier === "default") { acts[i].invoke(); return true }
    }

    // 2) Resolve the app's desktop entry
    let entry = null
    if (n.desktopEntry && n.desktopEntry !== "") {
        entry = DesktopEntries.byId(n.desktopEntry)
             || DesktopEntries.byId(n.desktopEntry + ".desktop")
    }
    if (!entry && n.appName && n.appName !== "")
        entry = DesktopEntries.heuristicLookup(n.appName)

    // ...and the window class names it might be using
    const ids = []
    if (n.desktopEntry) ids.push(String(n.desktopEntry).toLowerCase())
    if (n.appName) ids.push(String(n.appName).toLowerCase())
    if (entry) {
        ids.push(entry.id.toLowerCase())
        if (entry.startupClass) ids.push(entry.startupClass.toLowerCase())
    }

    // 3) Already running: focus its window
    const tl = ToplevelManager.toplevels.values
    for (let j = 0; j < tl.length; j++) {
        if (tl[j].appId && ids.indexOf(tl[j].appId.toLowerCase()) >= 0) {
            tl[j].activate()
            return true
        }
    }

    // 4) Not running: launch it
    if (entry) { entry.execute(); return true }
    return false
}

    // The panel holds exclusive keyboard focus while hovered. Close it first and raise
    // the app a moment later, so the app can actually take focus.
    property var pendingOpen: null
    Timer {
        id: openAppTimer
        interval: 80
        onTriggered: {
            if (root.pendingOpen) root.openApp(root.pendingOpen)
            root.pendingOpen = null
        }
    }
    function openAppSoon(n) { pendingOpen = n; openAppTimer.restart() }

    // ---- history ----
    ListModel { id: history }
    ListModel { id: rows }

    function removeHistory(i) {
        if (i < 0 || i >= history.count) return
        history.remove(i)
        saveTimer.restart()
        scheduleRebuild()
    }
    function clearHistory() {
        history.clear()
        saveTimer.restart()
        scheduleRebuild()
    }
    function removeGroup(name) {
        for (let i = history.count - 1; i >= 0; i--)
            if (groupKey(history.get(i).appName) === name) history.remove(i)
        saveTimer.restart()
        scheduleRebuild()
    }
    function toggleCollapse(name) {
        const c = {}
        for (const k in collapsedApps) c[k] = collapsedApps[k]
        if (c[name]) delete c[name]; else c[name] = true
        collapsedApps = c
        saveState()
        scheduleRebuild()
    }
    function toggleCollapseAll() {
        const c = {}
        if (!allCollapsed)
            for (let i = 0; i < history.count; i++) c[groupKey(history.get(i).appName)] = true
        collapsedApps = c
        saveState()
        scheduleRebuild()
    }
    // direction + flag used by the slide-in animation of the entries
    property int scrollDir: 0            // 1 = older (entries come from below), -1 = newer
    property string scrollGroupName: ""
    property int scrollEnterIdx: -1      // history index of the entry that enters the window
    property bool scrollAnimating: false
    Timer { id: scrollAnimTimer; interval: 350; onTriggered: root.scrollAnimating = false }
    // scrolls a group's visible window by `delta` entries; true if it moved
    function scrollGroup(name, delta) {
        const idxs = []
        for (let i = 0; i < history.count; i++)
            if (groupKey(history.get(i).appName) === name) idxs.push(i)
        const total = idxs.length
        const maxOff = Math.max(0, total - groupLimit)
        const cur = Math.min(groupOffsets[name] || 0, maxOff)
        const next = Math.max(0, Math.min(maxOff, cur + delta))
        if (next === cur) return false
        const o = {}
        for (const k in groupOffsets) o[k] = groupOffsets[k]
        o[name] = next
        groupOffsets = o
        scrollDir = delta > 0 ? 1 : -1
        scrollGroupName = name
        scrollEnterIdx = delta > 0 ? idxs[next + groupLimit - 1] : idxs[next]
        scrollAnimating = true
        scrollAnimTimer.restart()
        scheduleRebuild()
        return true
    }
    function toggleExpand(rowIndex, key) {
        const s = {}
        for (const k in expandedSet) s[k] = expandedSet[k]
        if (s[key]) delete s[key]; else s[key] = true
        expandedSet = s
        rows.setProperty(rowIndex, "expanded", s[key] === true)
    }

    Timer { id: rebuildTimer; interval: 20; onTriggered: root.rebuildRows() }
    function scheduleRebuild() { rebuildTimer.restart(); }
    onGroupLimitChanged: scheduleRebuild()

    function rebuildRows() {
        rowsAboutToRebuild()
        rows.clear()

        const order = []
        const groups = {}
        for (let i = 0; i < history.count; i++) {
            const k = groupKey(history.get(i).appName)
            if (!groups[k]) { groups[k] = []; order.push(k) }
            groups[k].push(i)
        }

        let collapsedN = 0
        for (let g = 0; g < order.length; g++) {
            const name = order[g]
            const idxs = groups[name]
            const first = history.get(idxs[0])
            const coll = collapsedApps[name] === true
            if (coll) collapsedN++

            rows.append({
                rowType: "header", groupName: name,
                summary: first.summary, body: "", appName: first.appName,
                appIcon: first.appIcon, image: "", time: first.time,
                hIndex: -1, grpCount: idxs.length, collapsed: coll,
                expanded: false, rowKey: ""
            })
            if (coll) continue

            const total = idxs.length
            const off = Math.max(0, Math.min(groupOffsets[name] || 0, Math.max(0, total - groupLimit)))
            const end = Math.min(total, off + groupLimit)
            for (let j = off; j < end; j++) {
                const e = history.get(idxs[j])
                const key = e.time + "|" + e.summary
                rows.append({
                    rowType: "item", groupName: name,
                    summary: e.summary, body: e.body, appName: e.appName,
                    appIcon: e.appIcon, image: e.image, time: e.time,
                    hIndex: idxs[j], grpCount: total, collapsed: false,
                    expanded: expandedSet[key] === true, rowKey: key
                })
            }
            if (total > groupLimit) {
                rows.append({
                    rowType: "pager", groupName: name,
                    summary: (off + 1) + "–" + end + " of " + total, body: "", appName: "",
                    appIcon: "", image: "", time: 0,
                    hIndex: off, grpCount: total, collapsed: false,
                    expanded: false, rowKey: ""
                })
            }
        }
        groupCount = order.length
        allCollapsed = order.length > 0 && collapsedN === order.length
        rowsRebuilt()
    }

    // history file (the bar reads it for the notification count)
    FileView {
        id: store
        path: root.home + "/.cache/43pr/notifications.json"
        printErrors: false
        onLoaded: {
            try {
                const arr = JSON.parse(text())
                for (let i = 0; i < arr.length; i++) {
                    const e = arr[i]
                    history.append({
                        summary: String(e.summary || ""),
                        body: String(e.body || ""),
                        appName: String(e.appName || ""),
                        appIcon: String(e.appIcon || ""),
                        image: String(e.image || ""),
                        time: Number(e.time) || 0
                    })
                }
            } catch (e) { console.warn("sidepanel: bad history file: " + e) }
            root.historyReady = true
            root.scheduleRebuild()
        }
        onLoadFailed: root.historyReady = true
    }
    // true while the notification settings window is open (written by Notifications.qml)
    property bool settingsOpenUi: false
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/notifications-ui.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.settingsOpenUi = !!JSON.parse(text()).open } catch (e) {}
        }
    }
    // ---- popup (toast) settings, written by Notifications.qml ----
    property int toastW: 340
    property int toastH: 90
    property int toastScalePct: 100
    property int toastText: 13
    property int toastBgPct: 85
    property int toastRadius: 12
    property int toastShowMs: 5000
    property int toastAnim: 150
    property bool toastIcon: true
    property bool toastBody: true
    property bool toastBorder: false
    property bool toastHoverPause: true
    readonly property real toastK: toastScalePct / 100

    FileView {
        path: root.home + "/.config/quickshell/state/notifications-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const s = JSON.parse(text())
                if (typeof s.popupWidth  === "number") root.toastW = s.popupWidth
                if (typeof s.popupHeight === "number") root.toastH = s.popupHeight
                if (typeof s.uiScale     === "number") root.toastScalePct = s.uiScale
                if (typeof s.textSize    === "number") root.toastText = s.textSize
                if (typeof s.bgOpacity   === "number") root.toastBgPct = s.bgOpacity
                if (typeof s.radius      === "number") root.toastRadius = s.radius
                if (typeof s.showMs      === "number") root.toastShowMs = s.showMs
                if (typeof s.animMs      === "number") root.toastAnim = s.animMs
                if (typeof s.showIcon    === "boolean") root.toastIcon = s.showIcon
                if (typeof s.showBody    === "boolean") root.toastBody = s.showBody
                if (typeof s.showBorder  === "boolean") root.toastBorder = s.showBorder
                if (typeof s.hoverPause  === "boolean") root.toastHoverPause = s.hoverPause
            } catch (e) {}
        }
    }
    Timer {
        id: saveTimer
        interval: 400
        onTriggered: {
            if (!root.historyReady) return
            const out = []
            for (let i = 0; i < history.count; i++) {
                const e = history.get(i)
                out.push({ summary: e.summary, body: e.body, appName: e.appName, appIcon: e.appIcon, image: e.image, time: e.time })
            }
            store.setText(JSON.stringify(out))
        }
    }

    // ---- sound / DND ----
    function playSound(name) {
        if (!soundEnabled) return
        Quickshell.execDetached([
            "sh", "-c",
            'f="/usr/share/sounds/freedesktop/stereo/$1.oga"; '
            + 'if [ -f "$f" ]; then pw-play "$f" 2>/dev/null || paplay "$f" 2>/dev/null; '
            + 'else canberra-gtk-play -i "$1" 2>/dev/null; fi',
            "sh", name
        ])
    }
    function dndBlocks(n) {
        if (!dnd) return false
        const app = (n.appName || "").toLowerCase()
        if (app === "battery") return false
        if (n.urgency !== NotificationUrgency.Critical) return true
        for (let i = 0; i < dndMuteCritical.length; i++)
            if (app.indexOf(dndMuteCritical[i]) >= 0) return true
        return false
    }
    function soundFor(n) {
        if (n.appName === "Todo") return "alarm-clock-elapsed"
        if (n.urgency === NotificationUrgency.Critical) return "dialog-warning"
        return "message-new-instant"
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            if (n.lastGeneration) return
            const blocked = root.dndBlocks(n)
            if (!blocked) root.playSound(root.soundFor(n))
            if (!root.mounted) root.pickScreen()
            n.tracked = !blocked && root.toasts
            if (n.transient) return

            const img = (n.image && !String(n.image).startsWith("image://")) ? String(n.image) : ""
            // show the newest entries of that app again
            const gk = root.groupKey(n.appName)
            if (root.groupOffsets[gk]) {
                const o = {}
                for (const k in root.groupOffsets) o[k] = root.groupOffsets[k]
                delete o[gk]
                root.groupOffsets = o
            }
            history.insert(0, {
                summary: n.summary || "",
                body: n.body || "",
                appName: n.appName || "",
                appIcon: n.appIcon || "",
                image: img,
                time: Date.now()
            })
            if (history.count > root.maxHistory) history.remove(root.maxHistory, history.count - root.maxHistory)
            saveTimer.restart()
            root.scheduleRebuild()
        }
    }

    // ---- battery alerts (event driven) ----
    property real lastBat: -1
    property bool bat20: false
    property bool bat15: false

    function notifyBat(urgency, icon, title, pct) {
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", urgency, "-i", icon, title, "Battery is at " + Math.round(pct) + "%"])
    }
    function checkBattery() {
        if (!UPower.displayDevice.ready) return
        const p = UPower.displayDevice.percentage
        if (!UPower.onBattery) { bat20 = false; bat15 = false; lastBat = p; return }
        if (lastBat < 0) { lastBat = p; return }
        if (p > 20) bat20 = false
        if (p > 15) bat15 = false
        if (!bat20 && lastBat > 20 && p <= 20) { bat20 = true; notifyBat("normal", "battery-caution", "Battery Low", p) }
        if (!bat15 && lastBat > 15 && p <= 15) { bat15 = true; notifyBat("critical", "battery-empty", "Battery Critical", p) }
        lastBat = p
    }
    Connections {
        target: UPower.displayDevice
        function onReadyChanged() { root.checkBattery() }
        function onPercentageChanged() { root.checkBattery() }
        function onStateChanged() { root.checkBattery() }
    }
    Connections {
        target: UPower
        function onOnBatteryChanged() { root.checkBattery() }
    }

    Component.onCompleted: {
        BluetoothState.init()
        checkBattery()
        scheduleRebuild()
    }

    // ═════════════════════════ IPC ═════════════════════════
    IpcHandler {
        target: "sidepanel"
        function toggle(): void { root.clearAnchor(); root.togglePanel() }
        function open(): void { root.clearAnchor(); root.openPanel() }
        function close(): void { root.closePanel() }
        function settings(): void { root.openSettings() }
        // screen name · bar position (top|right|bottom|left) · px along the bar · px from screen edge to bar inner edge
        function toggleAt(screen: string, position: string, along: int, edge: int): void {
            if (root.panelOpen) { root.closePanel(); return }
            root.setAnchor(screen, position, along, edge)
            root.openPanel()
        }
        function openAt(screen: string, position: string, along: int, edge: int): void {
            root.setAnchor(screen, position, along, edge)
            root.openPanel()
        }
        function toggleAtView(screen: string, position: string, along: int, edge: int, view: string): void {
            if (root.panelOpen) { root.closePanel(); return }
            if (view === "calendar" || view === "weather") { root.calMode = view; root.viewPinned = true }
            root.setAnchor(screen, position, along, edge)
            root.openPanel()
        }
        // keybind: qs ipc call sidepanel view weather
        function view(name: string): void {
            if (name === "calendar" || name === "weather") {
                root.calMode = name
                if (!root.panelOpen) root.viewPinned = true
            }
        }
    }
    // kept so existing keybinds / bar calls keep working
    IpcHandler {
        target: "notifications"
        function toggle(): void { root.clearAnchor(); root.togglePanel() }
        function open(): void { root.clearAnchor(); root.openPanel() }
        function close(): void { root.closePanel() }
        function clear(): void { root.clearHistory() }
        function dnd(): void { root.toggleDnd() }
        function isDnd(): bool { return root.dnd }
        function sound(): void { root.toggleSound() }
        function collapseAll(): void { root.toggleCollapseAll() }
        function settings(): void { Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"]) }
    }
    IpcHandler {
        target: "qa"
        function toggle(): void { root.clearAnchor(); root.togglePanel() }
        function show(): void { root.clearAnchor(); root.openPanel() }
        function hide(): void { root.closePanel() }
        function settings(): void { root.openSettings() }
        function nightToggle(): void { root.toggleItem("night") }
        function gameToggle(): void { root.toggleItem("game") }
        function nightAdjust(delta: int): void { root.adjustNight(delta) }
    }

    // ═════════════════════════ WINDOW ═════════════════════════
    LazyLoader {
        active: root.mounted

        PanelWindow {
            id: win
            screen: root.targetScreen

            // Feed the window's readiness into the lifecycle (restored when the window is destroyed)
            Binding { target: life; property: "sized"; value: win.width > 0 && win.height > 0 }
            // contentReady only becomes true once the layout has stopped changing for 180 ms
            readonly property string layoutSig: mainCol.height + "|" + calBox.height + "|" + notifsCol.height
                                                + "|" + panelClip.width + "|" + panelClip.height
            property bool layoutStable: false
            onLayoutSigChanged: { layoutStable = false; stableTimer.restart() }
            Timer { id: stableTimer; interval: 180; running: true; onTriggered: win.layoutStable = true }
            Binding { target: life; property: "contentReady"; value: win.layoutStable && mainCol.height > 0 }
            Binding { target: life; property: "frameWindow"; value: panelClip.Window.window }

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "sidepanel"
            // keyboard focus only while the mouse is over the panel
            WlrLayershell.keyboardFocus: (root.panelOpen && panelClip.hovered)
                                         ? WlrKeyboardFocus.Exclusive
                                         : WlrKeyboardFocus.None

            // Only the panel (or toast stack) receives input; clicks outside pass through.
            // The region uses inputRect (an untransformed twin of the panel), NOT the panel
            // itself: while it animates the panel is scaled/tilted, which would shrink the
            // region and leave dead areas. changed() is re-emitted because the region doesn't
            // always follow geometry changes on its own.
            mask: Region {
                id: inputMask
                item: root.panelOpen ? inputRect : stack
            }

            function emitMaskChanged() { inputMask.changed() }
            // Qt.callLater with the same function reference is coalesced into one call
            function refreshMask() { Qt.callLater(win.emitMaskChanged) }

            Connections {
                target: root
                function onPanelOpenChanged() { win.refreshMask() }
            }
            Timer { running: root.panelOpen; interval: 400;  onTriggered: win.refreshMask() }
            Timer { running: root.panelOpen; interval: 1500; onTriggered: win.refreshMask() }

            Component.onCompleted: keys.forceActiveFocus()

            FocusScope {
                id: keys
                anchors.fill: parent
                focus: true

                Keys.onPressed: function (event) {
                    if (!root.panelOpen) return
                    switch (event.key) {
                    case Qt.Key_Escape:   root.closePanel(); event.accepted = true; return
                    case Qt.Key_Down:
                    case Qt.Key_Right:    root.focusStep(keys, true); event.accepted = true; return
                    case Qt.Key_Up:
                    case Qt.Key_Left:     root.focusStep(keys, false); event.accepted = true; return
                    case Qt.Key_PageUp:   root.calMonthOffset -= 1; event.accepted = true; return
                    case Qt.Key_PageDown: root.calMonthOffset += 1; event.accepted = true; return
                    case Qt.Key_Home:     root.calMonthOffset = 0; event.accepted = true; return
                    case Qt.Key_Plus:
                    case Qt.Key_Equal:    root.adjustBrightness(root.brightnessStep); event.accepted = true; return
                    case Qt.Key_Minus:    root.adjustBrightness(-root.brightnessStep); event.accepted = true; return
                    }
                }

                Column {
                    id: stack
                    visible: !root.panelOpen
                    width: Math.round(root.toastW * root.toastK)
                    spacing: root.px(8)

                    // default: top centre (below the bar if it is on top)
                    x: Math.max(0, Math.min(win.width - width, root.toastFx * win.width - width / 2))
                    y: root.toastSet
                       ? Math.max(0, Math.min(Math.max(0, win.height - height), root.toastY))
                       : 12 + (root.barPos === "top" ? root.barEdge : 0)

                    // drag anywhere on a toast to move the whole stack
                    DragHandler {
                        id: stackDrag
                        target: null
                        cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
                        property real startX: 0
                        property real startY: 0
                        onActiveChanged: {
                            if (active) {
                                startX = stack.x
                                startY = stack.y
                            } else if (root.toastSet) {
                                root.saveState()
                            }
                        }
                        onTranslationChanged: {
                            if (!active) return
                            const nx = Math.max(0, Math.min(win.width - stack.width, startX + translation.x))
                            const ny = Math.max(0, Math.min(Math.max(0, win.height - stack.height), startY + translation.y))
                            root.toastFx = (nx + stack.width / 2) / win.width
                            root.toastY = ny
                            root.toastSet = true
                        }
                    }

                    Repeater {
                        model: server.trackedNotifications

                        delegate: Item {
                            id: wrapper
                            required property var modelData
                            property bool shown: false
                            property bool leaving: false
                            property bool wasExpired: false
                            property bool notificationClosed: false
                            property bool expanded: false
                            property bool copied: false
                            property real lifeLeft: 1      // invisible countdown = toast lifetime
                            readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                            readonly property bool persistent: modelData.expireTimeout === 0
                            readonly property int lifetime: persistent ? 0 : (critical ? root.toastShowMs * 2 : root.toastShowMs)
                            function restartLifetime() {
                                if (persistent) progAnim.stop()
                                else if (!leaving && !notificationClosed) progAnim.restart()
                            }
                            width: root.toastW * root.toastK
                            height: card.height

                            function close(expired) {
                                if (leaving || notificationClosed) return
                                wasExpired = expired
                                leaving = true
                                shown = false
                                gone.start()
                            }
                            Component.onCompleted: shown = true

                            Timer {
                                id: gone
                                interval: 400
                                onTriggered: {
                                    const n = wrapper.modelData
                                    if (!n || wrapper.notificationClosed || !n.tracked) return
                                    try { if (wrapper.wasExpired) n.expire(); else n.dismiss() } catch (e) { }
                                }
                            }
                            Timer { id: copiedTimer; interval: 900; onTriggered: wrapper.copied = false }

                            NumberAnimation {
                                id: progAnim
                                target: wrapper
                                property: "lifeLeft"
                                from: 1
                                to: 0
                                duration: wrapper.lifetime
                                running: !wrapper.leaving && !wrapper.persistent && !wrapper.notificationClosed
                                paused: (root.toastHoverPause && hh.hovered) || wrapper.expanded || root.settingsOpenUi
                                onFinished: wrapper.close(true)
                            }
                            Connections {
                                target: wrapper.modelData
                                function onClosed(reason) { wrapper.notificationClosed = true; gone.stop(); progAnim.stop() }
                                function onSummaryChanged() { wrapper.restartLifetime() }
                                function onBodyChanged() { wrapper.restartLifetime() }
                                function onExpireTimeoutChanged() { wrapper.restartLifetime() }
                            }

                            Rectangle {
                                id: card
                                width: parent.width
                                height: Math.max(root.toastH * root.toastK, content.implicitHeight + 24 * root.toastK)
                                radius: root.toastRadius * root.toastK
                                color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, root.toastBgPct / 100)
                                border.width: (root.toastBorder || wrapper.critical) ? 1 : 0
                                border.color: wrapper.critical ? root.cAccent : Theme.alpha(Theme.text, 0.12)
                                opacity: wrapper.shown ? 1 : 0
                                y: wrapper.shown ? 0 : -(height + 20)
                                Behavior on y { NumberAnimation { duration: root.toastAnim; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: root.toastAnim; easing.type: Easing.InOutQuad } }
                                HoverHandler { id: hh }
                                // left click: open the sending app + dismiss, right click: open notification settings
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: stackDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            Quickshell.execDetached(["qs", "ipc", "call", "notifications", "settings"])
                                        } else {
                                            root.openApp(wrapper.modelData)
                                            wrapper.close(false)
                                        }
                                    }
                                }

                                Row {
                                    id: content
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.px(10) }
                                    spacing: root.px(10)

                                    Thumb {
                                        id: thumb
                                        active: hh.hovered
                                        size: 40 * root.toastK / root.ui
                                        visible: root.toastIcon
                                        color: "transparent"
                                        src: root.resolveIcon(wrapper.modelData.image, wrapper.modelData.appIcon,
                                                              wrapper.modelData.appName, wrapper.modelData.summary)
                                        glyph: root.glyphFor(wrapper.modelData.appName, wrapper.modelData.summary)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }


                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: root.px(3)
                                        width: parent.width - (thumb.visible ? thumb.width + parent.spacing : 0) - btnCol.width - parent.spacing

                                        Lbl {
                                            sz: 12
                                            font.bold: true
                                            width: parent.width
                                            text: wrapper.modelData.summary
                                            wrapMode: wrapper.expanded ? Text.WordWrap : Text.NoWrap
                                            font.pixelSize: Math.round(root.toastText * root.toastK)
                                        }
                                        Lbl {
                                            width: parent.width
                                            visible: root.toastBody && text !== ""
                                            text: wrapper.modelData.body
                                            color: Theme.textDim
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: wrapper.expanded ? 200 : 3
                                            font.pixelSize: Math.round((root.toastText - 2) * root.toastK)
                                        }
                                        Lbl { sz: 9; font.pixelSize: Math.round((root.toastText - 4) * root.toastK); width: parent.width; text: wrapper.modelData.appName; color: Theme.textDim; opacity: 0.7 }

                                        Row {
                                            visible: wrapper.modelData.actions.length > 0
                                            spacing: root.px(6)
                                            Repeater {
                                                model: wrapper.modelData.actions
                                                delegate: Rectangle {
                                                    id: actBtn
                                                    required property var modelData
                                                    height: root.px(20)
                                                    width: actLabel.implicitWidth + root.px(14)
                                                    radius: root.px(7)
                                                    color: Theme.alpha(Theme.text, actArea.containsMouse ? 0.22 : 0.1)
                                                    Lbl { id: actLabel; anchors.centerIn: parent; sz: 9; text: actBtn.modelData.text }
                                                    MouseArea {
                                                        id: actArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        onClicked: { actBtn.modelData.invoke(); wrapper.close(false) }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Column {
                                        id: btnCol
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: root.px(4)
                                        opacity: hh.hovered ? 1 : 0.45
                                        Behavior on opacity { NumberAnimation { duration: 120 } }

                                        IconBtn {
                                            base: 22
                                            icon: wrapper.copied ? root.icCheck : root.icCopy
                                            tip: "Copy"
                                            onClicked: {
                                                root.copyText(wrapper.modelData.summary, wrapper.modelData.body)
                                                wrapper.copied = true
                                                copiedTimer.restart()
                                            }
                                        }
                                        IconBtn {
                                            base: 22
                                            visible: root.canExpand(wrapper.modelData.body)
                                            icon: wrapper.expanded ? root.icUp : root.icDown
                                            tip: wrapper.expanded ? "Collapse" : "Expand"
                                            onClicked: wrapper.expanded = !wrapper.expanded
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Plain Item tracking the panel's target geometry (see `mask` above)
                Item {
                    id: inputRect
                    x: Math.round(panelClip.x)
                    y: Math.round(panelClip.y)
                    width: Math.round(panelClip.width)
                    height: Math.round(panelClip.height)
                    onXChanged: win.refreshMask()
                    onYChanged: win.refreshMask()
                    onWidthChanged: win.refreshMask()
                    onHeightChanged: win.refreshMask()
                }

                // ───────────── the panel ─────────────
                // Same open/close animation as the settings window (fade + pop + tilt)
                PerspectivePanel {
                    id: panelClip
                    tiltStrength: root.tiltStrength
                    readonly property real along: root.anchorAlong >= 0 ? root.anchorAlong
                                                : (root.vert ? win.height / 2 : win.width / 2)
                    // which screen edge the panel hugs
                    readonly property bool leftSide: root.panelSide === "auto"
                                                     ? (root.vert ? root.sidePos === "left" : true)
                                                     : root.panelSide === "left"
                    // full gap only when the panel is on the same side as a vertical bar
                    readonly property real sideGap: (root.vert && leftSide === (root.sidePos === "left"))
                                                    ? root.edgePx + Math.max(0, root.edgeMargin - 2)
                                                    : root.edgeMargin
                    readonly property real topLimit: root.vert ? root.frameBare : Math.max(root.bandT, root.sidePos === "top" ? root.edgePx + 4 : root.edgeMargin)
                    readonly property real bottomLimit: root.vert ? root.frameBare : Math.max(root.bandB, root.sidePos === "bottom" ? root.edgePx + 4 : root.edgeMargin)
                    readonly property real maxH: (win.height - topLimit - bottomLimit) * root.panelHeight / 100
                    readonly property int fullW: Math.round(root.panelWidth * root.ui)
                    readonly property int fullH: Math.round(root.notifsHeight > 0
                                                            ? Math.min(panel.implicitHeight, maxH)
                                                            : maxH)

                    width: fullW
                    height: fullH

                    open: life.opened && root.panelOpen
                    cacheContent: false
                    prewarm: win.width > 0 && win.height > 0 && !life.opened
                    fadeDuration: 260
                    popDuration: 340
                    tiltDuration: 380
                    popEasing: Easing.OutCubic
                    closedScale: 0.7

                    // hugs the left or right screen edge; vertical bars keep their own side
                    x: Math.round(leftSide ? Math.max(sideGap, root.bandL) : win.width - fullW - Math.max(sideGap, root.bandR))
                    y: Math.round(root.vert
                        ? Math.max(topLimit, Math.min(win.height - bottomLimit - fullH, along - Math.floor(fullH / 2)))
                        : (root.sidePos === "top" ? topLimit
                                                  : win.height - bottomLimit - fullH))

                    Rectangle {
                        id: panel

                        readonly property int pad: root.px(14)
                        implicitHeight: mainCol.height + 2 * pad
                        anchors.fill: parent
                        radius: root.cornerRadius
                        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, root.bgFrac)
                        antialiasing: true
                        clip: true
                        // swallow clicks on the panel background
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

                        // border drawn above everything (picture, content), antialiased so it
                        // survives the tilt / scale transform
                        Rectangle {
                            anchors.fill: parent
                            z: 50
                            color: "transparent"
                            radius: root.cornerRadius
                            antialiasing: true
                            border.width: root.borderWidth
                            border.color: Theme.alpha(root.cAccent, root.borderOpacity / 100)
                        }
                        // background picture: fills the whole panel, edge to edge
                        Item {
                            id: notifBgSrc
                            anchors.fill: parent
                            anchors.margins: panel.border.width
                            visible: false
                            clip: true
                            Image {
                                id: notifBgImg
                                readonly property bool active: root.notifBgEnabled && root.notifBgPath !== ""
                                // picture's own aspect ratio (1 while still loading)
                                readonly property real aspect: implicitHeight > 0 ? implicitWidth / implicitHeight : 1
                                // smallest size that fully covers the panel, then scaled by ZOOM
                                readonly property real coverW: Math.max(parent.width, parent.height * aspect)
                                width: coverW * root.notifBgZoom / 100
                                height: width / aspect
                                // centred, then shifted by POSITION X / Y (% of the panel)
                                x: (parent.width - width) / 2 + parent.width * root.notifBgPosX / 100
                                y: (parent.height - height) / 2 + parent.height * root.notifBgPosY / 100
                                source: active ? root.imgSrc(root.notifBgPath) : ""
                                fillMode: Image.Stretch
                                asynchronous: true
                                cache: true
                                mipmap: false
                                sourceSize.width: 1024
                            }
                        }
                        Rectangle {
                            id: notifFadeMask
                            anchors.fill: parent
                            anchors.margins: panel.border.width
                            visible: false
                            radius: Math.max(0, root.cornerRadius - panel.border.width)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, root.notifBgFadeTop / 100) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, root.notifBgFadeBottom / 100) }
                            }
                        }
                        OpacityMask {
                            id: notifBg
                            anchors.fill: parent
                            anchors.margins: panel.border.width
                            source: notifBgSrc
                            maskSource: notifFadeMask
                            visible: notifBgImg.active && notifBgImg.status === Image.Ready
                            opacity: (root.notifBgOpacity / 100) * root.bgFrac
                        }
                        // ═════════ main view ═════════
                        Column {
                            id: mainCol
                            x: panel.pad
                            // centred so top and bottom padding are always equal
                            y: Math.max(0, Math.round((panel.height - height) / 2))
                            width: panel.width - 2 * panel.pad
                            spacing: root.px(12)

                            // Body sections — order controlled by root.sectionOrder
                            Item {
                                id: sectionsCol
                                width: parent.width
                                readonly property real spacing: root.px(12)

                                function itemOf(id) {
                                    return id === "calendar" ? calBox : (id === "quick" ? qaBox : notifsCol)
                                }
                                // y offset of a section = heights of the visible sections above it
                                function slotY(id) {
                                    let y = 0
                                    const ord = root.sectionOrder
                                    for (let i = 0; i < ord.length; i++) {
                                        if (ord[i] === id) return y
                                        const it = itemOf(ord[i])
                                        if (it.visible) y += it.height + spacing
                                    }
                                    return y
                                }
                                function totalH() {
                                    let h = 0, n = 0
                                    const ord = root.sectionOrder
                                    for (let i = 0; i < ord.length; i++) {
                                        const it = itemOf(ord[i])
                                        if (it.visible) { h += it.height; n++ }
                                    }
                                    return h + Math.max(0, n - 1) * spacing
                                }
                                height: Math.ceil(totalH())
                                // ---- calendar + weather (CalendarWeather.qml) ----
                                CalendarWeather {
                                    id: calBox
                                    y: sectionsCol.slotY("calendar")
                                    visible: root.showCalendar
                                    width: parent.width
                                    ui: root.ui
                                    tx: root.tx
                                    accent: root.cAccent
                                    animMs: root.animMs
                                    active: root.panelOpen
                                    mode: root.calMode
                                    scrollSwitch: root.scrollSwitch
                                    showCity: root.showCity
                                    calUpper: root.calUpper
                                    showDate: root.showDate
                                    now: clk.date
                                    weekMonday: root.weekMonday
                                    clock24: root.clock24
                                    clockSeconds: root.clockSeconds
                                    reminders: root.reminders
                                    monthOffset: root.calMonthOffset
                                    selTs: root.selTs
                                    showDivider: root.sectionOrder[0] !== "calendar"
                                    tryAddReminder: root.addReminder
                                    onModeRequested: m => root.calMode = m
                                    onMonthOffsetRequested: v => root.calMonthOffset = v
                                    onSelTsRequested: v => root.selTs = v
                                }
                                // ---- quick actions ----
                                Column {
                                    id: qaBox
                                    z: 5
                                    y: sectionsCol.slotY("quick")
                                    visible: root.showQuick && root.visibleTiles.length > 0
                                    width: parent.width
                                    spacing: root.px(8)

                                    Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.text, 0.12) }

                                    Grid {
                                        id: tileGrid
                                        visible: root.visibleTiles.length > 0
                                        width: parent.width
                                        columns: root.effectiveColumns
                                        rowSpacing: root.px(8)
                                        columnSpacing: root.px(8)

                                        Repeater {
                                            model: root.visibleTiles
                                            delegate: SpTile {
                                                id: tile
                                                required property var modelData
                                                width: Math.floor((tileGrid.width - (root.effectiveColumns - 1) * tileGrid.columnSpacing) / root.effectiveColumns)
                                                icon: root.iconFor(modelData.name)
                                                label: modelData.short
                                                sub: root.subText(modelData.name)
                                                on: root.isOn(modelData.name)
                                                blinking: modelData.name === "bt" && root.btConnecting
                                                onClicked: root.runAction(modelData.name)
                                                onScrolled: dir => root.scrollTile(modelData.name, dir)
                                                tip: modelData.label + " · " + root.subText(modelData.name)
                                                     + (modelData.name === "night" || modelData.name === "bright" ? "  (scroll to adjust)" : "")
                                            }
                                        }
                                    }
                                }

                                // ---- notifications ----
                                Column {
                                    id: notifsCol
                                    y: sectionsCol.slotY("notifs")
                                    width: parent.width
                                    spacing: root.px(6)
                                    visible: root.showNotifs

                                    // fixed list area, independent of how many notifications exist
                                    readonly property real listH: {
                                        const gaps = (calBox.visible ? 1 : 0) + (qaBox.visible ? 1 : 0)
                                        const others = 2 * panel.pad
                                            + (calBox.visible ? calBox.height : 0)
                                            + (qaBox.visible ? qaBox.height : 0)
                                            + gaps * sectionsCol.spacing
                                            + nHdr.height + spacing
                                        const avail = Math.max(root.px(90), panelClip.maxH - others)
                                        return root.notifsHeight > 0 ? Math.min(root.px(root.notifsHeight), avail) : avail
                                    }

                                    // header
                                    Item {
                                        id: nHdr
                                        z: 10
                                        width: parent.width
                                        height: root.px(24)
                                        Lbl {
                                            anchors { left: parent.left; leftMargin: root.px(8); verticalCenter: parent.verticalCenter }
                                            sz: 13
                                            font.bold: true
                                            text: (root.notifTitleUpper ? "NOTIFICATIONS" : "Notifications") + (history.count > 0 ? "  " + history.count : "")
                                        }
                                        Row {
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            spacing: root.px(4)
                                            IconBtn {
                                                visible: false
                                                icon: root.soundEnabled ? "󰕾" : "󰖁"
                                                tip: "Sound: " + (root.soundEnabled ? "ON" : "OFF")
                                                rest: root.soundEnabled ? 0.08 : 0.3
                                                onClicked: root.toggleSound()
                                            }
                                            IconBtn {
                                                visible: history.count > 0
                                                icon: "\uea81"
                                                tip: "Clear all"
                                                iconScale: 0.4  
                                                tint: Theme.textDim
                                                hoverTint: Theme.danger
                                                rest: 0
                                                hot: 0
                                                onClicked: root.clearHistory()
                                            }
                                            IconBtn {
                                                icon: "󰅖"
                                                tint: Theme.textDim
                                                hoverTint: Theme.danger
                                                restOpacity: 0.6
                                                rest: 0
                                                hot: 0
                                                pointer: true
                                                tip: "Close"
                                                onClicked: root.closePanel()
                                            }
                                        }
                                    }

                                    // list area: optional centered background picture,
                                    // the empty-state label and the grouped list share one box
                                    Item {
                                        id: listArea
                                        width: parent.width
                                        height: notifsCol.listH
                                        Lbl {
                                            anchors.fill: parent
                                            visible: history.count === 0
                                            sz: 11
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            text: "No notifications"
                                            color: Theme.textDim
                                        }

                                        // grouped list
                                        ListView {
                                            id: list
                                            visible: history.count > 0
                                            anchors.fill: parent
                                            clip: true
                                            spacing: root.px(6)
                                            model: rows
                                            boundsBehavior: Flickable.StopAtBounds
                                            // history is capped at 100 entries, so keep every delegate alive:
                                            // contentHeight stays exact and the scroll position can be restored
                                            cacheBuffer: 100000

                                            // keep the scroll position when the grouped model is rebuilt
                                            property real keepY: 0
                                            Connections {
                                                target: root
                                                function onRowsAboutToRebuild() { list.keepY = list.contentY }
                                                function onRowsRebuilt() {
                                                    Qt.callLater(function () {
                                                        list.forceLayout()
                                                        list.contentY = Math.max(0, Math.min(list.keepY, list.contentHeight - list.height))
                                                    })
                                                }
                                            }

                                            delegate: Item {
                                                id: rowItem
                                                required property int index
                                                required property string rowType
                                                required property string groupName
                                                required property string summary
                                                required property string body
                                                required property string appName
                                                required property string appIcon
                                                required property string image
                                                required property real time
                                                required property int hIndex
                                                required property int grpCount
                                                required property bool collapsed
                                                required property bool expanded
                                                required property string rowKey

                                                readonly property bool isHeader: rowType === "header"
                                                readonly property bool isPager: rowType === "pager"
                                                property bool copied: false
                                                readonly property real pad: (isHeader && index > 0) ? root.px(6) : 0

                                                width: list.width
                                                height: pad + (isHeader ? headerBox.height : (isPager ? pagerBox.height : itemBox.height))

                                                Timer { id: copiedTimer; interval: 900; onTriggered: rowItem.copied = false }

                                                // ---------- group header ----------
                                                Rectangle {
                                                    id: headerBox
                                                    visible: rowItem.isHeader
                                                    y: rowItem.pad
                                                    width: parent.width
                                                    height: Math.max(root.px(22), pagerLabel.implicitHeight + root.px(6))
                                                    radius: root.px(10)
                                                    color: Theme.alpha(Theme.text, root.notifCardOpacity / 100 + (hdrArea.containsMouse ? 0.06 : 0))

                                                    MouseArea {
                                                        id: hdrArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        onClicked: root.toggleCollapse(rowItem.groupName)
                                                    }
                                                    Text {
                                                        id: chev
                                                        anchors { left: parent.left; leftMargin: root.px(8); verticalCenter: parent.verticalCenter }
                                                        text: rowItem.collapsed ? root.icRight : root.icDown
                                                        font.family: Theme.iconFont
                                                        font.pixelSize: root.px(13)
                                                        color: Theme.textDim
                                                    }
                                                    Thumb {
                                                        id: hThumb
                                                        active: hdrArea.containsMouse
                                                        size: 18
                                                        color: "transparent"
                                                        src: root.resolveIcon("", rowItem.appIcon, rowItem.appName, rowItem.summary)
                                                        glyph: root.glyphFor(rowItem.appName, rowItem.summary)
                                                        anchors { left: chev.right; leftMargin: root.px(6); verticalCenter: parent.verticalCenter }
                                                    }
                                                    Lbl {
                                                        id: hName
                                                        anchors { left: hThumb.right; leftMargin: root.px(7); verticalCenter: parent.verticalCenter }
                                                        sz: 11
                                                        font.bold: true
                                                        text: rowItem.groupName
                                                        k: root.ntx
                                                    }
                                                    Rectangle {
                                                        id: badge
                                                        anchors { left: hName.right; leftMargin: root.px(6); verticalCenter: parent.verticalCenter }
                                                        width: Math.max(height, badgeTxt.implicitWidth + root.px(10))
                                                        height: root.px(16)
                                                        radius: height / 2
                                                        color: Theme.alpha(Theme.text, 0.12)
                                                        Lbl { id: badgeTxt; anchors.centerIn: parent; sz: 9; text: rowItem.grpCount; k: root.ntx }
                                                    }
                                                    // latest message as a preview while collapsed
                                                    Lbl {
                                                        visible: rowItem.collapsed
                                                        anchors {
                                                            left: badge.right; leftMargin: root.px(8)
                                                            right: parent.right; rightMargin: root.px(8)
                                                            verticalCenter: parent.verticalCenter
                                                        }
                                                        sz: 9
                                                        color: Theme.textDim
                                                        text: rowItem.summary
                                                        k: root.ntx
                                                    }
                                                }

                                                // ---------- pager ----------
                                                Item {
                                                    id: pagerBox
                                                    visible: rowItem.isPager
                                                    x: root.px(6)
                                                    width: parent.width - root.px(6)
                                                    height: Math.max(root.px(22), pagerLabel.implicitHeight + root.px(6))
                                                    Lbl {
                                                        id: pagerLabel
                                                        anchors { left: parent.left; leftMargin: root.px(6); verticalCenter: parent.verticalCenter }
                                                        sz: 9
                                                        color: Theme.textDim
                                                        text: rowItem.summary
                                                        k: root.ntx
                                                    }
                                                    Row {
                                                        anchors { right: parent.right; rightMargin: root.px(6); verticalCenter: parent.verticalCenter }
                                                        spacing: root.px(4)
                                                        IconBtn {
                                                            base: 18
                                                            rest: 0.06
                                                            icon: root.icUp
                                                            tip: "Newer"
                                                            opacity: rowItem.hIndex > 0 ? 1 : 0.3
                                                            onClicked: root.scrollGroup(rowItem.groupName, -1)
                                                        }
                                                        IconBtn {
                                                            base: 18
                                                            rest: 0.06
                                                            icon: root.icDown
                                                            tip: "Older"
                                                            opacity: rowItem.hIndex + root.groupLimit < rowItem.grpCount ? 1 : 0.3
                                                            onClicked: root.scrollGroup(rowItem.groupName, 1)
                                                        }
                                                    }
                                                }

                                                // ---------- notification entry ----------
                                                Rectangle {
                                                    id: itemBox
                                                    visible: rowItem.rowType === "item"
                                                    x: root.px(6)
                                                    width: parent.width - root.px(6)
                                                    height: Math.max(root.px(52), textCol.implicitHeight + root.px(20))
                                                    radius: root.px(12)
                                                    color: Theme.alpha(Theme.text, rowItem.copied ? Math.max(0.2, root.notifCardOpacity / 100 + 0.14)
                                              : root.notifCardOpacity / 100)
                                                    clip: heightAnim.running
                                                    Behavior on height {
                                                        NumberAnimation { id: heightAnim; duration: 220; easing.type: Easing.OutCubic }
                                                    }
                                                    transform: Translate { id: slideTr }
                                                    HoverHandler { id: itemHover }
                                                    Component.onCompleted: {
                                                        if (!root.scrollAnimating || root.animMs <= 0) return
                                                        if (rowItem.rowType !== "item" || rowItem.groupName !== root.scrollGroupName) return
                                                        if (rowItem.hIndex === root.scrollEnterIdx) {
                                                            // the entering entry has no previous slot: fade and scale in place
                                                            opacity = 0
                                                            scale = 0.92
                                                        } else {
                                                            // the others start one slot away, where they were before the scroll
                                                            slideTr.y = root.scrollDir * (itemBox.height + root.px(6))
                                                        }
                                                        enterAnim.start()
                                                    }
                                                    ParallelAnimation {
                                                        id: enterAnim
                                                        NumberAnimation { target: slideTr; property: "y"; to: 0; duration: root.animMs * 2.2; easing.type: Easing.OutQuint }
                                                        NumberAnimation { target: itemBox; property: "opacity"; to: 1; duration: root.animMs * 2.2; easing.type: Easing.OutQuint }
                                                        NumberAnimation { target: itemBox; property: "scale"; to: 1; duration: root.animMs * 2.2; easing.type: Easing.OutQuint }
                                                    }
                                                    // wheel scrolls through the group's entries; at either end
                                                    // the event is passed on so the whole list scrolls
                                                    WheelHandler {
                                                        enabled: rowItem.grpCount > root.groupLimit
                                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                                        onWheel: event => {
                                                            const d = event.angleDelta.y
                                                            if (d === 0) { event.accepted = false; return }
                                                            event.accepted = root.scrollGroup(rowItem.groupName, d < 0 ? 1 : -1)
                                                        }
                                                    }

                                                    // click an entry: close the panel and open the sending app
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.openAppSoon({ appName: rowItem.appName, desktopEntry: "", actions: [] })
                                                            root.closePanel()
                                                        }
                                                    }

                                                    Thumb {
                                                        id: eThumb
                                                        active: itemHover.hovered
                                                        size: 30
                                                        color: Theme.alpha(Theme.text, 0.1)
                                                        src: root.resolveIcon(rowItem.image, rowItem.appIcon, rowItem.appName, rowItem.summary)
                                                        glyph: root.glyphFor(rowItem.appName, rowItem.summary)
                                                        anchors { left: parent.left; leftMargin: root.px(10); top: parent.top; topMargin: root.px(10) }
                                                    }

                                                    Column {
                                                        id: textCol
                                                        anchors {
                                                            left: eThumb.right; leftMargin: root.px(10)
                                                            right: parent.right; rightMargin: root.px(8)
                                                            top: parent.top; topMargin: root.px(10)
                                                        }
                                                        spacing: root.px(3)

                                                        Item {
                                                            width: parent.width
                                                            height: Math.max(root.px(20), eTitle.implicitHeight)
                                                            Lbl {
                                                                id: eTitle
                                                                anchors { left: parent.left; top: parent.top }
                                                                width: parent.width - eBtns.width - root.px(6)
                                                                sz: 11
                                                                font.bold: true
                                                                text: rowItem.summary
                                                                wrapMode: rowItem.expanded ? Text.WordWrap : Text.NoWrap
                                                                k: root.ntx
                                                            }
                                                            Row {
                                                                id: eBtns
                                                                anchors { right: parent.right; top: parent.top }
                                                                spacing: root.px(2)
                                                                IconBtn {
                                                                    base: 20
                                                                    rest: 0.0
                                                                    visible: root.canExpand(rowItem.body)
                                                                    icon: rowItem.expanded ? root.icUp : root.icDown
                                                                    tip: rowItem.expanded ? "Collapse" : "Expand"
                                                                    onClicked: root.toggleExpand(rowItem.index, rowItem.rowKey)
                                                                }
                                                                IconBtn {
                                                                    base: 20
                                                                    rest: 0.0
                                                                    icon: rowItem.copied ? root.icCheck : root.icCopy
                                                                    tip: "Copy"
                                                                    onClicked: {
                                                                        root.copyText(rowItem.summary, rowItem.body)
                                                                        rowItem.copied = true
                                                                        copiedTimer.restart()
                                                                    }
                                                                }
                                                                IconBtn {
                                                                    base: 20
                                                                    rest: 0.0
                                                                    icon: "󰅖"
                                                                    tip: "Remove"
                                                                    hot: 0.25
                                                                    onClicked: root.removeHistory(rowItem.hIndex)
                                                                }
                                                            }
                                                        }

                                                        // collapsed body (2 lines)
                                                        Lbl {
                                                            width: parent.width
                                                            visible: !rowItem.expanded && text !== ""
                                                            text: rowItem.body
                                                            color: Theme.textDim
                                                            textFormat: Text.PlainText
                                                            wrapMode: Text.WordWrap
                                                            maximumLineCount: 2
                                                            k: root.ntx
                                                        }

                                                        // expanded body: selectable. Selecting copies it to the clipboard.
                                                        TextEdit {
                                                            id: bodyEdit
                                                            visible: rowItem.expanded && rowItem.body !== ""
                                                            width: parent.width
                                                            height: visible ? implicitHeight : 0
                                                            readOnly: true
                                                            selectByMouse: true
                                                            persistentSelection: true
                                                            wrapMode: TextEdit.Wrap
                                                            textFormat: TextEdit.PlainText
                                                            text: rowItem.body
                                                            color: Theme.text
                                                            selectionColor: Theme.alpha(Theme.text, 0.3)
                                                            selectedTextColor: Theme.text
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Math.round(root.fs(10) * root.ntx)
                                                            Keys.onEscapePressed: root.closePanel()
                                                            onSelectedTextChanged: selTimer.restart()
                                                            Timer {
                                                                id: selTimer
                                                                interval: 450
                                                                onTriggered: {
                                                                    if (bodyEdit.selectedText !== "") {
                                                                        root.copyRaw(bodyEdit.selectedText)
                                                                        rowItem.copied = true
                                                                        copiedTimer.restart()
                                                                    }
                                                                }
                                                            }
                                                        }

                                                        Lbl {
                                                            sz: 9
                                                            width: parent.width
                                                            color: Theme.textDim
                                                            opacity: 0.7
                                                            text: (rowItem.appName !== "" ? rowItem.appName + " · " : "") + root.fmtTime(rowItem.time)
                                                            k: root.ntx
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ═════════════════════════ Reusable components ═════════════════════════

    // text follows the component scale AND the text size
    component Lbl: Text {
        property real sz: 10
        property real k: 1
        font.family: Theme.fontFamily
        font.pixelSize: Math.round(sz * root.ui * root.tx * k)
        color: Theme.text
        elide: Text.ElideRight
    }

    component Thumb: Rectangle {
        id: th
        property real size: 40
        property string src: ""
        property string glyph: "󰂚"
        property bool tintable: true
        property bool active: false      // hovered / selected
        readonly property bool tinted: tintable && root.notifIconColor === "accent"
        readonly property color tintColor: IconTune.color("tasks", active ? "taskActive" : "normal")
        width: root.px(size)
        height: width
        radius: root.px(8)
        clip: true
        Image {
            id: im
            anchors.fill: parent
            visible: !th.tinted
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(th.width * 2, th.height * 2)
            source: th.src
        }
        MultiEffect {
            anchors.fill: parent
            source: im
            visible: th.tinted && im.status === Image.Ready
            colorization: 1.0
            colorizationColor: th.tintColor
            opacity: th.active ? 1 : 0.5
        }
        Text {
            anchors.centerIn: parent
            visible: im.status !== Image.Ready
            text: th.glyph
            font.family: Theme.iconFont
            font.pixelSize: Math.round(th.width * 0.45)
            color: th.tinted ? th.tintColor : Theme.text
            opacity: th.tinted && !th.active ? 0.5 : 1
        }
    }

    component IconBtn: Rectangle {
        id: b
        property real base: 24
        property string icon: ""
        property real iconScale: 0.54 
        property string tip: ""
        property color tint: Theme.text
        property real rest: 0.08
        property real hot: 0.2
        property bool tipReady: false
        property color hoverTint: tint
        property bool pointer: false
        property real restOpacity: 1
        signal clicked()
        width: root.px(base)
        height: width
        radius: Math.round(width / 3)
        color: Theme.alpha(tint, area.containsMouse ? hot : rest)

        Text {
            anchors.centerIn: parent
            text: b.icon
            font.family: Theme.iconFont
            font.pixelSize: Math.round(b.width * b.iconScale)
            color: area.containsMouse ? b.hoverTint : b.tint
            opacity: area.containsMouse ? 1 : b.restOpacity
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: b.pointer ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: b.clicked()
            onContainsMouseChanged: {
                b.tipReady = false
                if (containsMouse) tipTimer.restart(); else tipTimer.stop()
            }
        }
        Timer { id: tipTimer; interval: 400; onTriggered: b.tipReady = true }

        Rectangle {
            visible: b.tipReady && b.tip !== "" && root.showTooltips
            anchors.top: parent.bottom
            anchors.topMargin: 6
            anchors.right: parent.right
            z: 100
            width: tipText.implicitWidth + root.px(20)
            height: tipText.implicitHeight + root.px(12)
            radius: root.px(9)
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.text, 0.15)
            Lbl { id: tipText; anchors.centerIn: parent; sz: 12; text: b.tip }
        }
    }

    // ---- keyboard-focusable controls (accent ring while focused) ----
    component SpTile: Rectangle {
        id: tl
        property string icon: ""
        property string label: ""
        property string sub: ""
        property bool on: false
        property bool blinking: false
        signal clicked()
        signal scrolled(int dir)
        property string tip: ""
        property bool tipReady: false
        Timer { id: tlTipTimer; interval: 400; onTriggered: tl.tipReady = true }
        Rectangle {
            visible: tl.tipReady && tl.tip !== "" && root.showTooltips
            z: 100
            width: tlTipText.implicitWidth + root.px(20)
            height: tlTipText.implicitHeight + root.px(12)
            radius: root.px(9)
            color: Theme.bg
            border.width: 1
            border.color: Theme.alpha(Theme.text, 0.15)
            y: tl.height + 6
            // centred under the tile, clamped so it doesn't leave the grid
            x: Math.max(-tl.x + 4, Math.min(tl.parent.width - tl.x - width - 4, (tl.width - width) / 2))
            Lbl { id: tlTipText; anchors.centerIn: parent; sz: 12; text: tl.tip }
        }
        activeFocusOnTab: true
        height: root.px(root.showTileLabels ? 52 : 40)
        radius: root.px(12)
        color: Theme.alpha(Theme.text, Math.min(1, root.quickTileOpacity / 100
                                                   + (tlArea.pressed ? 0.10 : (tlArea.containsMouse || tl.activeFocus) ? 0.04 : 0)))
        border.width: tl.activeFocus ? 1 : 0
        border.color: root.cAccent
        Behavior on color { ColorAnimation { duration: 100 } }

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                tl.clicked()
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                root.focusStep(tl, true)
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                root.focusStep(tl, false)
            } else {
                return
            }
            event.accepted = true
        }

        Column {
            anchors.centerIn: parent
            spacing: root.px(2)
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tl.icon
                font.family: Theme.iconFont
                font.pixelSize: root.px(20)
                color: tl.on ? root.cAccent : Theme.text
            }
            Lbl {
                visible: tl.sub !== "" && root.showTileLabels
                width: tl.width - root.px(8)
                horizontalAlignment: Text.AlignHCenter
                sz: 9
                color: tl.on ? root.cAccent : Theme.textDim
                text: tl.sub
            }
        }

        // blinking border while Bluetooth is connecting
        Rectangle {
            visible: tl.blinking
            anchors.fill: parent
            radius: tl.radius
            color: "transparent"
            border.width: 1
            border.color: root.cAccent
            SequentialAnimation on opacity {
                running: tl.blinking && root.animMs > 0
                loops: Animation.Infinite
                NumberAnimation { to: 0.1; duration: 500; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 500; easing.type: Easing.InOutSine }
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => { if (e.angleDelta.y !== 0) tl.scrolled(e.angleDelta.y > 0 ? 1 : -1) }
        }
        MouseArea {
            id: tlArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: {
                tl.tipReady = false
                if (containsMouse) tlTipTimer.restart(); else tlTipTimer.stop()
            }
            onClicked: { tl.forceActiveFocus(); tl.clicked() }
        }
    }

    // Slider (currently unused; kept for reuse)
    component SpSlider: Item {
        id: sr
        property string label: ""
        property string valueText: ""
        property real from: 0
        property real to: 100
        property real step: 1
        property real value: 0
        signal moved(real v)
        readonly property real ratio: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0

        activeFocusOnTab: true
        height: root.px(38)
        opacity: enabled ? 1 : 0.4

        onActiveFocusChanged: if (activeFocus) root.ensureVisible(sr, root.px(32))

        function nudge(delta) { sr.moved(Math.max(from, Math.min(to, value + delta))) }

        Keys.onPressed: function (event) {
            switch (event.key) {
            case Qt.Key_Left:     sr.nudge(-sr.step); break
            case Qt.Key_Right:    sr.nudge(sr.step); break
            case Qt.Key_PageDown: sr.nudge(-sr.step * 5); break
            case Qt.Key_PageUp:   sr.nudge(sr.step * 5); break
            case Qt.Key_Home:     sr.moved(sr.from); break
            case Qt.Key_End:      sr.moved(sr.to); break
            case Qt.Key_Down:     root.focusStep(sr, true); break
            case Qt.Key_Up:       root.focusStep(sr, false); break
            default: return
            }
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: root.px(8)
            color: "transparent"
            visible: sr.activeFocus
            border.width: 1
            border.color: root.cAccent
        }
        Lbl {
            anchors.left: parent.left
            anchors.right: srValue.left
            anchors.rightMargin: root.px(6)
            y: root.px(2)
            sz: 11
            font.bold: true
            text: sr.label
        }
        Lbl {
            id: srValue
            anchors.right: parent.right
            y: root.px(3)
            sz: 10
            color: Theme.textDim
            text: sr.valueText
        }
        Rectangle {
            id: track
            anchors.left: parent.left
            anchors.right: parent.right
            y: root.px(26)
            height: root.px(4)
            radius: height / 2
            color: Theme.alpha(Theme.text, 0.15)
            Rectangle {
                width: knob.x + knob.width / 2
                height: parent.height
                radius: parent.radius
                color: root.cAccent
            }
            Rectangle {
                id: knob
                width: root.px(14)
                height: width
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: sr.ratio * (track.width - width)
                color: root.cText
            }
        }
        MouseArea {
            anchors.fill: parent
            anchors.topMargin: root.px(16)
            preventStealing: true
            enabled: sr.enabled
            function apply(mx) {
                const usable = track.width - knob.width
                if (usable <= 0) return
                const r = Math.max(0, Math.min(1, (mx - knob.width / 2) / usable))
                const raw = sr.from + r * (sr.to - sr.from)
                const snapped = sr.from + Math.round((raw - sr.from) / sr.step) * sr.step
                sr.moved(Math.max(sr.from, Math.min(sr.to, snapped)))
            }
            onPressed: mouse => { sr.forceActiveFocus(); apply(mouse.x) }
            onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
        }
    }
}