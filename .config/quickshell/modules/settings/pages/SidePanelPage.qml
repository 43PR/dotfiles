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
    property real marginTop: 0
    property real marginBottom: 0
    readonly property int sideMargin: 20
    signal searchFocusReleased()
    signal closeRequested()
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // ------------------------------------------------------------------
    // Side panel config (shared with SidePanel through state/sidepanel-state.json)
    // SidePanel watches that file, so every change here applies instantly.
    // Keep `defaults` / ranges in sync with SidePanel.qml.
    // Runtime values owned by SidePanel (dnd, night, nightTemp, collapsed)
    // are preserved when this page saves.
    // ------------------------------------------------------------------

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
        notifBgZoom:       { min: 50, max: 300, def: 100,  step: 2,   unit: "%" },
        notifBgPosX:       { min: -100, max: 100, def: 0,  step: 1,   unit: "%" },
        notifBgPosY:       { min: -100, max: 100, def: 0,  step: 1,   unit: "%" },
        brightnessStep: { min: 1,    max: 20,   def: 5,    step: 1,   unit: "%" },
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
        syncOpacity: true,
        weekMonday: true,
        clock24: true,
        clockSeconds: false,
        toasts: true,
        soundEnabled: true,
        notifBgEnabled: false,
        scrollSwitch: true,
        showCity: true,
        notifTitleUpper: true,
        quickAutoFit: true,
        calUpper: true,
        showDate: false,
        showTooltips: false
    })
    readonly property var boolKeys: Object.keys(boolDefaults)

    readonly property var accentChoices: [
        { id: "accent",  label: "ACCENT" },
        { id: "accent2", label: "ACCENT 2" },
        { id: "text",    label: "TEXT" }
    ]
    readonly property var accentIds: accentChoices.map(c => c.id)
    readonly property var accentLabels: ({
        accent: "ACCENT", accent2: "ACCENT 2", text: "TEXT"
    })

    readonly property var iconColorIds: ["normal", "accent"]
    readonly property var iconColorLabels: ({ normal: "NORMAL", accent: "ACCENT" })

    readonly property var viewIds: ["last", "calendar", "weather"]
    readonly property var viewLabels: ({ last: "LAST USED", calendar: "CALENDAR", weather: "WEATHER" })

    // quick-action tiles that can be shown / hidden (matches SidePanel.allActions)
    readonly property var allActions: [
        { name: "wifi",   label: "WI-FI" },
        { name: "bt",     label: "BLUETOOTH" },
        { name: "dnd",    label: "DO NOT DISTURB" },
        { name: "game",   label: "GAME MODE" },
        { name: "night",  label: "NIGHT LIGHT" },
        { name: "bright", label: "BRIGHTNESS" }
    ]

    // body section order (matches SidePanel.sectionIds)
    readonly property var sectionIds: ["calendar", "quick", "notifs"]
    readonly property var defaultSectionOrder: ["notifs", "quick", "calendar"]
    readonly property var sectionLabels: ({
        calendar: "CALENDAR",
        quick: "QUICK ACTIONS",
        notifs: "NOTIFICATIONS"
    })
    readonly property var sectionBoolKey: ({
        calendar: "showCalendar",
        quick: "showQuick",
        notifs: "showNotifs"
    })

    readonly property var defaults: {
        const o = {
            accentSource: "accent",
            notifIconColor: "normal",
            panelSide: "auto",
            defaultView: "last",
            notifBgPath: "",
            hidden: ["bright"],         // array of action names
            sectionOrder: defaultSectionOrder.slice()
        }
        for (const k of numKeys) o[k] = numSpec[k].def
        for (const k of boolKeys) o[k] = boolDefaults[k]
        return o
    }

    // values changed from their defaults (reassigned on every change so bindings update)
    property var s: ({})
    property bool selfWrite: false
    // runtime fields from SidePanel that we must not clobber on save
    property var runtime: ({})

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

    // background picture settings that RESET ALL leaves alone
    readonly property var bgKeys: [
        "notifBgEnabled", "notifBgPath", "notifBgOpacity", "notifBgZoom",
        "notifBgFadeTop", "notifBgFadeBottom", "notifBgPosX", "notifBgPosY"
    ]

    function resetAll() {
        const keep = {}
        for (const k of bgKeys)
            if (s[k] !== undefined) keep[k] = s[k]
        s = keep
        // also send popups back to their default position
        runtime = Object.assign({}, runtime, { toastSet: false })
        saveTimer.restart()
    }

    readonly property bool modified: Object.keys(defaults).some(k => {
        if (bgKeys.indexOf(k) >= 0) return false
        const a = val(k), b = defaults[k]
        if (Array.isArray(a) && Array.isArray(b))
            return a.length !== b.length || a.some((x, i) => x !== b[i])
        return a !== b
    })

    function isActionOn(name) {
        const h = val("hidden")
        return !Array.isArray(h) || h.indexOf(name) < 0
    }
    function setActionOn(name, on) {
        let h = Array.isArray(val("hidden")) ? val("hidden").slice() : []
        const i = h.indexOf(name)
        if (on && i >= 0) h.splice(i, 1)
        else if (!on && i < 0) h.push(name)
        set("hidden", h)
    }

    function sectionOrder() {
        const o = val("sectionOrder")
        if (!Array.isArray(o) || o.length === 0) return defaultSectionOrder.slice()
        const next = o.filter(id => sectionIds.indexOf(id) >= 0)
        for (let i = 0; i < sectionIds.length; i++)
            if (next.indexOf(sectionIds[i]) < 0) next.push(sectionIds[i])
        return next
    }
    function moveSection(id, dir) {
        const o = sectionOrder().slice()
        const i = o.indexOf(id)
        const j = i + dir
        if (i < 0 || j < 0 || j >= o.length) return
        const tmp = o[i]; o[i] = o[j]; o[j] = tmp
        set("sectionOrder", o)
    }

    function fmtValue(key, v) { return v + numSpec[key].unit }

    // Accepts a typed/pasted path: trims whitespace and surrounding quotes,
    // turns file:// URLs into plain paths, expands a leading ~.
    function cleanPath(raw) {
        let p = String(raw).trim().replace(/^["']|["']$/g, "")
        if (p.indexOf("file://") === 0) p = decodeURIComponent(p.substring(7))
        if (p === "~" || p.indexOf("~/") === 0) p = Quickshell.env("HOME") + p.substring(1)
        return p
    }
    function pickImage() { if (!pickProc.running) pickProc.running = true }
    function sendTestNotification() {
        Quickshell.execDetached([
            "notify-send", "-a", "Side panel", "-i", "dialog-information",
            "Test notification", "Body message."
        ])
    }
    // ------------------------------------------------------------------
    // Persistence — merge with SidePanel runtime fields
    // ------------------------------------------------------------------

    FileView {
        id: settingsFile
        path: page.stateDir + "/sidepanel-state.json"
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

    // ---- Notification background picture: file chooser (zenity or kdialog, whichever is installed) ----
    Process {
        id: pickProc
        command: ["sh", "-c",
            "if command -v zenity >/dev/null 2>&1; then "
            + "zenity --file-selection --title='Choose background picture' "
            + "--file-filter='Images | *.png *.jpg *.jpeg *.webp *.bmp *.gif' 2>/dev/null; "
            + "elif command -v kdialog >/dev/null 2>&1; then "
            + "kdialog --getopenfilename \"$HOME\" 'image/*' 2>/dev/null; "
            + "else echo 'no file chooser found (install zenity or kdialog), or type the path' >&2; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = page.cleanPath(text)
                if (p !== "") page.setMany({ notifBgPath: p, notifBgEnabled: true })
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[sidepanel] picture chooser:", text.trim())
        }
    }

    function loadSettings() {
        try {
            const j = JSON.parse(settingsFile.text())
            const o = {}
            for (const k of numKeys)
                if (typeof j[k] === "number") o[k] = j[k]
            for (const k of boolKeys)
                if (typeof j[k] === "boolean") o[k] = j[k]
            if (typeof j.accentSource === "string" && accentIds.indexOf(j.accentSource) >= 0)
                o.accentSource = j.accentSource
            if (j.notifIconColor === "normal" || j.notifIconColor === "accent")
                o.notifIconColor = j.notifIconColor
            if (j.panelSide === "auto" || j.panelSide === "left" || j.panelSide === "right")
                o.panelSide = j.panelSide
            if (typeof j.notifBgPath === "string") o.notifBgPath = j.notifBgPath
            if (j.defaultView === "last" || j.defaultView === "calendar" || j.defaultView === "weather")
                o.defaultView = j.defaultView
            if (Array.isArray(j.hidden))
                o.hidden = j.hidden.filter(n => allActions.some(a => a.name === n))
            if (Array.isArray(j.sectionOrder)) {
                const next = j.sectionOrder.filter(id => sectionIds.indexOf(id) >= 0)
                for (let i = 0; i < sectionIds.length; i++)
                    if (next.indexOf(sectionIds[i]) < 0) next.push(sectionIds[i])
                o.sectionOrder = next
            }
            s = o
            // keep runtime-only fields so we can write them back unchanged
            const rt = {}
            if (typeof j.dnd === "boolean") rt.dnd = j.dnd
            if (typeof j.night === "boolean") rt.night = j.night
            if (typeof j.nightTemp === "number") rt.nightTemp = j.nightTemp
            if (Array.isArray(j.collapsed)) rt.collapsed = j.collapsed
            if (typeof j.toastSet === "boolean") rt.toastSet = j.toastSet
            if (typeof j.toastFx === "number") rt.toastFx = j.toastFx
            if (typeof j.toastY === "number") rt.toastY = j.toastY
            runtime = rt
        } catch (error) {}
    }

    Timer {
        id: saveTimer
        interval: 150
        onTriggered: {
            page.selfWrite = true
            selfTimer.restart()
            try {
                const out = Object.assign({}, page.runtime, page.defaults, page.s)
                // SidePanel expects "hidden" as an array of action name strings
                if (!Array.isArray(out.hidden)) out.hidden = []
                settingsFile.setText(JSON.stringify(out, null, 2))
            } catch (error) {}
        }
    }

    // ignore the file-change echo of our own write
    Timer { id: selfTimer; interval: 600; onTriggered: page.selfWrite = false }
    // ---- shared kit (SettingsKit.qml) ----
    SettingsKit.FoldState { id: foldState; file: "sidepanel-page-ui.json" }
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
    component BarChoice: SettingsKit.BarChoice {}
    component CycleChoice: SettingsKit.CycleChoice {}

    component BarSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // one tip per row: short label on the left, description on the right
    component TipRow: Item {
        property string label: ""
        property string text: ""
        width: parent.width
        height: Math.max(tipKey.implicitHeight, tipDesc.implicitHeight)

        Text {
            id: tipKey
            width: 120
            text: parent.label
            color: Theme.text
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall; font.bold: true
        }
        Text {
            id: tipDesc
            x: 130
            width: parent.width - 130
            text: parent.text
            color: Theme.textDim
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall
        }
    }

    component HelpText: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.textDim
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall
    }

    // selectable monospace block, so commands can be copied
    component CodeBlock: Rectangle {
        property alias text: codeEdit.text
        width: parent.width
        height: codeEdit.implicitHeight + 16
        radius: Theme.radius
        color: Theme.alpha(Theme.text, 0.06)
        border.width: 1; border.color: Theme.border

        TextEdit {
            id: codeEdit
            x: 8; y: 8
            width: parent.width - 16
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.WrapAnywhere
            textFormat: TextEdit.PlainText
            color: Theme.text
            selectionColor: Theme.accent
            font.family: "monospace"; font.pixelSize: Theme.textSizeSmall
        }
    }

    // UI
    PageScroll {
        id: flick
        title: "SIDE PANEL"

        titleContent: SmallButton {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 110; height: 22
            label: "RESET ALL"
            buttonEnabled: page.modified
            onClicked: page.resetAll()
        }
            // ---------------- APPEARANCE ----------------
            Section {
                title: "APPEARANCE"; key: "appearance"

                Card {
                    Cols {
                        BarSlider {
                            label: "SCALE"
                            from: page.numSpec.uiScale.min; to: page.numSpec.uiScale.max
                            step: page.numSpec.uiScale.step; unit: page.numSpec.uiScale.unit
                            value: page.val("uiScale")
                            defaultValue: page.defaults["uiScale"]
                            onMoved: v => page.set("uiScale", v)
                        }
                        BarSlider {
                            label: "TEXT SIZE"
                            from: page.numSpec.textSize.min; to: page.numSpec.textSize.max
                            step: page.numSpec.textSize.step; unit: page.numSpec.textSize.unit
                            value: page.val("textSize")
                            defaultValue: page.defaults["textSize"]
                            onMoved: v => page.set("textSize", v)
                        }
                        BarSlider {
                            label: "WIDTH"
                            from: page.numSpec.panelWidth.min; to: page.numSpec.panelWidth.max
                            step: page.numSpec.panelWidth.step; unit: " " + page.numSpec.panelWidth.unit
                            value: page.val("panelWidth")
                            defaultValue: page.defaults["panelWidth"]
                            onMoved: v => page.set("panelWidth", v)
                        }
                        BarSlider {
                            label: "HEIGHT"
                            from: page.numSpec.panelHeight.min; to: page.numSpec.panelHeight.max
                            step: page.numSpec.panelHeight.step; unit: page.numSpec.panelHeight.unit
                            value: page.val("panelHeight")
                            defaultValue: page.defaults["panelHeight"]
                            onMoved: v => page.set("panelHeight", v)
                        }
                        BarSlider {
                            label: "ROUNDNESS"
                            from: page.numSpec.cornerRadius.min; to: page.numSpec.cornerRadius.max
                            step: page.numSpec.cornerRadius.step; unit: " " + page.numSpec.cornerRadius.unit
                            value: page.val("cornerRadius")
                            defaultValue: page.defaults["cornerRadius"]
                            onMoved: v => page.set("cornerRadius", v)
                        }
                        BarSlider {
                            label: "EDGE MARGIN"
                            from: page.numSpec.edgeMargin.min; to: page.numSpec.edgeMargin.max
                            step: page.numSpec.edgeMargin.step; unit: " " + page.numSpec.edgeMargin.unit
                            value: page.val("edgeMargin")
                            defaultValue: page.defaults["edgeMargin"]
                            onMoved: v => page.set("edgeMargin", v)
                        }
                        BarSlider {
                            enabled: !page.val("syncOpacity")
                            label: "BG OPACITY"
                            from: page.numSpec.bgOpacity.min; to: page.numSpec.bgOpacity.max
                            step: page.numSpec.bgOpacity.step; unit: page.numSpec.bgOpacity.unit
                            value: page.val("bgOpacity")
                            defaultValue: page.defaults["bgOpacity"]
                            onMoved: v => page.set("bgOpacity", v)
                        }
                        BarSlider {
                            label: "BORDER WIDTH"
                            from: page.numSpec.borderWidth.min; to: page.numSpec.borderWidth.max
                            step: page.numSpec.borderWidth.step; unit: " " + page.numSpec.borderWidth.unit
                            value: page.val("borderWidth")
                            defaultValue: page.defaults["borderWidth"]
                            onMoved: v => page.set("borderWidth", v)
                        }
                        BarSlider {
                            label: "BORDER OPACITY"
                            enabled: page.val("borderWidth") > 0
                            from: page.numSpec.borderOpacity.min
                            to: page.numSpec.borderOpacity.max
                            step: page.numSpec.borderOpacity.step
                            unit: page.numSpec.borderOpacity.unit
                            value: page.val("borderOpacity")
                            defaultValue: page.defaults["borderOpacity"]
                            onMoved: v => page.set("borderOpacity", v)
                        }
                        BarSlider {
                            label: "TILT STRENGTH"
                            from: page.numSpec.tiltStrength.min; to: page.numSpec.tiltStrength.max
                            step: page.numSpec.tiltStrength.step; unit: page.numSpec.tiltStrength.unit
                            value: page.val("tiltStrength")
                            defaultValue: page.defaults["tiltStrength"]
                            onMoved: v => page.set("tiltStrength", v)
                        }
                        BarSlider {
                            label: "ANIMATION"
                            from: page.numSpec.animMs.min; to: page.numSpec.animMs.max
                            step: page.numSpec.animMs.step; unit: page.numSpec.animMs.unit
                            value: page.val("animMs")
                            defaultValue: page.defaults["animMs"]
                            onMoved: v => page.set("animMs", v)
                        }
                    }

                    Divider {}

                    Cols {
                        ToggleRow {
                            label: "SYNC BG OPACITY"; checked: page.val("syncOpacity")
                            onToggled: v => page.set("syncOpacity", v)
                        }
                        CycleChoice {
                            label: "HIGHLIGHT COLOR"
                            options: page.accentIds
                            labels: page.accentLabels
                            current: page.val("accentSource")
                            onPicked: v => page.set("accentSource", v)
                        }
                        BarChoice {
                            label: "PANEL SIDE"
                            options: ["auto", "left", "right"]
                            maxCols: 3
                            current: page.val("panelSide")
                            onPicked: v => page.set("panelSide", v)
                        }
                        ToggleRow {
                            label: "TOOLTIPS"; checked: page.val("showTooltips")
                            onToggled: v => page.set("showTooltips", v)
                        }
                    }
                }
            }

            // ---------------- CALENDAR ----------------
            Section {
                title: "CALENDAR & WEATHER"; key: "calendar" 

                Note {
                    visible: !page.isCollapsed("calendar") && !page.val("showCalendar")
                    text: "Turn on CALENDAR under Sections to use these options."
                }

                Card {
                    enabled: page.val("showCalendar")
                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "WEEK STARTS MONDAY"; checked: page.val("weekMonday")
                            onToggled: v => page.set("weekMonday", v)
                        }
                        ToggleRow {
                            label: "24-HOUR CLOCK"; checked: page.val("clock24")
                            onToggled: v => page.set("clock24", v)
                        }
                        ToggleRow {
                            label: "SHOW SECONDS"; checked: page.val("clockSeconds")
                            onToggled: v => page.set("clockSeconds", v)
                        }
                    }

                    Divider {}

                    Cols {
                        ToggleRow {
                            label: "SCROLL SWITCHES VIEW"; checked: page.val("scrollSwitch")
                            onToggled: v => page.set("scrollSwitch", v)
                        }
                        ToggleRow {
                            label: "SHOW CITY NAME"; checked: page.val("showCity")
                            onToggled: v => page.set("showCity", v)
                        }
                        CycleChoice {
                            label: "OPEN WITH"
                            options: page.viewIds
                            labels: page.viewLabels
                            current: page.val("defaultView")
                            onPicked: v => page.set("defaultView", v)
                        }
                    }
                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "UPPERCASE TEXT"; checked: page.val("calUpper")
                            onToggled: v => page.set("calUpper", v)
                        }
                        ToggleRow {
                            label: "SHOW DATE"; checked: page.val("showDate")
                            onToggled: v => page.set("showDate", v)
                        }
                    }
                    Note {
                        text: "Scroll over the calendar to switch between calendar and weather. Ctrl + scroll changes the month. Switch temp unit in Bar page."
                    }
                }
            }
            // ---------------- QUICK ACTIONS ----------------
            Section {
                title: "QUICK ACTIONS"; key: "quick" 

                Note {
                    visible: !page.isCollapsed("quick") && !page.val("showQuick")
                    text: "Turn on QUICK ACTIONS under Sections to use these options."
                }

                Card {
                    enabled: page.val("showQuick")

                    Cols {
                        BarSlider {
                            label: "BRIGHTNESS STEP"
                            from: page.numSpec.brightnessStep.min; to: page.numSpec.brightnessStep.max
                            step: page.numSpec.brightnessStep.step; unit: page.numSpec.brightnessStep.unit
                            value: page.val("brightnessStep")
                            defaultValue: page.defaults["brightnessStep"]
                            onMoved: v => page.set("brightnessStep", v)
                        }
                        BarSlider {
                            label: "NIGHT LIGHT STEP"
                            from: page.numSpec.nightStep.min; to: page.numSpec.nightStep.max
                            step: page.numSpec.nightStep.step; unit: page.numSpec.nightStep.unit
                            value: page.val("nightStep")
                            defaultValue: page.defaults["nightStep"]
                            onMoved: v => page.set("nightStep", v)
                        }
                        BarSlider {
                            enabled: !page.val("quickAutoFit")
                            label: "COLUMNS"
                            from: page.numSpec.quickColumns.min; to: page.numSpec.quickColumns.max
                            step: page.numSpec.quickColumns.step; unit: page.numSpec.quickColumns.unit
                            value: page.val("quickColumns")
                            defaultValue: page.defaults["quickColumns"]
                            onMoved: v => page.set("quickColumns", v)
                        }
                        BarSlider {
                            label: "TILE OPACITY"
                            from: page.numSpec.quickTileOpacity.min; to: page.numSpec.quickTileOpacity.max
                            step: page.numSpec.quickTileOpacity.step; unit: page.numSpec.quickTileOpacity.unit
                            value: page.val("quickTileOpacity")
                            defaultValue: page.defaults["quickTileOpacity"]
                            onMoved: v => page.set("quickTileOpacity", v)
                        }
                    }
                    Cols {
                        ToggleRow {
                            label: "SHOW TILE LABELS"; checked: page.val("showTileLabels")
                            onToggled: v => page.set("showTileLabels", v)
                        }
                        ToggleRow {
                            label: "AUTO FIT COLUMNS"; checked: page.val("quickAutoFit")
                            onToggled: v => page.set("quickAutoFit", v)
                        }
                    }
                    Divider {}

                    GroupLabel { text: "VISIBLE TILES" }
                    Grid {
                        id: actGrid
                        width: parent.width
                        columns: 3
                        spacing: 6

                        Repeater {
                            model: page.allActions
                            delegate: SmallButton {
                                required property var modelData
                                width: Math.floor((actGrid.width - actGrid.spacing * 2) / 3)
                                label: modelData.label
                                current: page.isActionOn(modelData.name)
                                onClicked: page.setActionOn(modelData.name, !page.isActionOn(modelData.name))
                            }
                        }
                    }
                }
            }
            // ---------------- NOTIFICATIONS ----------------
            Section {
                title: "NOTIFICATIONS"; key: "notifs" 

                Note {
                    visible: !page.isCollapsed("notifs") && !page.val("showNotifs")
                    text: "Turn on NOTIFICATIONS under Sections to use these options."
                }

                Card {
                    enabled: page.val("showNotifs")
                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "POPUPS (TOASTS)"; checked: page.val("toasts")
                            onToggled: v => page.set("toasts", v)
                        }
                        ToggleRow {
                            label: "SOUND"; checked: page.val("soundEnabled")
                            onToggled: v => page.set("soundEnabled", v)
                        }
                        ToggleRow {
                            label: "SEND TEST"; checked: false
                            onToggled: page.sendTestNotification()
                        }
                        ToggleRow {
                            label: "UPPERCASE TITLE"; checked: page.val("notifTitleUpper")
                            onToggled: v => page.set("notifTitleUpper", v)
                        }
                        BarSlider {
                            label: "ENTRIES PER GROUP"
                            from: page.numSpec.groupLimit.min; to: page.numSpec.groupLimit.max
                            step: page.numSpec.groupLimit.step; unit: page.numSpec.groupLimit.unit
                            value: page.val("groupLimit")
                            defaultValue: page.defaults["groupLimit"]
                            onMoved: v => page.set("groupLimit", v)
                        }
                        BarSlider {
                            label: "TEXT SIZE"
                            from: page.numSpec.notifTextSize.min; to: page.numSpec.notifTextSize.max
                            step: page.numSpec.notifTextSize.step; unit: page.numSpec.notifTextSize.unit
                            value: page.val("notifTextSize")
                            defaultValue: page.defaults["notifTextSize"]
                            onMoved: v => page.set("notifTextSize", v)
                        }
                        BarSlider {
                            label: "LIST HEIGHT"
                            from: page.numSpec.notifsHeight.min; to: page.numSpec.notifsHeight.max
                            step: page.numSpec.notifsHeight.step; unit: " " + page.numSpec.notifsHeight.unit
                            zeroText: "AUTO"
                            value: page.val("notifsHeight")
                            defaultValue: page.defaults["notifsHeight"]
                            onMoved: v => page.set("notifsHeight", v)
                        }
                        BarSlider {
                            label: "CARD BG OPACITY"
                            from: page.numSpec.notifCardOpacity.min; to: page.numSpec.notifCardOpacity.max
                            step: page.numSpec.notifCardOpacity.step; unit: page.numSpec.notifCardOpacity.unit
                            value: page.val("notifCardOpacity")
                            defaultValue: page.defaults["notifCardOpacity"]
                            onMoved: v => page.set("notifCardOpacity", v)
                        }
                    }
                    Cols {
                        CycleChoice {
                            label: "ICON COLOR"
                            options: page.iconColorIds
                            labels: page.iconColorLabels
                            current: page.val("notifIconColor")
                            onPicked: v => page.set("notifIconColor", v)
                        }
                    }
                }
            }
            // ---------------- BACKGROUND IMAGE ----------------
            Section {
                title: "BACKGROUND IMAGE"; key: "image"

                Note {
                    visible: !page.isCollapsed("image") && !page.val("showNotifs")
                    text: "Turn on NOTIFICATIONS under Sections to use these options."
                }

                Card {
                    enabled: page.val("showNotifs")
                    Row {
                        width: parent.width; spacing: 6
                        SmallButton {
                            id: useBtn
                            width: 110
                            label: (page.val("notifBgEnabled") ? "● " : "○ ") + "USE PICTURE"
                            current: page.val("notifBgEnabled")
                            onClicked: page.set("notifBgEnabled", !page.val("notifBgEnabled"))
                        }
                        Rectangle {
                            width: parent.width - parent.spacing * 2 - useBtn.width - browseBtn.width
                            height: 26; radius: Theme.radius
                            color: "#00000000"; clip: true
                            border.width: 1
                            border.color: pathInput.activeFocus ? Theme.accent : Theme.border
                            TextInput {
                                id: pathInput
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true; selectByMouse: true
                                text: page.val("notifBgPath")
                                color: Theme.text
                                selectionColor: Theme.accent
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                onEditingFinished: { page.set("notifBgPath", page.cleanPath(text)); page.searchFocusReleased() }
                            }

                            Text {
                                anchors.fill: parent; anchors.leftMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                visible: pathInput.text === "" && !pathInput.activeFocus
                                text: "/path/to/picture.jpg"
                                color: Theme.textFaint
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                            }
                        }

                        SmallButton {
                            id: browseBtn
                            width: 80
                            label: "BROWSE"
                            onClicked: page.pickImage()
                        }
                    }

                    Cols {
                        enabled: page.val("notifBgEnabled")
                        BarSlider {
                            label: "IMAGE OPACITY"
                            from: page.numSpec.notifBgOpacity.min; to: page.numSpec.notifBgOpacity.max
                            step: page.numSpec.notifBgOpacity.step; unit: page.numSpec.notifBgOpacity.unit
                            value: page.val("notifBgOpacity")
                            defaultValue: page.defaults["notifBgOpacity"]
                            onMoved: v => page.set("notifBgOpacity", v)
                        }
                        BarSlider {
                            label: "IMAGE ZOOM"
                            from: page.numSpec.notifBgZoom.min; to: page.numSpec.notifBgZoom.max
                            step: page.numSpec.notifBgZoom.step; unit: page.numSpec.notifBgZoom.unit
                            value: page.val("notifBgZoom")
                            defaultValue: page.defaults["notifBgZoom"]
                            onMoved: v => page.set("notifBgZoom", v)
                        }
                        BarSlider {
                            label: "FADE: TOP OPACITY"
                            from: page.numSpec.notifBgFadeTop.min; to: page.numSpec.notifBgFadeTop.max
                            step: page.numSpec.notifBgFadeTop.step; unit: page.numSpec.notifBgFadeTop.unit
                            value: page.val("notifBgFadeTop")
                            defaultValue: page.defaults["notifBgFadeTop"]
                            onMoved: v => page.set("notifBgFadeTop", v)
                        }
                        BarSlider {
                            label: "FADE: BOTTOM OPACITY"
                            from: page.numSpec.notifBgFadeBottom.min; to: page.numSpec.notifBgFadeBottom.max
                            step: page.numSpec.notifBgFadeBottom.step; unit: page.numSpec.notifBgFadeBottom.unit
                            value: page.val("notifBgFadeBottom")
                            defaultValue: page.defaults["notifBgFadeBottom"]
                            onMoved: v => page.set("notifBgFadeBottom", v)
                        }
                        BarSlider {
                            label: "IMAGE POSITION X"
                            from: page.numSpec.notifBgPosX.min; to: page.numSpec.notifBgPosX.max
                            step: page.numSpec.notifBgPosX.step; unit: page.numSpec.notifBgPosX.unit
                            value: page.val("notifBgPosX")
                            defaultValue: page.defaults["notifBgPosX"]
                            onMoved: v => page.set("notifBgPosX", v)
                        }
                        BarSlider {
                            label: "IMAGE POSITION Y"
                            from: page.numSpec.notifBgPosY.min; to: page.numSpec.notifBgPosY.max
                            step: page.numSpec.notifBgPosY.step; unit: page.numSpec.notifBgPosY.unit
                            value: page.val("notifBgPosY")
                            defaultValue: page.defaults["notifBgPosY"]
                            onMoved: v => page.set("notifBgPosY", v)
                        }
                    }
                }
            }
            // ---------------- SECTIONS ----------------
            Section {
                title: "SECTIONS"; key: "sections" 
                Note {
                    visible: !page.isCollapsed("sections")
                    text: "Toggle visibility and reorder with the arrows (top to bottom in the panel)."
                }

                Card {
                    Column {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: page.sectionOrder()
                            delegate: Row {
                                required property string modelData
                                required property int index
                                width: parent.width
                                spacing: 6
                                height: 26

                                // up / down
                                SmallButton {
                                    width: 28; height: 26
                                    label: "▲"
                                    buttonEnabled: index > 0
                                    onClicked: page.moveSection(modelData, -1)
                                }
                                SmallButton {
                                    width: 28; height: 26
                                    label: "▼"
                                    buttonEnabled: index < page.sectionOrder().length - 1
                                    onClicked: page.moveSection(modelData, 1)
                                }

                                // visibility toggle fills the rest
                                ToggleRow {
                                    width: parent.width - 28 * 2 - 6 * 2
                                    label: page.sectionLabels[modelData] ?? modelData.toUpperCase()
                                    checked: page.val(page.sectionBoolKey[modelData])
                                    onToggled: v => page.set(page.sectionBoolKey[modelData], v)
                                }
                            }
                        }
                    }
                }
            }

            // ---------------- TIPS ----------------
            Section {
                title: "TIPS"; key: "tips" 

                Card {
                    Column {
                        width: parent.width
                        spacing: 10

                        HelpText { text: "MOUSE"; color: Theme.text; font.bold: true }
                        TipRow { label: "Night / Brightness"; text: "Scroll over the tile to adjust it." }
                        TipRow { label: "Notification group"; text: "Scroll over it to page through its entries." }
                        TipRow { label: "Calendar"; text: "Scroll over it to switch to weather." }
                        TipRow { label: "Expanded notification"; text: "Selecting text copies it." }
                        Rectangle { width: parent.width; height: 1; color: Theme.border }

                        HelpText { text: "KEYBOARD (PANEL FOCUSED)"; color: Theme.text; font.bold: true }
                        CodeBlock {
                            text: "Esc            close panel\n"
                                + "Tab / arrows   move between tiles\n"
                                + "Space / Enter  activate tile\n"
                                + "PgUp / PgDn    previous / next month\n"
                                + "Home           back to current month\n"
                                + "+ / -          brightness"
                        }
                        HelpText {
                            text: "The panel only takes keyboard focus while the mouse is over it."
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