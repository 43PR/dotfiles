import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: page

    property real marginLeft: 0
    property real marginRight: 10
    readonly property int sideMargin: 20
    property real marginTop: 0
    property real marginBottom: 0
    // Settings.qml listens for this and gives keyboard focus back to the window (so Esc works)
    signal searchFocusReleased()
    signal closeRequested()
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // Launcher config (shared with AppLauncher.qml through state/launcher-state.json)
    // Keep in sync with `defaults` in AppLauncher.qml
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
    readonly property var startModes: ["apps", "clipboard", "opacity", "calc"]
    readonly property var startModeLabels: ({ apps: "APPS", clipboard: "CLIPBOARD", opacity: "OPACITY", calc: "CALC" })
    readonly property var matchModes: ["prefix", "words", "contains", "fuzzy"]
    readonly property var matchLabels: ({ prefix: "PREFIX", words: "WORD START", contains: "CONTAINS", fuzzy: "FUZZY" })
    readonly property var sortModes: ["recent", "frequent", "alpha", "none"]
    readonly property var iconColorModes: ["original", "accent"]
    readonly property var iconColorLabels: ({ original: "ORIGINAL", accent: "ACCENT" })
    readonly property var sortLabels: ({ recent: "LATEST OPENED", frequent: "MOST OPENED", alpha: "A-Z", none: "DESKTOP ORDER" })
    readonly property var roundModes: ["round", "floor", "ceil", "trunc"]
    readonly property var roundLabels: ({ round: "NEAREST", floor: "DOWN", ceil: "UP", trunc: "TOWARD ZERO" })

    // values changed from their defaults (reassigned on every change so bindings update)
    property var s: ({})
    property bool selfWrite: false
    property bool ready: false
    property bool wipe: false

    function val(k) { return s[k] !== undefined ? s[k] : defaults[k] }
    function set(k, v) {
        const o = {}
        o[k] = v
        setMany(o)
    }
    function setMany(o) {
        if (!ready) return
        s = Object.assign({}, s, o)
        saveTimer.restart()
    }
    function resetAll() {
        s = ({})
        wipe = true
        saveTimer.restart()
    }

    readonly property bool modified: Object.keys(defaults).some(k => val(k) !== defaults[k])

    // ------------------------------------------------------------------
    // Persistence
    // ------------------------------------------------------------------

    FileView {
        id: settingsFile
        path: page.stateDir + "/launcher-state.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: if (!page.selfWrite) page.loadSettings()
        onLoadFailed: page.ready = true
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
            ready = true
        } catch (error) {}
    }

    Timer {
        id: saveTimer
        interval: 150
        onTriggered: {
            page.selfWrite = true
            selfTimer.restart()
            try {
                let base = {}
                try { base = JSON.parse(settingsFile.text()) } catch (e) {}
                const out = page.wipe ? Object.assign({}, page.defaults)
                                      : Object.assign({}, page.defaults, base, page.s)
                page.wipe = false
                settingsFile.setText(JSON.stringify(out, null, 2))
            } catch (error) {}
        }
    }

    // ignore the file-change echo of our own write
    Timer { id: selfTimer; interval: 600; onTriggered: page.selfWrite = false }

    // ---- shared kit (SettingsKit.qml) ----
    SettingsKit.FoldState { id: foldState; file: "launcher-page-ui.json" }
    function isCollapsed(k) { return foldState.isCollapsed(k) }
    function toggleSection(k) { foldState.toggle(k) }

    // ------------------------------------------------------------------
    // Shared kit aliases + page-specific components
    // ------------------------------------------------------------------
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
    component CycleChoice: SettingsKit.CycleChoice {}
    component LChoice: SettingsKit.BarChoice {}     // same control, this page's old name

    component LSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // UI
    PageScroll {
        id: flick
        title: "LAUNCHER"

        titleContent: SmallButton {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 110; height: 22
            label: "RESET ALL"
            buttonEnabled: page.modified
            onClicked: page.resetAll()
        }

            // ---------------- LAYOUT & APPEARANCE ----------------
            Section {
                id: secLayout
                title: "LAYOUT & APPEARANCE"; key: "layout"

                Card {
                    Cols {
                        LSlider {
                            label: "WIDTH"
                            from: 300; to: 900; step: 10; unit: " px"
                            value: page.val("width")
                            defaultValue: page.defaults["width"]
                            onMoved: v => page.set("width", v)
                        }
                        LSlider {
                            label: "VISIBLE ROWS (IDLE)"
                            from: 0; to: 12; step: 1; unit: ""
                            value: page.val("lines")
                            defaultValue: page.defaults["lines"]
                            onMoved: v => page.set("lines", v)
                        }
                        LSlider {
                            label: "VISIBLE ROWS (TYPING)"
                            from: 0; to: 12; step: 1; unit: ""
                            value: page.val("typingLines")
                            defaultValue: page.defaults["typingLines"]
                            onMoved: v => page.set("typingLines", v)
                        }
                        LSlider {
                            label: "ROW HEIGHT"
                            from: 28; to: 72; step: 2; unit: " px"
                            value: page.val("itemH")
                            defaultValue: page.defaults["itemH"]
                            onMoved: v => page.set("itemH", v)
                        }
                        LSlider {
                            label: "INPUT HEIGHT"
                            from: 26; to: 60; step: 2; unit: " px"
                            value: page.val("inputH")
                            defaultValue: page.defaults["inputH"]
                            onMoved: v => page.set("inputH", v)
                        }
                        LSlider {
                            label: "ICON SIZE"
                            enabled: page.val("showIcons")
                            from: 16; to: 56; step: 2; unit: " px"
                            value: page.val("iconSize")
                            defaultValue: page.defaults["iconSize"]
                            onMoved: v => page.set("iconSize", v)
                        }
                        LSlider {
                            label: "CORNER RADIUS"
                            from: 0; to: 30; step: 1; unit: " px"
                            value: page.val("radius")
                            defaultValue: page.defaults["radius"]
                            onMoved: v => page.set("radius", v)
                        }
                        LSlider {
                            label: "SCALE"
                            from: 0.8; to: 1.4; step: 0.05; unit: "×"; decimals: 2
                            value: page.val("scale")
                            defaultValue: page.defaults["scale"]
                            onMoved: v => page.set("scale", v)
                        }
                        LSlider {
                            label: "BORDER WIDTH"
                            from: 0; to: 4; step: 0.5; unit: " px"; decimals: 1
                            value: page.val("borderWidth")
                            defaultValue: page.defaults["borderWidth"]
                            onMoved: v => page.set("borderWidth", v)
                        }
                        LSlider {
                            label: "INPUT BACKGROUND OPACITY"
                            from: 0; to: 0.5; step: 0.02; unit: "%"; displayScale: 100
                            value: page.val("inputAlpha")
                            defaultValue: page.defaults["inputAlpha"]
                            onMoved: v => page.set("inputAlpha", v)
                        }
                    }

                    Divider {}

                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "ICONS"; checked: page.val("showIcons")
                            onToggled: v => page.set("showIcons", v)
                        }
                        ToggleRow {
                            label: "MODE TABS"; checked: page.val("showTabs")
                            onToggled: v => page.set("showTabs", v)
                        }
                        ToggleRow {
                            label: "SYNC BG OPACITY"; checked: page.val("syncOpacity")
                            onToggled: v => page.set("syncOpacity", v)
                        }
                        ToggleRow {
                            label: "CENTER INPUT"; checked: page.val("centerInput")
                            onToggled: v => page.set("centerInput", v)
                        }
                        ToggleRow {
                            label: "ANIMATION"; checked: page.val("animate")
                            onToggled: v => page.set("animate", v)
                        }
                        CycleChoice {
                            label: "ICON COLOR"
                            options: page.iconColorModes; labels: page.iconColorLabels
                            current: page.val("iconColor")
                            onPicked: v => page.set("iconColor", v)
                        }
                    }

                    Divider { visible: page.val("showTabs") }
                    GroupLabel { text: "TAB CONTENTS"; visible: page.val("showTabs") }

                    Cols {
                        cols: 3
                        visible: page.val("showTabs")
                        ToggleRow {
                            label: "TAB ICON"; checked: page.val("tabIcons")
                            onToggled: v => page.set("tabIcons", v)
                        }
                        ToggleRow {
                            label: "TAB TEXT"; checked: page.val("tabText")
                            onToggled: v => page.set("tabText", v)
                        }
                        ToggleRow {
                            label: "TAB NUMBER"; checked: page.val("tabCount")
                            onToggled: v => page.set("tabCount", v)
                        }
                    }
                }
            }

            // ---------------- BEHAVIOR ----------------
            Section {
                id: secBehavior
                title: "BEHAVIOR"; key: "behavior" 

                Card {
                    LChoice {
                        label: "OPENS IN (WHEN NO MODE IS GIVEN)"
                        options: page.startModes; labels: page.startModeLabels
                        maxCols: 4
                        current: page.val("startMode")
                        onPicked: v => page.set("startMode", v)
                    }
                    Cols {
                        cols: 2
                        ToggleRow {
                            label: "HOVER SELECTS"; checked: page.val("hoverSelect")
                            onToggled: v => page.set("hoverSelect", v)
                        }
                        ToggleRow {
                            label: "WRAP AROUND"; checked: page.val("wrapNav")
                            onToggled: v => page.set("wrapNav", v)
                        }
                        ToggleRow {
                            label: "DRAGGABLE"; checked: page.val("dragEnabled")
                            onToggled: v => page.set("dragEnabled", v)
                        }
                        SmallButton {
                            width: parent.cellWidth
                            label: "RESET POSITION"
                            buttonEnabled: page.val("offX") !== 0 || page.val("offY") !== 0
                            onClicked: page.setMany({ offX: 0, offY: 0 })
                        }
                    }
                }
            }

            // ---------------- APPS & WINDOWS ----------------
            Section {
                id: secSearch
                title: "APPS & WINDOWS"; key: "search" 

                Card {
                    Cols {
                        CycleChoice {
                            label: "MATCHING"
                            options: page.matchModes; labels: page.matchLabels
                            current: page.val("matching")
                            onPicked: v => page.set("matching", v)
                        }
                        CycleChoice {
                            label: "SORT"
                            options: page.sortModes; labels: page.sortLabels
                            current: page.val("sortMode")
                            onPicked: v => page.set("sortMode", v)
                        }
                        LSlider {
                            label: "COLUMNS"
                            from: 1; to: 3; step: 1; unit: ""
                            value: page.val("appsCols")
                            defaultValue: page.defaults["appsCols"]
                            onMoved: v => page.set("appsCols", v)
                        }
                    }
                    Note { text: "Start a query with > to run it as a shell command." }
                }
            }

            // ---------------- CALCULATOR ----------------
            Section {
                id: secCalc
                title: "CALCULATOR"; key: "calculator" 

                Card {
                    Cols {
                        LSlider {
                            label: "DECIMALS"
                            from: 0; to: 12; step: 1; unit: ""
                            value: page.val("calcDecimals")
                            defaultValue: page.defaults["calcDecimals"]
                            onMoved: v => page.set("calcDecimals", v)
                        }
                        CycleChoice {
                            label: "ROUNDING"
                            options: page.roundModes; labels: page.roundLabels
                            current: page.val("calcRounding")
                            onPicked: v => page.set("calcRounding", v)
                        }
                        ToggleRow {
                            label: "THOUSANDS SEPARATORS"; checked: page.val("calcSeparators")
                            onToggled: v => page.set("calcSeparators", v)
                        }
                        ToggleRow {
                            label: "ANGLES IN DEGREES"; checked: page.val("calcDegrees")
                            onToggled: v => page.set("calcDegrees", v)
                        }
                        ToggleRow {
                            label: "OPEN ON NUMBER"; checked: page.val("calcAuto")
                            onToggled: v => page.set("calcAuto", v)
                        }
                        ToggleRow {
                            label: "CLOSE AFTER COPY"; checked: page.val("calcCloseOnCopy")
                            onToggled: v => page.set("calcCloseOnCopy", v)
                        }
                        LSlider {
                            label: "HISTORY ENTRIES"
                            from: 0; to: 6; step: 1; unit: ""
                            value: page.val("calcHistRows")
                            defaultValue: page.defaults["calcHistRows"]
                            onMoved: v => page.set("calcHistRows", v)
                        }
                    }
                    Note { text: "Trailing zeros are trimmed. The copied value never has separators, only the displayed one does." }
                }
            }

            // ---------------- CLIPBOARD ----------------
            Section {
                id: secClip
                title: "CLIPBOARD"; key: "clipboard" 

                Card {
                    Cols {
                        LSlider {
                            label: "MAX ENTRIES"
                            from: 20; to: 1000; step: 20; unit: ""
                            value: page.val("clipMax")
                            defaultValue: page.defaults["clipMax"]
                            onMoved: v => page.set("clipMax", v)
                        }
                        LSlider {
                            label: "COLUMNS"
                            from: 1; to: 3; step: 1; unit: ""
                            value: page.val("clipCols")
                            defaultValue: page.defaults["clipCols"]
                            onMoved: v => page.set("clipCols", v)
                        }
                    }
                    Note { text: "Needs cliphist + wl-clipboard (run `wl-paste --watch cliphist store` at startup). Del removes the selected entry, Ctrl+Shift+Del wipes the history, right click also removes." }
                }
            }

            // ---------------- OPACITY ----------------
            Section {
                id: secOpacity
                title: "OPACITY"; key: "opacity" 

                Card {
                    Cols {
                        LSlider {
                            label: "LOWEST VALUE"
                            from: 10; to: 50; step: 10; unit: "%"
                            value: page.val("opacityMin")
                            defaultValue: page.defaults["opacityMin"]
                            onMoved: v => page.set("opacityMin", v)
                        }
                        LSlider {
                            label: "STEP"
                            from: 5; to: 25; step: 5; unit: "%"
                            value: page.val("opacityStep")
                            defaultValue: page.defaults["opacityStep"]
                            onMoved: v => page.set("opacityStep", v)
                        }
                        LSlider {
                            label: "COLUMNS"
                            from: 1; to: 3; step: 1; unit: ""
                            value: page.val("opacityCols")
                            defaultValue: page.defaults["opacityCols"]
                            onMoved: v => page.set("opacityCols", v)
                        }
                    }
                    Note { text: "Runs the opacity script with the chosen percentage. Script path: opacityScript in state/launcher-state.json." }
                }
            }

            // ---------------- TIPS ----------------
            Section {
                id: secTips
                title: "TIPS"; key: "tips" 

                Card {
                    GroupLabel { text: "POSITION & SETTINGS" }
                    Note { text: "Tab | Shift+Tab | Drag the launcher by its input bar to move it, double click to re-center. Right click the input bar or any app row to open these settings." }
                    Divider {}     
                    GroupLabel { text: "CLIPBOARD" }
                    Note { text: "Del removes the selected entry, Ctrl+Shift+Del wipes the whole history. Right click on an entry also removes it." }
                    Divider {}
                    GroupLabel { text: "CALCULATOR" }
                    Note { text: "Type a math expression in apps mode. Press Enter (or click it) to copy the result to the clipboard." }
                    Note { text: "Functions: sqrt() sin() cos() tan() log() ln() abs(), constants pi and e. Angles are radians unless ANGLES IN DEGREES is on. Example: sqrt(16)+sin(pi/2)." }
                    Note { text: "Percent: 50% = 0.5, 200*10% = 20. After + or - it is a percentage of the left side: 200+10% = 220, 200-10% = 180. With a number after it, % is modulo: 10%3 = 1." }
                    Note { text: "Units: 10 km to mi, 5 kg in lb, 100 f to c, 2 h to min, 1.5 gb to mb. Covers length, weight, temperature (c f k), time and storage (kb mb gb tb are 1000-based, kib mib gib tib are 1024-based)." }
                    Note { text: "History: pressing Enter on a result saves it. Type = to list saved calculations (=sqrt filters). Enter on one puts it back in the input, Del removes it, Ctrl+Shift+Del wipes all. Use ans in an expression for the last saved result, e.g. ans*2." }           
                }
            }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        loadSettings()
    }
}
