import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.modules.bar

Item {
    id: page

    property real marginLeft: 0
    property real marginRight: 10
    readonly property int sideMargin: 20
    property real marginTop: 0
    property real marginBottom: 0
    // Settings.qml listens for this and gives keyboard focus back to the window (so Esc works)
    signal searchFocusReleased()
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"
    // Bar config (shared with the bar through state/bar-state.json)
    readonly property var defaults: ({
        position: "left", style: "strip", thickness: 22, margin: 4, insetH: 5, insetV: 5,
        reserveSpace: true, noReserve: "top,bottom", allScreens: true, dragModules: true, autoFit: true,
        scale: 1, barScale: 0.8, bgOpacity: 0.45, syncOpacity: true, border: true, borderOpacity: 0.3, radius: 15, calRadius: 15, calScale: 0.9,
        tooltips: true, tooltipHints: true, tooltipBorder: false, tipDelay: 450, tooltipScale: 0.85,
        modPad: 0, islandGap: 4, wsDot: 15, wsGap: 10, wsScroll: true, wsStyle: "minimal",
        wsTextScale: 1.35, wsText: true,
        tasksScale: 1, tasksGap: 2, tasksColor: "accent",
        statsRing: true, statsNumbers: false, statsPercent: false, statsIcons: false, statsScale: 1, statsBorder: false, statsRadius: 24, statsGap: 0, statsWarn: 85, tempWarn: 85, batLowPct: 15,
        batNumber: false, batPercent: false, batRing: true, batLabel: false, batScale: 1,
        volStep: 5, volMax: 100, volScale: 1, volNumber: false, volPercent: false, volRing: true, volLabel: false,
        trayArrowScale: 1, lightIcons: "star", brightStep: 5, nightStep: 100, brightRing: true, nightRing: true,
        clock24: true, clockScale: 1, clockBold: true, dateBold: false, clockSeconds: false, clockPadHour: true, clockAmPm: true, clockDate: true, clockDay: true, clockDot: true, clockDivider: "dot", clockDayOnly: false, clockCase: "normal", dateOrder: "md", weekMonday: true,
        weatherIcon: true, weatherF: false, weatherCity: "", weatherCase: "normal", weatherSymbol: true, weatherNumber: false,
        mediaMaxW: 80, mediaScroll: true, mediaMusicOnly: true, mediaStyle: "text", mediaIcon: "state", hoverFx: "dot",
        mediaVizBars: 10, mediaVizWidth: 40, mediaVizDot: 2, mediaVizHeight: 11, mediaVizSens: 100, mediaVizRound: true, mediaVizFade: true,
        stripCorner: "tab", stripAngle: 18, stripRadius: 11, stripFlare: 14, stripDivide: "wings", stripPad: 3, stripFrame: true, frameRadius: 13, frameMargin: 4, borderWidth: 1,
        posTop: 0, posBottom: 0, posLeft: 0, posRight: 0,
        clockPrimary: "calendar", clockSecondary: "settings", clockTertiary: "barsettings",
        settingsPrimary: "settings", settingsSecondary: "barsettings", settingsTertiary: "none",
        hidden: "settings,netspeed,net,gputemp,night,bright,tasks",
        startMods: "cputemp,cpu,gpu,ram,tasks,tray,ws,gputemp",
        midLeftMods: "",
        centerMods: "clock,weather",
        midRightMods: "",
        endMods: "media,volume,battery,net,bt,notif,launcher,power,bright,night,settings,netspeed",
        layout: "{\"top\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"clock,weather,tasks\",\"midRight\":\"\",\"end\":\"\"},\"right\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"\"},\"bottom\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"\"},\"left\":{\"start\":\"cpu,gpu,ram,cputemp,tray,ws,gputemp\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"volume,battery,media,net,bt,notif,launcher,power,bright,night,settings,netspeed\"}}"
    })
    readonly property var positions: ["top", "right", "bottom", "left"]
    readonly property var styles: ["floating", "joined", "strip", "islands"]
    readonly property var clockActions: ["calendar", "quickactions", "settings", "barsettings", "none"]
    readonly property var settingsActions: ["settings", "barsettings", "quickactions", "none"]
    readonly property var actionLabels: ({ calendar: "SIDE PANEL", quickactions: "QUICK ACTIONS", barsettings: "BAR SETTINGS" })
    readonly property var caseOptions: ["normal", "upper", "lower"]
    readonly property var caseLabels: ({ normal: "NORMAL", upper: "UPPERCASE", lower: "LOWERCASE" })
    readonly property var dividerOptions: ["dot", "bar"]
    readonly property var dividerLabels: ({ dot: "•  DOT", bar: "|  BAR" })
    readonly property var dateOrderOptions: ["dm", "md"]
    readonly property var dateOrderLabels: ({ dm: "DAY / MONTH", md: "MONTH / DAY" })

    // Module order / section placement is changed by dragging modules on the bar itself.
    // This page only turns modules on and off. Drag modules to ANY screen edge on the bar itself.
    readonly property var moduleDefs: [
        // essentials
        { id: "clock",    l: "CLOCK" },
        { id: "weather",  l: "WEATHER" },
        { id: "ws",       l: "WORKSPACES" },
        { id: "tasks",    l: "OPEN APPS" },
        { id: "tray",     l: "SYSTEM TRAY" },
        // everyday status
        { id: "volume",   l: "VOLUME" },
        { id: "battery",  l: "BATTERY" },
        { id: "net",      l: "NETWORK" },
        { id: "bt",       l: "BLUETOOTH" },
        // quick access
        { id: "media",    l: "MEDIA" },
        { id: "notif",    l: "NOTIFS" },
        { id: "power",    l: "POWER" },
        { id: "settings", l: "SETTINGS" },
        { id: "launcher", l: "LAUNCHER" },
        // system monitoring
        { id: "cpu",      l: "CPU" },
        { id: "ram",      l: "RAM" },
        { id: "gpu",      l: "GPU" },
        { id: "netspeed", l: "NET SPEED" },
        { id: "cputemp",  l: "CPU TEMP" },
        { id: "gputemp",  l: "GPU TEMP" },
        // display and extras
        { id: "bright",   l: "BRIGHTNESS" },
        { id: "night",    l: "NIGHT LIGHT" }
    ]

    // values changed from their defaults (reassigned on every change so bindings update)
    property var s: ({})
    property bool selfWrite: false

    function val(k) { return s[k] !== undefined ? s[k] : defaults[k] }

    function set(k, v) {
        const o = {}
        o[k] = v
        setMany(o)
    }

    function setMany(o) {
        s = Object.assign({}, s, o)
        saveTimer.restart()
    }

    function resetAll() {
        s = ({})
        saveTimer.restart()
    }

    // Per-section reset: drop the overrides so the keys fall back to defaults.
    // Keys match the section `key:`. "position" is left out of the bar section
    // on purpose (it moves the whole bar through IPC).
    readonly property var sectionKeys: ({
        bar: ["style", "autoFit", "stripDivide", "stripCorner", "stripFrame", "stripPad",
              "stripRadius", "stripAngle", "stripFlare", "frameRadius", "frameMargin",
              "barScale", "bgOpacity", "modPad", "islandGap", "radius", "thickness",
              "insetH", "insetV", "margin", "scale", "borderOpacity", "borderWidth",
              "border", "allScreens", "dragModules", "syncOpacity", "noReserve"],
        modules: ["hidden"],
        units: ["clock24", "weatherF"],
        clock: ["clockScale", "clockBold", "dateBold", "clockSeconds", "clockPadHour",
                "clockAmPm", "clockDate", "clockDay", "clockDot", "clockDayOnly", "clockCase",
                "dateOrder", "clockDivider"],
        weather: ["weatherSymbol", "weatherNumber", "weatherIcon", "weatherCase"],
        workspaces: ["wsStyle", "wsText", "wsTextScale", "wsDot", "wsGap",
                     "tasksScale", "tasksGap", "tasksColor"],
        media: ["mediaStyle", "mediaIcon", "mediaScroll", "mediaMusicOnly", "mediaMaxW", "mediaVizWidth",
                "mediaVizBars", "mediaVizDot", "mediaVizHeight", "mediaVizSens",
                "mediaVizRound", "mediaVizFade"],
        tray: ["trayArrowScale"],
        stats: ["statsRing", "statsNumbers", "statsIcons", "statsPercent", "statsBorder",
                "statsScale", "statsRadius", "statsGap", "statsWarn", "tempWarn"],
        battvol: ["batRing", "batLabel", "batNumber", "batPercent", "batScale", "batLowPct",
                  "volRing", "volLabel", "volNumber", "volPercent", "volScale", "volStep", "volMax"],
        light: ["lightIcons", "brightRing", "nightRing", "brightStep", "nightStep"],
        nudge: ["posTop", "posBottom", "posLeft", "posRight"],
        hover: ["hoverFx"],
        tooltips: ["tooltips", "tooltipHints", "tooltipBorder", "tipDelay", "tooltipScale"],
        actions: ["clockPrimary", "clockSecondary", "clockTertiary",
                  "settingsPrimary", "settingsSecondary", "settingsTertiary"]
    })

    function resetSection(key) {
        const o = Object.assign({}, s)
        for (const k of (sectionKeys[key] || [])) delete o[k]
        s = o
        saveTimer.restart()
    }

    readonly property bool modified: Object.keys(defaults).some(k => val(k) !== defaults[k])
    readonly property bool vertical: val("position") === "left" || val("position") === "right"
    readonly property bool strip: val("style") === "strip"

    // ---- module enable / disable (mirrors the logic in Bar.qml) ----
    // The old combined "stats" module is migrated to "cpu" + "ram".
    function csv(str) {
        if (str === "") return []
        const out = []
        for (const x of str.split(","))
            x === "stats" ? out.push("cpu", "ram")
          : x === "temp"  ? out.push("cputemp", "gputemp")
          : out.push(x)
        return out
    }

    function isOn(id) { return csv(val("hidden")).indexOf(id) < 0 }
    function setOn(id, on) {
        const h = csv(val("hidden")).filter(x => x !== id)
        if (!on) h.push(id)
        set("hidden", h.join(","))
    }

    // any of the CPU / RAM / GPU / TEMPS badges is shown
    readonly property bool statsOn: isOn("cpu") || isOn("ram") || isOn("gpu") || isOn("cputemp") || isOn("gputemp")

    // ------------------------------------------------------------------
    // Persistence
    // ------------------------------------------------------------------

    FileView {
        id: settingsFile
        path: page.stateDir + "/bar-state.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: if (!page.selfWrite) page.loadSettings()
    }

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
    }

    function loadSettings() {
        try {
            const j = JSON.parse(settingsFile.text())
            const o = {}
            for (const k in defaults)
                if (j[k] !== undefined && typeof j[k] === typeof defaults[k]) o[k] = j[k]
            s = o
        } catch (error) {}
    }

    Timer {
        id: saveTimer
        interval: 150
        onTriggered: {
            page.selfWrite = true
            selfTimer.restart()
            try {
                settingsFile.setText(JSON.stringify(Object.assign({}, page.defaults, page.s), null, 2))
            } catch (error) {}
        }
    }

    // ignore the file-change echo of our own write
    Timer { id: selfTimer; interval: 600; onTriggered: page.selfWrite = false }
    // ------------------------------------------------------------------
    // Quick jump (section chips at the top of the page)
    // ------------------------------------------------------------------

    NumberAnimation {
        id: jumpAnim
        target: flick
        property: "contentY"
        duration: 220
        easing.type: Easing.OutCubic
    }

    function jumpTo(item) {
        if (!item) return
        jumpAnim.stop()
        jumpAnim.from = flick.contentY
        jumpAnim.to = Math.max(0, Math.min(item.y, flick.contentHeight - flick.height))
        jumpAnim.start()
    }

    // ------------------------------------------------------------------
    // Reusable inline components
    //
    // Controls size themselves from their parent: inside a `Cols` grid they
    // take one cell (parent.cellWidth), anywhere else they take the full width.
    // ------------------------------------------------------------------

    // ---- shared kit (SettingsKit.qml) ----
    SettingsKit.FoldState { id: foldState; file: "bar-page-ui.json" }
    // Settings.qml calls these on the page when you jump to a header from the search
    function isCollapsed(k) { return foldState.isCollapsed(k) }
    function toggleSection(k) { foldState.toggle(k) }

    component PageScroll: SettingsKit.PageScroll {
        marginLeft: page.marginLeft; marginTop: page.marginTop
        marginBottom: page.marginBottom; sideMargin: page.sideMargin
    }
    component Section: SettingsKit.Section { host: page }
    component SectionHeader: SettingsKit.SectionHeader { host: page }
    component SubHeader: SettingsKit.SubHeader { host: page }
    component Card: SettingsKit.Card {}
    component FoldBody: SettingsKit.FoldBody {}
    component Cols: SettingsKit.Cols {}
    component SectionTitle: SettingsKit.SectionTitle {}
    component GroupLabel: SettingsKit.GroupLabel {}
    component Note: SettingsKit.Note {}
    component Divider: SettingsKit.Divider {}
    component SmallButton: SettingsKit.SmallButton {}
    component ToggleRow: SettingsKit.ToggleRow {}
    component BarChoice: SettingsKit.BarChoice {}
    component CycleChoice: SettingsKit.CycleChoice {}
    component InputField: SettingsKit.InputField {}

    component BarSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }
    signal closeRequested()

    // ------------------------------------------------------------------
    // UI
    //
    // Sections, most used first:
    //   Bar (layout + look) · Modules · Clock · Workspaces & Open apps
    //   System stats · Battery & Volume · Tooltips · Click actions
    // Options that belong to a module are dimmed while that module is off.
    // ------------------------------------------------------------------

    PageScroll {
        id: flick
        title: "BAR"
        titleContent: SmallButton {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 110; height: 22
            label: "RESET ALL"
            buttonEnabled: page.modified
            onClicked: page.resetAll()
        }

            // ---------------- LAYOUT + APPEARANCE ----------------
            // Where the bar sits, how big it is, and how it looks.
            Section {
                id: secBar
                title: "LAYOUT & APPEARANCE"; key: "bar"
                actionLabel: "RESET"; onAction: page.resetSection("bar")

                Card {
                    BarChoice {
                        label: "MOVE WHOLE BAR TO"
                        options: page.positions
                        current: page.val("position")
                        onPicked: v => Quickshell.execDetached(["qs", "ipc", "call", "bar", "setPosition", v])
                    }
                    BarChoice {
                        label: "STYLE"
                        options: page.styles
                        current: page.val("style")
                        onPicked: v => page.set("style", v)
                    }
                    Cols {
                        cols: 1
                        ToggleRow {
                            label: "AUTO FIT SPACING"; checked: page.val("autoFit")
                            onToggled: v => page.set("autoFit", v)
                        }
                    }

                    // ---- STRIP OPTIONS (foldable, only in STRIP style) ----
                    Divider { visible: page.strip }
                    SubHeader { title: "STRIP OPTIONS"; key: "stripOpts"; visible: page.strip }

                    FoldBody {
                        open: page.strip && !page.isCollapsed("stripOpts")

                        BarChoice {
                            label: "STRIP DIVIDE"
                            options: ["none", "sections", "wings"]
                            labels: ({ none: "ONE PIECE", sections: "SECTIONS", wings: "WINGS" })
                            maxCols: 3
                            current: page.val("stripDivide")
                            onPicked: v => page.set("stripDivide", v)
                        }
                        BarChoice {
                            label: "STRIP CORNERS"
                            options: ["square", "round", "tab", "angle"]
                            labels: ({ square: "SQUARE", round: "ROUNDED", tab: "TAB FLARE", angle: "ANGLED" })
                            maxCols: 4
                            current: page.val("stripCorner")
                            onPicked: v => page.set("stripCorner", v)
                        }
                        Cols {
                            cols: 1
                            ToggleRow {
                                label: "SCREEN FRAME"; checked: page.val("stripFrame")
                                enabled: page.val("stripDivide") !== "none"
                                onToggled: v => page.set("stripFrame", v)
                            }
                        }
                        Cols {
                            BarSlider {
                                label: "SECTION PADDING"
                                from: 0; to: 60; step: 1; unit: " px"
                                value: page.val("stripPad")
                                defaultValue: page.defaults.stripPad
                                onMoved: v => page.set("stripPad", v)
                            }
                            BarSlider {
                                label: "STRIP CORNER RADIUS"
                                visible: page.val("stripCorner") !== "square"
                                from: 0; to: 40; step: 1; unit: " px"
                                value: page.val("stripRadius")
                                defaultValue: page.defaults.stripRadius
                                onMoved: v => page.set("stripRadius", v)
                            }
                            BarSlider {
                                label: "STRIP ANGLE"
                                visible: page.val("stripCorner") === "angle"
                                from: 10; to: 60; step: 1; unit: "°"
                                value: page.val("stripAngle")
                                defaultValue: page.defaults.stripAngle
                                onMoved: v => page.set("stripAngle", v)
                            }
                            BarSlider {
                                label: "STRIP FLARE SIZE"
                                visible: page.val("stripCorner") === "tab"
                                from: 0; to: 40; step: 1; unit: " px"
                                value: page.val("stripFlare")
                                defaultValue: page.defaults.stripFlare
                                onMoved: v => page.set("stripFlare", v)
                            }
                            BarSlider {
                                label: "FRAME CORNER RADIUS"
                                visible: page.val("stripFrame")
                                from: 0; to: 20; step: 1; unit: " px"
                                value: page.val("frameRadius")
                                defaultValue: page.defaults.frameRadius
                                onMoved: v => page.set("frameRadius", v)
                            }
                            BarSlider {
                                label: "FRAME MARGIN"
                                visible: page.val("stripFrame")
                                from: 0; to: 20; step: 1; unit: " px"
                                value: page.val("frameMargin")
                                defaultValue: page.defaults.frameMargin
                                onMoved: v => page.set("frameMargin", v)
                            }
                        }
                    }

                    Divider {}
                    GroupLabel { text: "MAIN SETTINGS" }

                    Cols {
                        BarSlider {
                            label: "BAR SCALE"
                            from: 0.8; to: 1.1; step: 0.1; unit: "×"; decimals: 2
                            value: page.val("barScale")
                            defaultValue: page.defaults.barScale
                            onMoved: v => page.set("barScale", v)
                        }
                        BarSlider {
                            label: "BG OPACITY"
                            enabled: !page.val("syncOpacity")
                            from: 0; to: 1; step: 0.05; unit: "%"; displayScale: 100
                            value: page.val("bgOpacity")
                            defaultValue: page.defaults.bgOpacity
                            onMoved: v => page.set("bgOpacity", v)
                        }
                        BarSlider {
                            label: "MODULE PADDING"
                            from: 0; to: 40; step: 1; unit: " px"
                            value: page.val("modPad")
                            defaultValue: page.defaults.modPad
                            onMoved: v => page.set("modPad", v)
                        }
                        BarSlider {
                            label: "ISLAND GAP"
                            enabled: page.val("style") === "islands" && !page.val("autoFit")
                            from: 0; to: 40; step: 1; unit: " px"
                            value: page.val("islandGap")
                            defaultValue: page.defaults.islandGap
                            onMoved: v => page.set("islandGap", v)
                        }
                        BarSlider {
                            label: "CORNER RADIUS"
                            enabled: !page.strip
                            from: 0; to: 40; step: 1; unit: " px"
                            value: page.val("radius")
                            defaultValue: page.defaults.radius
                            onMoved: v => page.set("radius", v)
                        }
                        BarSlider {
                            label: "THICKNESS"
                            from: 16; to: 40; step: 2; unit: " px"
                            value: page.val("thickness")
                            defaultValue: page.defaults.thickness
                            onMoved: v => page.set("thickness", v)
                        }
                        BarSlider {
                            label: "H-BAR END INSET"
                            from: -20; to: 600; step: 1; unit: " px"
                            value: page.val("insetH")
                            defaultValue: page.defaults.insetH
                            onMoved: v => page.set("insetH", v)
                        }
                        BarSlider {
                            label: "V-BAR END INSET"
                            from: -20; to: 600; step: 1; unit: " px"
                            value: page.val("insetV")
                            defaultValue: page.defaults.insetV
                            onMoved: v => page.set("insetV", v)
                        }
                        BarSlider {
                            label: "EDGE MARGIN"
                            enabled: !page.strip && !page.val("autoFit")
                            from: 0; to: 16; step: 1; unit: " px"
                            value: page.val("margin")
                            defaultValue: page.defaults.margin
                            onMoved: v => page.set("margin", v)
                        }
                        BarSlider {
                            label: "TEXT SCALE"
                            from: 0.8; to: 1.1; step: 0.1; unit: "×"; decimals: 2
                            value: page.val("scale")
                            defaultValue: page.defaults.scale
                            onMoved: v => page.set("scale", v)
                        }
                        BarSlider {
                            label: "BORDER OPACITY"
                            enabled: page.val("border")
                            from: 0; to: 1; step: 0.05; unit: "%"; displayScale: 100
                            value: page.val("borderOpacity")
                            defaultValue: page.defaults.borderOpacity
                            onMoved: v => page.set("borderOpacity", v)
                        }
                        BarSlider {
                            label: "BORDER WIDTH"
                            enabled: page.val("border")
                            from: 0.5; to: 4; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("borderWidth")
                            defaultValue: page.defaults.borderWidth
                            onMoved: v => page.set("borderWidth", v)
                        }
                    }

                    Divider {}

                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "BORDER"; checked: page.val("border")
                            onToggled: v => page.set("border", v)
                        }

                        ToggleRow {
                            label: "ALL MONITORS"; checked: page.val("allScreens")
                            onToggled: v => page.set("allScreens", v)
                        }
                        ToggleRow {
                            label: "DRAG MODULES"; checked: page.val("dragModules")
                            onToggled: v => page.set("dragModules", v)
                        }
                        ToggleRow {
                            label: "SYNC BG OPACITY"; checked: page.val("syncOpacity")
                            onToggled: v => page.set("syncOpacity", v)
                        }
                    }
                    Divider {}
                    GroupLabel { text: "RESERVE SPACE" }
                    Cols {
                        cols: 4
                        Repeater {
                            model: page.positions
                            delegate: ToggleRow {
                                required property string modelData
                                label: modelData.toUpperCase()
                                checked: page.val("noReserve").split(",").indexOf(modelData) < 0
                                onToggled: v => {
                                    const l = page.val("noReserve").split(",").filter(x => x && x !== modelData)
                                    if (!v) l.push(modelData)
                                    page.set("noReserve", l.join(","))
                                }
                            }
                        }
                    }
                }
            }

            // --------------- MODULES ----------------
            // One compact on/off button per module, four per row.
            // Highlighted = shown on the bar. Reorder by dragging modules on the bar.
            Section {
                title: "MODULES"; key: "modules"
                actionLabel: "RESET"; onAction: page.resetSection("modules")

                Card {
                    Grid {
                        id: modGrid
                        width: parent.width
                        columns: 4
                        spacing: 6

                        Repeater {
                            model: page.moduleDefs
                            delegate: SmallButton {
                                required property var modelData
                                width: Math.floor((modGrid.width - modGrid.spacing * 3) / 4)
                                label: modelData.l
                                current: page.isOn(modelData.id) || !!modelData.fixed
                                buttonEnabled: !modelData.fixed
                                onClicked: page.setOn(modelData.id, !page.isOn(modelData.id))
                            }
                        }
                    }
                }
            }
            // ---------------- TIME & TEMPERATURE (bar, panel, lock screen) ----------------
            Section {
                id: secUnits
                title: "TIME & TEMPERATURE"; key: "units"
                Card {
                    BarChoice {
                        label: "CLOCK FORMAT"
                        options: ["12", "24"]
                        labels: ({ "12": "12-HOUR", "24": "24-HOUR" })
                        maxCols: 2
                        current: page.val("clock24") ? "24" : "12"
                        onPicked: v => page.set("clock24", v === "24")
                    }
                    BarChoice {
                        label: "TEMPERATURE"
                        options: ["c", "f"]
                        labels: ({ c: "°C", f: "°F" })
                        maxCols: 2
                        current: page.val("weatherF") ? "f" : "c"
                        onPicked: v => page.set("weatherF", v === "f")
                    }
                }
            }
            // ---------------- CLOCK ----------------
            // Calendar / side panel appearance is configured inside SidePanel settings.
            Section {
                id: secClock
                title: "CLOCK"; key: "clock"
                actionLabel: "RESET"; onAction: page.resetSection("clock")

                Card {
                    enabled: page.isOn("clock")

                    Cols {
                        cols: 3
                        BarSlider {
                            label: "CLOCK TEXT SCALE"
                            from: 0.6; to: 1.6; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("clockScale")
                            defaultValue: page.defaults.clockScale
                            onMoved: v => page.set("clockScale", v)
                        }
                        ToggleRow {
                            label: "BOLD TIME"; checked: page.val("clockBold")
                            onToggled: v => page.set("clockBold", v)
                        }
                        ToggleRow {
                            label: "BOLD DATE"; checked: page.val("dateBold")
                            enabled: page.val("clockDate")
                            onToggled: v => page.set("dateBold", v)
                        }
                        ToggleRow {
                            label: "SECONDS"; checked: page.val("clockSeconds")
                            onToggled: v => page.set("clockSeconds", v)
                        }
                        ToggleRow {
                            label: "LEADING 0"; checked: page.val("clockPadHour")
                            onToggled: v => page.set("clockPadHour", v)
                        }
                        ToggleRow {
                            label: "AM/PM"; checked: page.val("clockAmPm")
                            enabled: !page.val("clock24")
                            onToggled: v => page.set("clockAmPm", v)
                        }
                        ToggleRow {
                            label: "SHOW DATE"; checked: page.val("clockDate")
                            onToggled: v => page.set("clockDate", v)
                        }
                        ToggleRow {
                            label: "WEEKDAY"; checked: page.val("clockDay")
                            enabled: page.val("clockDate")
                            onToggled: v => page.set("clockDay", v)
                        }
                        ToggleRow {
                            label: "DIVIDER"; checked: page.val("clockDot")
                            enabled: page.val("clockDate")
                            onToggled: v => page.set("clockDot", v)
                        }
                        ToggleRow {
                            label: "DAY NUMBER ONLY"; checked: page.val("clockDayOnly")
                            enabled: page.val("clockDate")
                            onToggled: v => page.set("clockDayOnly", v)
                        }
                    }

                    Divider {}

                    Cols {
                        CycleChoice {
                            label: "DAY & AM/PM CASE"
                            // only matters while the weekday or the AM/PM suffix is visible
                            enabled: (page.val("clockDate") && page.val("clockDay")) || (!page.val("clock24") && page.val("clockAmPm"))
                            options: page.caseOptions; labels: page.caseLabels
                            current: page.val("clockCase")
                            onPicked: v => page.set("clockCase", v)
                        }
                        CycleChoice {
                            label: "DATE ORDER"
                            enabled: page.val("clockDate") && !page.val("clockDayOnly")
                            options: page.dateOrderOptions; labels: page.dateOrderLabels
                            current: page.val("dateOrder")
                            onPicked: v => page.set("dateOrder", v)
                        }
                        CycleChoice {
                            label: "DIVIDER"
                            enabled: page.val("clockDate") && page.val("clockDot")
                            options: page.dividerOptions; labels: page.dividerLabels
                            current: page.val("clockDivider")
                            onPicked: v => page.set("clockDivider", v)
                        }
                    }
                }
            }
            // ---------------- WEATHER ----------------
            Section {
                id: secWeather
                title: "WEATHER"; key: "weather"
                actionLabel: "RESET"; onAction: page.resetSection("weather")

                Card {
                    enabled: page.isOn("weather")

                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "° SYMBOL"; checked: page.val("weatherSymbol")
                            enabled: page.val("weatherNumber")
                            onToggled: v => page.set("weatherSymbol", v)
                        }
                        ToggleRow {
                            label: "NUMBER"; checked: page.val("weatherNumber")
                            onToggled: v => page.set("weatherNumber", v)
                        }
                    }
                    Cols {
                        CycleChoice {
                            label: "CONDITION DISPLAY"
                            options: ["text", "icon"]
                            labels: ({
                                text: page.val("weatherCase") === "upper" ? "OVERCAST"
                                    : page.val("weatherCase") === "lower" ? "overcast" : "Overcast",
                                icon: "\uDB81\uDD90"
                            })
                            valueFont: page.val("weatherIcon") ? Theme.iconFont : Theme.fontFamily
                            current: page.val("weatherIcon") ? "icon" : "text"
                            onPicked: v => page.set("weatherIcon", v === "icon")
                        }
                        CycleChoice {
                            label: "CONDITION TEXT CASE"
                            enabled: !page.val("weatherIcon")
                            options: ["upper", "normal", "lower"]
                            labels: ({ upper: "OVERCAST", normal: "Overcast", lower: "overcast" })
                            current: page.val("weatherCase")
                            onPicked: v => page.set("weatherCase", v)
                        }
                    }
                }
            }
            // ---------------- WORKSPACES + OPEN APPS ----------------
            Section {
                id: secWorkspaces
                title: "WORKSPACES & OPEN APPS"; key: "workspaces"
                actionLabel: "RESET"; onAction: page.resetSection("workspaces")

                Card {
                    Column {
                        width: parent.width; spacing: 6
                        enabled: page.isOn("ws")
                        opacity: enabled ? 1.0 : 0.45

                        GroupLabel { text: page.isOn("ws") ? "WORKSPACES" : "WORKSPACES  (turn the module on in MODULES)" }
                        Cols {
                            verticalItemAlignment: Grid.AlignBottom
                            CycleChoice {
                                label: "STYLE"
                                options: ["dots", "numbers", "minimal"]
                                labels: ({ dots: "DOTS", numbers: "BUBBLES", minimal: "MINIMAL" })
                                current: page.val("wsStyle")
                                onPicked: v => page.set("wsStyle", v)
                            }
                            ToggleRow {
                                label: "SHOW NUMBER"
                                checked: page.val("wsText")
                                onToggled: v => page.set("wsText", v)
                            }
                            BarSlider {
                                label: "TEXT SCALE"
                                enabled: page.val("wsText")
                                from: 0.5; to: 2.0; step: 0.05; unit: "×"; decimals: 2
                                value: page.val("wsTextScale")
                                defaultValue: page.defaults.wsTextScale
                                onMoved: v => page.set("wsTextScale", v)
                            }
                            BarSlider {
                                label: "DOT SIZE"
                                from: 6; to: 30; step: 1; unit: " px"
                                value: page.val("wsDot")
                                defaultValue: page.defaults.wsDot
                                onMoved: v => page.set("wsDot", v)
                            }
                            BarSlider {
                                label: "DOT SPACING"
                                from: 0; to: 20; step: 1; unit: " px"
                                value: page.val("wsGap")
                                defaultValue: page.defaults.wsGap
                                onMoved: v => page.set("wsGap", v)
                            }
                        }
                    }

                    Divider {}

                    Column {
                        width: parent.width; spacing: 6
                        enabled: page.isOn("tasks")
                        opacity: enabled ? 1.0 : 0.45

                        GroupLabel { text: page.isOn("tasks") ? "OPEN APPS" : "OPEN APPS  (turn the module on in MODULES)" }
                        Cols {
                            BarSlider {
                                label: "ICON SCALE"
                                from: 0.5; to: 1.5; step: 0.05; unit: "×"; decimals: 2
                                value: page.val("tasksScale")
                                defaultValue: page.defaults.tasksScale
                                onMoved: v => page.set("tasksScale", v)
                            }
                            BarSlider {
                                label: "ICON SPACING"
                                from: 0; to: 16; step: 1; unit: " px"
                                value: page.val("tasksGap")
                                defaultValue: page.defaults.tasksGap
                                onMoved: v => page.set("tasksGap", v)
                            }
                            CycleChoice {
                                label: "ICON COLOR"
                                options: ["normal", "accent"]
                                current: page.val("tasksColor")
                                onPicked: v => page.set("tasksColor", v)
                            }
                        }
                    }
                }
            }
            // ---------------- MEDIA ----------------
            Section {
                id: secMedia
                title: "MEDIA"; key: "media"
                actionLabel: "RESET"; onAction: page.resetSection("media")

                Card {
                    enabled: page.isOn("media")

                    Cols {
                        CycleChoice {
                            label: "STYLE"
                            options: ["text", "minimal"]
                            labels: ({ text: "TEXT", minimal: "VISUALIZER" })
                            current: page.val("mediaStyle")
                            onPicked: v => page.set("mediaStyle", v)
                        }
                        CycleChoice {
                            label: "ICON"
                            enabled: page.val("mediaStyle") === "text"
                            options: ["state", "music", "none"]
                            labels: ({ state: "PLAY / PAUSE", music: "MUSIC NOTE", none: "HIDDEN" })
                            current: page.val("mediaIcon")
                            onPicked: v => page.set("mediaIcon", v)
                        }
                        ToggleRow {
                            label: "MARQUEE EFFECT ON/OFF"; checked: page.val("mediaScroll")
                            enabled: page.val("mediaStyle") === "text"
                            onToggled: v => page.set("mediaScroll", v)
                        }
                        ToggleRow {
                            label: "MUSIC ONLY"; checked: page.val("mediaMusicOnly")
                            onToggled: v => page.set("mediaMusicOnly", v)
                        }
                        BarSlider {
                            label: "MAX WIDTH"
                            enabled: page.val("mediaStyle") === "text"
                            from: 60; to: 400; step: 10; unit: " px"
                            value: page.val("mediaMaxW")
                            defaultValue: page.defaults.mediaMaxW
                            onMoved: v => page.set("mediaMaxW", v)
                        }
                    }

                    Divider {}
                    GroupLabel { text: "VISUALIZER" }
                    Cols {
                        enabled: page.val("mediaStyle") === "minimal"
                        BarSlider {
                            label: "WIDTH"
                            from: 20; to: 400; step: 2; unit: " px"
                            value: page.val("mediaVizWidth")
                            defaultValue: page.defaults.mediaVizWidth
                            onMoved: v => page.set("mediaVizWidth", v)
                        }
                        BarSlider {
                            label: "BARS"
                            from: 4; to: 32; step: 1; unit: ""
                            value: page.val("mediaVizBars")
                            defaultValue: page.defaults.mediaVizBars
                            onMoved: v => page.set("mediaVizBars", v)
                        }
                        BarSlider {
                            label: "BAR THICKNESS"
                            from: 1; to: 8; step: 1; unit: " px"
                            value: page.val("mediaVizDot")
                            defaultValue: page.defaults.mediaVizDot
                            onMoved: v => page.set("mediaVizDot", v)
                        }
                        BarSlider {
                            label: "MAX HEIGHT"
                            from: 4; to: 40; step: 1; unit: " px"
                            value: page.val("mediaVizHeight")
                            defaultValue: page.defaults.mediaVizHeight
                            onMoved: v => page.set("mediaVizHeight", v)
                        }
                        BarSlider {
                            label: "SENSITIVITY"
                            from: 20; to: 300; step: 10; unit: "%"
                            value: page.val("mediaVizSens")
                            defaultValue: page.defaults.mediaVizSens
                            onMoved: v => page.set("mediaVizSens", v)
                        }
                        ToggleRow {
                            label: "ROUND ENDS"; checked: page.val("mediaVizRound")
                            onToggled: v => page.set("mediaVizRound", v)
                        }
                        ToggleRow {
                            label: "FADE EDGES"; checked: page.val("mediaVizFade")
                            onToggled: v => page.set("mediaVizFade", v)
                        }
                    }
                }
            }
            // ---------------- SYSTEM TRAY ----------------
            Section {
                id: secTray
                title: "SYSTEM TRAY"; key: "tray"
                actionLabel: "RESET"; onAction: page.resetSection("tray")

                Card {
                    enabled: page.isOn("tray")

                    Cols {
                        BarSlider {
                            label: "ARROW SIZE"
                            from: 0.6; to: 2.0; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("trayArrowScale")
                            defaultValue: page.defaults.trayArrowScale
                            onMoved: v => page.set("trayArrowScale", v)
                        }
                    }
                }
            }
            // ---------------- SYSTEM STATS ----------------
            // CPU / RAM / GPU / TEMP badges.
            Section {
                id: secStats
                title: "SYSTEM STATS"; key: "stats"
                actionLabel: "RESET"; onAction: page.resetSection("stats")

                Card {
                    enabled: page.statsOn

                    Cols {
                        ToggleRow {
                            label: "RING GAUGE"; checked: page.val("statsRing")
                            onToggled: v => page.set("statsRing", v)
                        }
                        ToggleRow {
                            label: "NUMBERS"; checked: page.val("statsNumbers")
                            onToggled: v => page.set("statsNumbers", v)
                        }
                        ToggleRow {
                            label: "ICONS/LABELS"; checked: page.val("statsIcons")
                            enabled: !page.val("statsRing")
                            onToggled: v => page.set("statsIcons", v)
                        }
                        ToggleRow {
                            label: "% / °C SYMBOLS"; checked: page.val("statsPercent")
                            enabled: page.val("statsNumbers")
                            onToggled: v => page.set("statsPercent", v)
                        }
                        ToggleRow {
                            label: "BADGE BORDER"; checked: page.val("statsBorder")
                            onToggled: v => page.set("statsBorder", v)
                        }
                    }

                    Cols {
                        BarSlider {
                            label: "TEXT SCALE"
                            from: 0.5; to: 2.0; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("statsScale")
                            defaultValue: page.defaults.statsScale
                            onMoved: v => page.set("statsScale", v)
                        }
                        BarSlider {
                            label: "CORNER RADIUS"
                            from: 0; to: 40; step: 1; unit: " px"
                            value: page.val("statsRadius")
                            defaultValue: page.defaults.statsRadius
                            onMoved: v => page.set("statsRadius", v)
                        }
                        BarSlider {
                            label: "SPACING"
                            from: 0; to: 24; step: 1; unit: " px"
                            value: page.val("statsGap")
                            defaultValue: page.defaults.statsGap
                            onMoved: v => page.set("statsGap", v)
                        }
                        BarSlider {
                            label: "HIGH LOAD WARNING"
                            from: 50; to: 100; step: 5; unit: "%"
                            value: page.val("statsWarn")
                            defaultValue: page.defaults.statsWarn
                            onMoved: v => page.set("statsWarn", v)
                        }
                        BarSlider {
                            label: "HIGH TEMP WARNING"
                            from: 50; to: 110; step: 5; unit: " °"
                            value: page.val("tempWarn")
                            defaultValue: page.defaults.tempWarn
                            onMoved: v => page.set("tempWarn", v)
                        }
                    }
                }
            }

            // ---------------- BATTERY & VOLUME (side by side) ----------------
            Section {
                id: secBattVol
                title: "BATTERY & VOLUME"; key: "battvol"
                actionLabel: "RESET"; onAction: page.resetSection("battvol")

                Card {
                    Cols {
                        Column {
                            width: parent.cellWidth ?? parent.width
                            spacing: 6

                            GroupLabel { text: "BATTERY" }
                            ToggleRow {
                                label: "RING GAUGE"; checked: page.val("batRing")
                                enabled: page.isOn("battery")
                                onToggled: v => page.set("batRing", v)
                            }
                            ToggleRow {
                                label: "TEXT LABEL"; checked: page.val("batLabel")
                                enabled: page.isOn("battery") && !page.val("batRing")
                                onToggled: v => page.set("batLabel", v)
                            }
                            ToggleRow {
                                label: "NUMBER"; checked: page.val("batNumber")
                                enabled: page.isOn("battery")
                                onToggled: v => page.set("batNumber", v)
                            }
                            ToggleRow {
                                label: "% SYMBOL"; checked: page.val("batPercent")
                                enabled: page.isOn("battery") && page.val("batNumber")
                                onToggled: v => page.set("batPercent", v)
                            }
                            BarSlider {
                                label: "SIZE"
                                enabled: page.isOn("battery")
                                from: 0.6; to: 1.6; step: 0.05; unit: "×"; decimals: 2
                                value: page.val("batScale")
                                defaultValue: page.defaults.batScale
                                onMoved: v => page.set("batScale", v)
                            }
                            BarSlider {
                                label: "LOW WARNING"
                                enabled: page.isOn("battery")
                                from: 5; to: 50; step: 5; unit: "%"
                                value: page.val("batLowPct")
                                defaultValue: page.defaults.batLowPct
                                onMoved: v => page.set("batLowPct", v)
                            }
                        }

                        Column {
                            width: parent.cellWidth ?? parent.width
                            spacing: 6

                            GroupLabel { text: "VOLUME" }
                            ToggleRow {
                                label: "RING GAUGE"; checked: page.val("volRing")
                                enabled: page.isOn("volume")
                                onToggled: v => page.set("volRing", v)
                            }
                            ToggleRow {
                                label: "TEXT LABEL"; checked: page.val("volLabel")
                                enabled: page.isOn("volume") && !page.val("volRing")
                                onToggled: v => page.set("volLabel", v)
                            }
                            ToggleRow {
                                label: "NUMBER"; checked: page.val("volNumber")
                                enabled: page.isOn("volume")
                                onToggled: v => page.set("volNumber", v)
                            }
                            ToggleRow {
                                label: "% SYMBOL"; checked: page.val("volPercent")
                                enabled: page.isOn("volume") && page.val("volNumber")
                                onToggled: v => page.set("volPercent", v)
                            }
                            BarSlider {
                                label: "SIZE"
                                enabled: page.isOn("volume")
                                from: 0.6; to: 1.6; step: 0.05; unit: "×"; decimals: 2
                                value: page.val("volScale")
                                defaultValue: page.defaults.volScale
                                onMoved: v => page.set("volScale", v)
                            }
                            BarSlider {
                                label: "SCROLL STEP"
                                enabled: page.isOn("volume")
                                from: 1; to: 10; step: 1; unit: "%"
                                value: page.val("volStep")
                                defaultValue: page.defaults.volStep
                                onMoved: v => page.set("volStep", v)
                            }
                            BarSlider {
                                label: "MAX VOLUME"
                                enabled: page.isOn("volume")
                                from: 100; to: 150; step: 5; unit: "%"
                                value: page.val("volMax")
                                defaultValue: page.defaults.volMax
                                onMoved: v => page.set("volMax", v)
                            }
                        }
                    }
                }
            }
            Section {
                id: secLight
                title: "BRIGHTNESS & NIGHT LIGHT"; key: "light"
                actionLabel: "RESET"; onAction: page.resetSection("light")

                Card {
                    BarChoice {
                        label: "ICONS"
                        enabled: page.isOn("bright") || page.isOn("night")
                        options: ["normal", "star"]
                        labels: ({ normal: "SUN / MOON", star: "STARS"})
                        maxCols: 2
                        current: page.val("lightIcons")
                        onPicked: v => page.set("lightIcons", v)
                    }
                    Cols {
                        ToggleRow {
                            label: "BRIGHTNESS RING"; checked: page.val("brightRing")
                            enabled: page.isOn("bright")
                            onToggled: v => page.set("brightRing", v)    
                        }
                        ToggleRow {
                            label: "NIGHT RING"; checked: page.val("nightRing")
                            enabled: page.isOn("night")
                            onToggled: v => page.set("nightRing", v)
                        }
                    }
                    Cols {
                        BarSlider {
                            label: "BRIGHTNESS STEP"
                            enabled: page.isOn("bright")
                            from: 1; to: 20; step: 1; unit: "%"
                            value: page.val("brightStep")
                            defaultValue: page.defaults.brightStep
                            onMoved: v => page.set("brightStep", v)
                        }
                        BarSlider {
                            label: "NIGHT STEP"
                            enabled: page.isOn("night")
                            from: 50; to: 500; step: 50; unit: " K"
                            value: page.val("nightStep")
                            defaultValue: page.defaults.nightStep
                            onMoved: v => page.set("nightStep", v)
                        }
                    }
                }
            }
            // ---------------- ICON / TEXT POSITION ----------------
            Section {
                id: secNudge
                title: "ICON POSITION"; key: "nudge"
                actionLabel: "RESET"; onAction: page.resetSection("nudge")

                Card {
                    Note { text: "Moves every icon and label on that bar together, on top of the per-module values in IconTune. Top / bottom bars move up / down (+ is down). Left / right bars move sideways (+ is right)." }

                    Cols {
                        BarSlider {
                            label: "TOP BAR (Y)"
                            from: -10; to: 10; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("posTop")
                            defaultValue: page.defaults.posTop
                            onMoved: v => page.set("posTop", v)
                        }
                        BarSlider {
                            label: "BOTTOM BAR (Y)"
                            from: -10; to: 10; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("posBottom")
                            defaultValue: page.defaults.posBottom
                            onMoved: v => page.set("posBottom", v)
                        }
                        BarSlider {
                            label: "LEFT BAR (X)"
                            from: -10; to: 10; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("posLeft")
                            defaultValue: page.defaults.posLeft
                            onMoved: v => page.set("posLeft", v)
                        }
                        BarSlider {
                            label: "RIGHT BAR (X)"
                            from: -10; to: 10; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("posRight")
                            defaultValue: page.defaults.posRight
                            onMoved: v => page.set("posRight", v)
                        }
                    }
                }
            }
            // ---------------- HOVER ANIMATION ----------------
            Section {
                id: secHover
                title: "HOVER ANIMATION"; key: "hover"
                actionLabel: "RESET"; onAction: page.resetSection("hover")

                Card {
                    BarChoice {
                        label: "EFFECT"
                        options: ["off", "line", "dot"]
                        labels: ({ off: "OFF", line: "LINE", dot: "DOT" })
                        maxCols: 4
                        current: page.val("hoverFx")
                        onPicked: v => page.set("hoverFx", v)
                    }
                    Note { text: "Hover effect on bar modules. LINE: accent line on the inner edge. DOT: small accent dot on the inner edge." }
                }
            }
            // ---------------- TOOLTIPS ----------------
            Section {
                id: secTooltips
                title: "TOOLTIPS"; key: "tooltips"
                actionLabel: "RESET"; onAction: page.resetSection("tooltips")

                Card {
                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "SHOW"; checked: page.val("tooltips")
                            onToggled: v => page.set("tooltips", v)
                        }
                        ToggleRow {
                            label: "HINTS"; checked: page.val("tooltipHints")
                            enabled: page.val("tooltips")
                            onToggled: v => page.set("tooltipHints", v)
                        }
                        ToggleRow {
                            label: "BORDER"; checked: page.val("tooltipBorder")
                            enabled: page.val("tooltips")
                            onToggled: v => page.set("tooltipBorder", v)
                        }
                    }

                    Cols {
                        BarSlider {
                            label: "DELAY"
                            enabled: page.val("tooltips")
                            from: 0; to: 1500; step: 50; unit: " ms"
                            value: page.val("tipDelay")
                            defaultValue: page.defaults.tipDelay
                            onMoved: v => page.set("tipDelay", v)
                        }
                        BarSlider {
                            label: "SCALE"
                            enabled: page.val("tooltips")
                            from: 0.7; to: 2.0; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("tooltipScale")
                            defaultValue: page.defaults.tooltipScale
                            onMoved: v => page.set("tooltipScale", v)
                        }
                    }
                }
            }

            // ---------------- CLICK ACTIONS ----------------
            Section {
                id: secActions
                title: "CLICK ACTIONS"; key: "actions"
                actionLabel: "RESET"; onAction: page.resetSection("actions")

                Card {
                    GroupLabel { text: "CLOCK" }
                    Cols {
                        cols: 3
                        enabled: page.isOn("clock")
                        CycleChoice {
                            label: "LEFT"
                            options: page.clockActions; labels: page.actionLabels
                            current: page.val("clockPrimary")
                            onPicked: v => page.set("clockPrimary", v)
                        }
                        CycleChoice {
                            label: "RIGHT"
                            options: page.clockActions; labels: page.actionLabels
                            current: page.val("clockSecondary")
                            onPicked: v => page.set("clockSecondary", v)
                        }
                        CycleChoice {
                            label: "MIDDLE"
                            options: page.clockActions; labels: page.actionLabels
                            current: page.val("clockTertiary")
                            onPicked: v => page.set("clockTertiary", v)
                        }
                    }

                    Divider {}

                    GroupLabel { text: "SETTINGS BUTTON" }
                    Cols {
                        cols: 3
                        enabled: page.isOn("settings")
                        CycleChoice {
                            label: "LEFT"
                            options: page.settingsActions; labels: page.actionLabels
                            current: page.val("settingsPrimary")
                            onPicked: v => page.set("settingsPrimary", v)
                        }
                        CycleChoice {
                            label: "RIGHT"
                            options: page.settingsActions; labels: page.actionLabels
                            current: page.val("settingsSecondary")
                            onPicked: v => page.set("settingsSecondary", v)
                        }
                        CycleChoice {
                            label: "MIDDLE"
                            options: page.settingsActions; labels: page.actionLabels
                            current: page.val("settingsTertiary")
                            onPicked: v => page.set("settingsTertiary", v)
                        }
                    }
                }
            }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        loadSettings()
    }
}