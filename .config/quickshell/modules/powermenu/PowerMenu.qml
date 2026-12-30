pragma ComponentBehavior: Bound
import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.modules.settings

Scope {
    id: root
    // ---- lifecycle -------------------------------------------------------
    property bool showing: false      // logical "menu is open"
    property bool mounted: false      // window exists
    property var targetScreen: Quickshell.screens[0]
    property real winW: 0             // reported by the window while mounted
    property real winH: 0
    property real panelH: 0           // unscaled panel height, reported by the panel

    // Per-icon tweaks live on each entry in `actions`:
    //   iconScale   multiplier on the "Icon size" setting (default 1.0)
    //   iconOffsetH horizontal nudge in the horizontal layout (default 0)
    property real iconOffsetX: 1   // nudge in the vertical layout

    property var pendingCmd: []

    // runs a delayed action (e.g. lock) only after the menu has fully faded
    // out and unmounted, so the lock screen never captures a half-faded menu
    Timer {
        id: delayedCmdTimer
        interval: root.animMs + 40   // just past the fade-out (panel + dim finish by animMs)
        onTriggered: {
            if (root.pendingCmd.length > 0)
                Quickshell.execDetached({ command: root.pendingCmd })
            root.pendingCmd = []
        }
    }

    onShowingChanged: {
        if (showing) {
            unmountTimer.stop()
            mounted = true
        } else {
            unmountTimer.restart()
        }
    }

    // must be longer than the longest fade-out (panel opacity = animMs)
    Timer {
        id: unmountTimer
        interval: root.animMs + 120
        onTriggered: {
            root.mounted = false
            root.winW = 0
            root.winH = 0
        }
    }

    // ---- settings window look (same properties as the wallpaper picker) ----
    readonly property QtObject th: QtObject {
        property real settingsScale: 1.0
        property int radius: 10

        readonly property string fontFamily: "JetBrains Mono"
        readonly property int animFast: 120
        readonly property int animMed: 220
        readonly property int textSizeSection: 15
        readonly property int textSizeGroup: 12
        readonly property int textSizeBody: 11
        readonly property int textSizeSmall: 10
    }
    readonly property real ui: (targetScreen?.height ?? 1080) / 1080
    readonly property real menuUi: ui * th.settingsScale * settingsZoom

    // ---- settings window: position + zoom -----------------------------------
    // The settings window (PowerMenuSettings.qml) is drawn inside a full-screen
    // transparent layer surface (input is masked to the card itself), so it can
    // be dragged freely without fighting the compositor. Position and zoom are
    // saved in the state file. Drag the title bar to move, Shift + scroll to
    // zoom, double-click the title bar to re-centre and reset the zoom.
    //
    // Layer namespace of that surface. Blur / layer rules for the settings window
    // must target this name (use `ignorealpha`, because the surface is full-screen).
    readonly property string settingsNamespace: "powermenu-settings"

    readonly property real zoomMin: 0.6
    readonly property real zoomMax: 2.0
    readonly property real zoomStep: 0.05      // per wheel notch

    property real settingsZoom: 1.0
    property bool settingsPosSet: false         // false = centred on the screen
    property real settingsX: 0                  // top-left of the card, screen px
    property real settingsY: 0
    property bool settingsDragging: false

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const h = JSON.parse(text())
                if (typeof h.settingsScale === "number") root.th.settingsScale = Math.max(0.6, Math.min(1.2, h.settingsScale))
                if (typeof h.radius === "number") root.th.radius = Math.round(Math.max(0, Math.min(50, h.radius)))
            } catch (e) { console.warn("powermenu: malformed hub.json:", e) }
        }
    }
    readonly property var numSpec: ({
        menuSize:     { min: 70,  max: 260, def: 175, step: 5, unit: "%" },
        animMs:       { min: 0,   max: 500, def: 200, step: 10, unit: " ms" },
        tooltipScale: { min: 50,  max: 200, def: 80, step: 5,  unit: "%" },
        cardWidth:    { min: 60,  max: 700, def: 60,  step: 5, unit: "px" },
        itemHeight:   { min: 40,  max: 120, def: 52,  step: 4,  unit: "px" },
        itemWidth:    { min: 24,  max: 200, def: 52,  step: 4,  unit: "px" },
        itemSpacing:  { min: 0,   max: 24,  def: 24,  step: 2,  unit: "px" },
        gridColumns:  { min: 1,   max: 6,   def: 6,   step: 1,  unit: "" },
        panelPadding: { min: 0,   max: 24,  def: 0,   step: 2,  unit: "px" },
        topGap:       { min: 0,   max: 120, def: 12,  step: 4,  unit: "px" },
        sideGap:      { min: 0,   max: 120, def: 24,  step: 4,  unit: "px" },
        panelRadius:  { min: 0,   max: 40,  def: 40,  step: 2,  unit: "px" },
        itemRadius:   { min: 0,   max: 40,  def: 36,  step: 2,  unit: "px" },
        iconSize:     { min: 12,  max: 56,  def: 22,  step: 2,  unit: "px" },
        labelSize:    { min: 9,   max: 22,  def: 9,   step: 1,  unit: "px" },
        borderWidth:  { min: 0,   max: 4,   def: 1,   step: 1,  unit: "px" },
        inactiveBorderWidth: { min: 0, max: 4, def: 1, step: 1, unit: "px" },

        panelOpacity: { min: 0,   max: 100, def: 0,   step: 5,  unit: "%" },
        itemOpacity:  { min: 0,   max: 100, def: 30,  step: 5,  unit: "%" },
        hoverBoost:   { min: 0,   max: 40,  def: 20,  step: 2,  unit: "%" },
        dimOpacity:   { min: 0,   max: 100, def: 30,  step: 5,  unit: "%" },

        labelOpacity:          { min: 0, max: 100, def: 100, step: 5, unit: "%" },
        labelActiveOpacity:    { min: 0, max: 100, def: 100, step: 5, unit: "%" },
        iconOpacity:           { min: 0, max: 100, def: 50,  step: 5, unit: "%" },
        iconActiveOpacity:     { min: 0, max: 100, def: 100, step: 5, unit: "%" },
        borderOpacity:         { min: 0, max: 100, def: 100, step: 5, unit: "%" },
        inactiveBorderOpacity: { min: 0, max: 100, def: 15,  step: 5, unit: "%" },
        keyHintOpacity:        { min: 0, max: 100, def: 30,  step: 5, unit: "%" },
        keyHintBgOpacity:      { min: 0, max: 100, def: 0,   step: 2, unit: "%" }
    })
    readonly property var numKeys: Object.keys(numSpec)

    readonly property var boolDefaults: ({
        showTooltips: true,
        horizontal: true,
        showIcons: true,
        showLabels: false,
        showKeyHints: false,
        hoverSelect: true,
        closeOnOutside: true,
        autoFit: true,
        hoverGrow: true
    })
    readonly property var boolKeys: Object.keys(boolDefaults)

    readonly property var posKeys: ["offsetX", "offsetY"]

    // which Theme colour is used as the highlight colour: accent | accent2 | text
    readonly property var accentChoices: [
        { id: "accent",  label: "Accent" },
        { id: "accent2", label: "Accent 2" },
        { id: "text",    label: "Text" }
    ]

    // ---- per-element colour sources ------------------------------------------
    // Every element can use any of these. "highlight" follows the Highlight color
    // chosen in settings > Colors (accentSource).
    readonly property var colorChoices: [
        { id: "highlight", label: "Highlight" },
        { id: "text",      label: "Text" },
        { id: "textDim",   label: "Dim text" },
        { id: "accent",    label: "Accent" },
        { id: "accent2",   label: "Accent 2" },
        { id: "bg",        label: "Background" },
        { id: "black",     label: "Black" },
        { id: "white",     label: "White" }
    ]

    readonly property var colorDefaults: ({
        panelBgColor:        "bg",
        itemBgColor:         "bg",
        itemBgActiveColor:   "bg",
        borderColor:         "highlight",
        inactiveBorderColor: "accent2",
        labelColor:          "text",
        labelActiveColor:    "text",
        iconColor:           "accent2",
        iconActiveColor:     "accent2",
        keyHintColor:        "textDim",
        keyHintBgColor:      "text"
    })
    readonly property var colorKeys: Object.keys(colorDefaults)
    readonly property var posDefaults: ({ offsetX: -1280.0273437500005, offsetY: 448.54296875 })
    readonly property var hiddenDefaults: ["hibernate", "lock"]
    property real offsetX: posDefaults.offsetX
    property real offsetY: posDefaults.offsetY

    property int menuSize: numSpec.menuSize.def
    property int animMs: numSpec.animMs.def
    property int tooltipScale: numSpec.tooltipScale.def
    property int cardWidth: numSpec.cardWidth.def
    property int itemHeight: numSpec.itemHeight.def
    property int itemWidth: numSpec.itemWidth.def
    property int itemSpacing: numSpec.itemSpacing.def
    property int gridColumns: numSpec.gridColumns.def
    property int panelPadding: numSpec.panelPadding.def
    property int topGap: numSpec.topGap.def
    property int sideGap: numSpec.sideGap.def
    property int panelRadius: numSpec.panelRadius.def
    property int itemRadius: numSpec.itemRadius.def
    property int iconSize: numSpec.iconSize.def
    property int labelSize: numSpec.labelSize.def
    property int borderWidth: numSpec.borderWidth.def
    property int inactiveBorderWidth: numSpec.inactiveBorderWidth.def
    property int panelOpacity: numSpec.panelOpacity.def
    property int itemOpacity: numSpec.itemOpacity.def
    property int hoverBoost: numSpec.hoverBoost.def
    property int dimOpacity: numSpec.dimOpacity.def

    property int labelOpacity: numSpec.labelOpacity.def
    property int labelActiveOpacity: numSpec.labelActiveOpacity.def
    property int iconOpacity: numSpec.iconOpacity.def
    property int iconActiveOpacity: numSpec.iconActiveOpacity.def
    property int borderOpacity: numSpec.borderOpacity.def
    property int inactiveBorderOpacity: numSpec.inactiveBorderOpacity.def
    property int keyHintOpacity: numSpec.keyHintOpacity.def
    property int keyHintBgOpacity: numSpec.keyHintBgOpacity.def

    property bool showTooltips: boolDefaults.showTooltips
    property bool horizontal: boolDefaults.horizontal
    property bool showIcons: boolDefaults.showIcons
    property bool showLabels: boolDefaults.showLabels
    property bool showKeyHints: boolDefaults.showKeyHints
    property bool hoverSelect: boolDefaults.hoverSelect
    property bool closeOnOutside: boolDefaults.closeOnOutside
    property bool autoFit: boolDefaults.autoFit
    property bool hoverGrow: boolDefaults.hoverGrow

    property string accentSource: "accent"

    property string panelBgColor: colorDefaults.panelBgColor
    property string itemBgColor: colorDefaults.itemBgColor
    property string itemBgActiveColor: colorDefaults.itemBgActiveColor
    property string borderColor: colorDefaults.borderColor
    property string inactiveBorderColor: colorDefaults.inactiveBorderColor
    property string labelColor: colorDefaults.labelColor
    property string labelActiveColor: colorDefaults.labelActiveColor
    property string iconColor: colorDefaults.iconColor
    property string iconActiveColor: colorDefaults.iconActiveColor
    property string keyHintColor: colorDefaults.keyHintColor
    property string keyHintBgColor: colorDefaults.keyHintBgColor

    property bool settingsOpen: false
    property bool dragging: false
    property int currentIndex: 0
    property var hiddenNames: hiddenDefaults.slice()

    // ---- highlight colour ---------------------------------------------------
    // cAccent is the "Highlight" colour: toggles, sliders, focus rings, and
    // (by default) the selection border and the confirm prompt. It is one of
    // the three Theme colours, picked in settings > Colors.
    readonly property color themeAccent: Theme.accent
    readonly property color themeAccent2: Theme.accent2 !== undefined ? Theme.accent2 : Theme.accent
    readonly property color themeText: Theme.text

    function accentColorOf(id) {
        switch (id) {
        case "accent2": return themeAccent2
        case "text":    return themeText
        }
        return themeAccent
    }

    readonly property color cAccent: accentColorOf(accentSource)

    // next / previous id in a [{id, ...}] list, wrapping around
    function cycleId(list, current, dir) {
        var n = list.length
        var i = Math.max(0, list.findIndex(function (c) { return c.id === current }))
        return list[((i + dir) % n + n) % n].id
    }

    function cycleAccent(dir) {
        accentSource = cycleId(accentChoices, accentSource, dir)
        saveState()
    }

    // ---- per-element colour helpers ------------------------------------------
    // themeColor: resolves a colour-choice id to an actual colour.
    function themeColor(id) {
        switch (id) {
        case "highlight": return cAccent
        case "accent":    return themeAccent
        case "accent2":   return themeAccent2
        case "text":      return themeText
        case "textDim":   return Theme.textDim
        case "bg":        return Theme.bg
        case "black":     return Qt.rgba(0, 0, 0, 1)
        case "white":     return Qt.rgba(1, 1, 1, 1)
        }
        return themeText
    }

    function colorLabel(id) {
        var c = colorChoices.find(function (x) { return x.id === id })
        return c ? c.label : id
    }

    function cycleColor(key, dir) {
        root[key] = cycleId(colorChoices, root[key], dir)
        saveState()
    }

    // solid: backgrounds, alpha = pct (ignores the source colour's own alpha)
    function solid(c, pct) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, pct / 100)))
    }
    // fade: foreground, source alpha scaled by pct
    function fade(c, pct) {
        return Qt.rgba(c.r, c.g, c.b, c.a * Math.max(0, Math.min(1, pct / 100)))
    }

    readonly property int edgeGap: 0
    // how much of the panel must stay on screen when dragged past borders
    readonly property int keepVisible: 40

    // extra room so a grown button stays inside the panel (0.05 = (scale - 1) / 2)
    readonly property int growPad: hoverGrow
        ? Math.ceil((horizontal ? Math.max(itemWidth, itemHeight) : cardWidth) * 0.05) + 1
        : 0
    readonly property int effPad: panelPadding + growPad

    // box around the icon glyph = icon size + 12px
    readonly property int iconBox: showIcons ? iconSize + 12 : 0

    readonly property color panelColor: solid(themeColor(panelBgColor), panelOpacity)
    readonly property color itemColor: solid(themeColor(itemBgColor), itemOpacity)
    readonly property color itemHoverColor: solid(themeColor(itemBgActiveColor),
                                                  Math.min(100, itemOpacity + hoverBoost))

    // Offsets that put the (scaled) panel in the middle of the screen.
    // The panel is anchored top/right and scaled from its top-right corner,
    // so: right edge = winW - sideGap + offsetX, top edge = topGap + offsetY.
    // Horizontal + auto fit: width follows the number of buttons, so each
    // button stays itemWidth wide. Otherwise the Width slider is used.
    // columns actually used: the slider, capped by the number of visible buttons
    readonly property int effCols: horizontal
        ? Math.max(1, Math.min(gridColumns, visibleActions.length))
        : 1

    readonly property int panelWidth: (autoFit && horizontal)
        ? effCols * itemWidth
          + Math.max(0, effCols - 1) * itemSpacing
          + 2 * effPad
        : cardWidth

    readonly property real panelScale: menuSize / 100
    readonly property real centerOffsetX: winW > 0
        ? sideGap - winW / 2 + panelWidth * panelScale / 2
        : posDefaults.offsetX
    readonly property real centerOffsetY: (winH > 0 && panelH > 0)
        ? winH / 2 - panelH * panelScale / 2 - topGap
        : posDefaults.offsetY

    readonly property bool movedFromDefault:
        Math.abs(offsetX - centerOffsetX) > 0.5
        || Math.abs(offsetY - centerOffsetY) > 0.5
    readonly property bool modified:
    movedFromDefault
    || numKeys.some(k => root[k] !== numSpec[k].def)
    || boolKeys.some(k => root[k] !== boolDefaults[k])
    || colorKeys.some(k => root[k] !== colorDefaults[k])
    || accentSource !== "accent"
    || JSON.stringify(hiddenNames) !== JSON.stringify(hiddenDefaults)

    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/powermenu-state.json"

    // ---- actions ----------------------------------------------------------
    // `glyph` is a Nerd Font icon drawn in the chosen icon colour.
    //   shutdown  nf-md-power          U+F0425
    //   reboot                         U+F0450
    //   suspend   nf-fa-moon_o         U+F186
    //   logout    nf-md-logout         U+F0343
    //   hibernate nf-md-sleep          U+F04B2
    readonly property var actions: [
        { name: "shutdown",  label: "Shut down", glyph: "\udb81\udc25", key: "s", danger: true,  iconScale: 1.1, iconOffsetH: 1, cmd: ["systemctl", "poweroff"] },
        { name: "reboot",    label: "Reboot",    glyph: "\uead2",       key: "r", danger: true,  iconScale: 1.1, cmd: ["systemctl", "reboot"] },
        { name: "suspend",   label: "Suspend",   glyph: "\uf186",       key: "z", danger: false, iconScale: 1, cmd: ["systemctl", "suspend"] },
        { name: "lock",      label: "Lock",      glyph: "\uf456",       key: "l", danger: false, iconOffsetH: 1, delayed: true, cmd: ["qs", "ipc", "call", "lock", "lock"] },
        { name: "logout",    label: "Log out",   glyph: "\udb80\udf43", key: "e", danger: true,  iconOffsetH: 2, dispatch: "hl.dsp.exit()" },
        { name: "hibernate", label: "Hibernate", glyph: "\udb82\udd01", key: "h", danger: false, iconScale: 1.1, cmd: ["systemctl", "hibernate"] }
    ]

    readonly property var visibleActions: actions.filter(function (a) {
        return root.hiddenNames.indexOf(a.name) < 0
    })

    // rows shown in the "Keybinds" section at the end of the settings menu:
    // general keys (one per line) and the per-action keys (shown in a grid)
    readonly property var keybindGeneral: [
        { keys: "Super + Grave",          desc: "Power menu" },
        { keys: "Esc / Click outside",    desc: "Close menu / settings" },
        { keys: "← →",                    desc: "Move selection" },
        { keys: "↑ ↓",                    desc: "Move up / down a row" },
        { keys: "Tab",                    desc: "Next action" },
        { keys: "Shift + Tab",            desc: "Move selection back" },
        { keys: "Home / End",             desc: "First / last action" },
        { keys: "Enter / Space / LMB",    desc: "Run selected action" },
        { keys: "C / RMB (any button)",   desc: "Open settings" },
        { keys: "Tab / Shift + Tab",      desc: "Settings: next / previous control" },
        { keys: "← → / PgUp PgDn",        desc: "Settings: adjust slider" },
        { keys: "← → / Space",            desc: "Settings: cycle color" },
        { keys: "Space / Enter",          desc: "Settings: toggle / press" },
        { keys: "Drag handle",            desc: "Move the menu" },
        { keys: "Drag title bar",         desc: "Move the settings window" },
        { keys: "Shift + Scroll",         desc: "Zoom the settings window" },
        { keys: "Double-click title",     desc: "Reset settings window" }
    ]
    readonly property var keybindActionKeys: actions.map(function (a) {
        return { keys: a.key.toUpperCase(), desc: a.label }
    })

    // width of one cell when `p` is a Grid with several columns, else the full width
    function cellW(p) {
        if (!p) return 0
        if (p.columns !== undefined && p.columns > 1 && p.columnSpacing !== undefined)
            return Math.floor((p.width - (p.columns - 1) * p.columnSpacing) / p.columns)
        return p.width
    }

    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, Math.round(v)))
    }

    // ---- keyboard focus helpers (settings window) ---------------------------
    // Move keyboard focus to the next / previous Tab-focusable item. Wrapping
    // onto the window's content item (not focusable) is ignored.
    function focusStep(item, forward) {
        var n = item.nextItemInFocusChain(forward)
        if (n && n.activeFocusOnTab)
            n.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }

    // Scroll the enclosing Flickable (if any) so `item` is fully visible,
    // with `margin` px of breathing room (shows the section header above it).
    function ensureVisible(item, margin) {
        var f = item.parent
        while (f && !(f.contentY !== undefined && f.contentHeight !== undefined))
            f = f.parent
        if (!f)
            return
        var p = item.mapToItem(f.contentItem, 0, 0)
        var top = p.y - margin
        var bottom = p.y + item.height + margin / 2
        var maxY = Math.max(0, f.contentHeight - f.height)
        if (top < f.contentY)
            f.contentY = Math.max(0, top)
        else if (bottom > f.contentY + f.height)
            f.contentY = Math.min(maxY, bottom - f.height)
    }

    function runAction(a) {
        // the menu stays visible while settings are open for live preview,
        // so never fire real actions from it
        if (root.settingsOpen)
            return
        if (a.delayed && a.cmd) {
            // let the menu fade out and unmount before the command runs
            root.pendingCmd = a.cmd
            root.closeMenu()
            delayedCmdTimer.restart()
            return
        }
        if (a.dispatch)
            Hyprland.dispatch(a.dispatch)
        else if (a.cmd)
            Quickshell.execDetached({ command: a.cmd })
        root.closeMenu()
    }

    function moveSelection(d) {
        var n = root.visibleActions.length
        if (n <= 0) return
        root.currentIndex = ((root.currentIndex + d) % n + n) % n
    }

    // Up / Down: move one grid row (effCols items), staying in the same column.
    // Wraps to the opposite end of that column. With a single row (or a single
    // column) it falls back to plain previous / next.
    function moveSelectionRow(dir) {
        var n = root.visibleActions.length
        if (n <= 0) return
        var cols = root.effCols
        if (cols >= n) {            // only one row: behave like before
            root.moveSelection(dir)
            return
        }
        var i = root.currentIndex + dir * cols
        if (i < 0 || i >= n) {
            var col = root.currentIndex % cols
            i = dir > 0
                ? col                                              // top of this column
                : col + Math.floor((n - 1 - col) / cols) * cols    // bottom of this column
        }
        root.currentIndex = i
    }

    function stopDrags() { dragging = false; settingsDragging = false }

    function openMenu() {
        var mon = Hyprland.focusedMonitor
        var scr = mon ? Quickshell.screens.find(function (s) { return s.name === mon.name }) : null
        if (scr) targetScreen = scr
        currentIndex = 0
        settingsOpen = false
        stopDrags()
        showing = true   // onShowingChanged mounts the window
    }

    function closeMenu() {
        showing = false
        settingsOpen = false
        stopDrags()
    }
    function toggleMenu() { showing ? closeMenu() : openMenu() }

    function openSettings() {
        if (!showing) openMenu()
        stopDrags()
        settingsOpen = true
    }
    function closeSettings() {
        settingsOpen = false
        stopDrags()
    }
    function toggleSettings() { settingsOpen ? closeSettings() : openSettings() }

    // ---- settings helpers --------------------------------------------------
    function defOf(key) { return numSpec[key].def }

    function fmtValue(key, v) {
        var s = numSpec[key]
        return v + s.unit
    }

    function reclamp() {
        if (root.showing)
            root.setPosition(root.offsetX, root.offsetY)
    }

    function setNumber(key, v) {
        var s = numSpec[key]
        root[key] = clamp(v, s.min, s.max)
        reclamp()
    }

    function toggleSetting(key) {
        root[key] = !root[key]
        reclamp()
        saveState()
    }

    function toggleAction(name) {
        var oldW = root.panelWidth
        var h = root.hiddenNames.slice()
        var i = h.indexOf(name)
        if (i >= 0)
            h.splice(i, 1)
        else if (root.visibleActions.length > 1)
            h.push(name)
        root.hiddenNames = h
        // keep the panel's centre where it was when its width changes
        var dw = root.panelWidth - oldW
        if (dw !== 0 && root.showing)
            root.setPosition(root.offsetX + dw * root.panelScale / 2, root.offsetY)
        if (root.currentIndex >= root.visibleActions.length)
            root.currentIndex = 0
        root.saveState()
    }

    function resetPosition() {
        root.setPosition(root.centerOffsetX, root.centerOffsetY)
        root.saveState()
    }

    function resetAll() {
        root.hiddenNames = hiddenDefaults.slice()
        numKeys.forEach(function (k) { root[k] = numSpec[k].def })
        boolKeys.forEach(function (k) { root[k] = boolDefaults[k] })
        colorKeys.forEach(function (k) { root[k] = colorDefaults[k] })
        root.accentSource = "accent"
        root.currentIndex = 0
        reclamp()
        saveState()
    }
    // Reset only the given numeric / bool keys to their defaults
    function resetKeys(nums, bools) {
        ;(nums || []).forEach(function (k) { root[k] = numSpec[k].def })
        ;(bools || []).forEach(function (k) { root[k] = boolDefaults[k] })
        reclamp()
        saveState()
    }
    function saveState() {
        var s = { hidden: root.hiddenNames, accentSource: root.accentSource }
        posKeys.forEach(function (k) { s[k] = root[k] })
        numKeys.forEach(function (k) { s[k] = root[k] })
        boolKeys.forEach(function (k) { s[k] = root[k] })
        colorKeys.forEach(function (k) { s[k] = root[k] })
        s.settingsZoom = root.settingsZoom
        s.collapsed = root.collapsedSections
        if (root.settingsPosSet) {
            s.settingsX = root.settingsX
            s.settingsY = root.settingsY
        }
        stateFile.setText(JSON.stringify(s))
    }

    // Allows the panel to go past the screen borders (left, right, bottom),
    // keeping at least `keepVisible` px on screen. Top is kept on screen so the
    // drag handle always stays reachable.
    function setPosition(x, y) {
        if (root.winW <= 0 || root.winH <= 0) {
            root.offsetX = x
            root.offsetY = y
            return
        }
        var s = root.menuSize / 100
        var kv = root.keepVisible
        var minX = kv - root.winW + root.sideGap
        var maxX = root.sideGap + root.panelWidth * s - kv
        var minY = root.edgeGap - root.topGap
        var maxY = Math.max(minY, root.winH - kv - root.topGap)
        root.offsetX = Math.max(minX, Math.min(maxX, x))
        root.offsetY = Math.max(minY, Math.min(maxY, y))
    }

    // ---- settings window geometry -------------------------------------------
    // Size of the settings card in screen px (follows the zoom).
    readonly property real settingsWinW: Math.round(Math.min(440 * menuUi, (targetScreen?.width ?? 1920) * 0.95))
    readonly property real settingsWinH: Math.round(Math.min(640 * menuUi, (targetScreen?.height ?? 1080) * 0.88))

    // Keep at least `keepVisible` px of the card on screen; the title bar
    // (top edge) never leaves the screen so it can always be grabbed again.
    function clampSX(x) {
        var sw = targetScreen?.width ?? 1920
        return Math.round(Math.max(keepVisible - settingsWinW, Math.min(sw - keepVisible, x)))
    }
    function clampSY(y) {
        var sh = targetScreen?.height ?? 1080
        return Math.round(Math.max(0, Math.min(sh - keepVisible, y)))
    }

    // Where the card is actually drawn: the saved position (clamped to the
    // current screen), or centred when it was never moved.
    readonly property real settingsEffX: settingsPosSet
        ? clampSX(settingsX)
        : Math.round(((targetScreen?.width ?? 1920) - settingsWinW) / 2)
    readonly property real settingsEffY: settingsPosSet
        ? clampSY(settingsY)
        : Math.round(((targetScreen?.height ?? 1080) - settingsWinH) / 2)

    function setSettingsPos(x, y) {
        root.settingsX = clampSX(x)
        root.settingsY = clampSY(y)
        root.settingsPosSet = true
    }

    // Zoom the settings window. If it has been moved, it zooms around its centre;
    // if it is still auto-centred it simply stays centred.
    function setSettingsZoom(z) {
        var nz = Math.max(zoomMin, Math.min(zoomMax, Math.round(z * 100) / 100))
        if (nz === root.settingsZoom)
            return
        if (root.settingsPosSet) {
            var cx = root.settingsEffX + root.settingsWinW / 2
            var cy = root.settingsEffY + root.settingsWinH / 2
            root.settingsZoom = nz                      // settingsWinW / H update here
            root.settingsX = clampSX(cx - root.settingsWinW / 2)
            root.settingsY = clampSY(cy - root.settingsWinH / 2)
        } else {
            root.settingsZoom = nz
        }
        zoomSaveTimer.restart()
    }

    function resetSettingsWindow() {
        root.settingsPosSet = false
        root.settingsZoom = 1.0
        root.saveState()
    }

    // ---- collapsed settings sections (saved in the state file) ----
    // Advanced groups start folded; anything the user toggles is remembered.
    property var collapsedSections: ({ colors: true, actions: true, layout: true, hints: true, inactive: true, opacity: true, appearance: true })
    function isCollapsed(k) { return collapsedSections[k] === true }
    function toggleSection(k) {
        var o = Object.assign({}, collapsedSections)
        if (o[k]) delete o[k]; else o[k] = true
        collapsedSections = o
        zoomSaveTimer.restart()
    }

    // wheel notches fire many times a second: save once it settles
    Timer {
        id: zoomSaveTimer
        interval: 400
        onTriggered: root.saveState()
    }

    // ---- always-on services (cheap) --------------------------------------
    IpcHandler {
        target: "powermenu"
        function toggle(): void { root.toggleMenu() }
        function show(): void { root.openMenu() }
        function hide(): void { root.closeMenu() }
        function settings(): void { root.openSettings() }
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                var valid = root.actions.map(function (a) { return a.name })

                if (Array.isArray(s.hidden)) {
                    var h = s.hidden.filter(function (n) { return valid.indexOf(n) >= 0 })
                    if (h.length < valid.length) root.hiddenNames = h
                }

                root.posKeys.forEach(function (k) {
                    if (typeof s[k] === "number")
                        root[k] = s[k]
                })
                root.numKeys.forEach(function (k) {
                    if (typeof s[k] === "number") {
                        var spec = root.numSpec[k]
                        root[k] = root.clamp(s[k], spec.min, spec.max)
                    }
                })
                root.boolKeys.forEach(function (k) {
                    if (typeof s[k] === "boolean")
                        root[k] = s[k]
                })
                root.colorKeys.forEach(function (k) {
                    if (typeof s[k] === "string"
                            && root.colorChoices.some(function (c) { return c.id === s[k] }))
                        root[k] = s[k]
                })
                if (typeof s.accentSource === "string"
                        && root.accentChoices.some(function (c) { return c.id === s.accentSource }))
                    root.accentSource = s.accentSource
                if (s.collapsed && typeof s.collapsed === "object" && !Array.isArray(s.collapsed))
                    root.collapsedSections = s.collapsed

                // settings window zoom + position
                if (typeof s.settingsZoom === "number")
                    root.settingsZoom = Math.max(root.zoomMin, Math.min(root.zoomMax, s.settingsZoom))
                if (typeof s.settingsX === "number" && typeof s.settingsY === "number") {
                    root.settingsX = s.settingsX
                    root.settingsY = s.settingsY
                    root.settingsPosSet = true
                }
            } catch (e) {
                console.warn("powermenu: could not read saved state:", e)
            }
        }
    }

    // ---- the settings window (lives in PowerMenuSettings.qml) ---------------
    PowerMenuSettings { host: root }

    // ---- the menu window: only exists while mounted -----------------------
    LazyLoader {
        active: root.mounted

        PanelWindow {
            id: win
            screen: root.targetScreen

            property bool reveal: false

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "powermenu"
            // Released while the settings window is open so that it can
            // take keyboard focus (Escape, etc.).
            WlrLayershell.keyboardFocus: (root.showing && !root.settingsOpen)
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            mask: Region { item: root.showing ? menuRoot : null }

            onWidthChanged: { root.winW = width; root.reclamp() }
            onHeightChanged: { root.winH = height; root.reclamp() }

            Component.onCompleted: {
                menuRoot.forceActiveFocus()
                root.setPosition(root.offsetX, root.offsetY)
                Qt.callLater(function () {
                    win.reveal = Qt.binding(function () { return root.showing })
                })
            }

            Item {
                id: menuRoot
                anchors.fill: parent
                focus: true
                Keys.onPressed: function (event) {
                    if (!root.showing) return
                    var t = event.text.toLowerCase()
                    var shift = (event.modifiers & Qt.ShiftModifier) !== 0

                    if (root.settingsOpen) {
                        if (event.key === Qt.Key_Escape || t === "c")
                            root.closeSettings()
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Escape) {
                        root.closeMenu()
                        event.accepted = true
                        return
                    }

                    // Shift+Tab: some platforms send Key_Tab + Shift, others Key_Backtab.
                    // Checked before plain Tab so it is never read as "forward".
                    if (event.key === Qt.Key_Up) {
                        root.moveSelectionRow(-1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Down) {
                        root.moveSelectionRow(1)
                        event.accepted = true
                        return
                    }
                    // Shift+Tab: some platforms send Key_Tab + Shift, others Key_Backtab.
                    if (event.key === Qt.Key_Backtab
                            || (event.key === Qt.Key_Tab && shift)
                            || event.key === Qt.Key_Left) {
                        root.moveSelection(-1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Tab
                            || event.key === Qt.Key_Right) {
                        root.moveSelection(1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Home) {
                        root.currentIndex = 0
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_End) {
                        root.currentIndex = Math.max(0, root.visibleActions.length - 1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Return
                            || event.key === Qt.Key_Enter
                            || event.key === Qt.Key_Space) {
                        root.runAction(root.visibleActions[root.currentIndex])
                        event.accepted = true
                        return
                    }
                    if (t === "c") {
                        root.openSettings()
                        event.accepted = true
                        return
                    }
                    for (var i = 0; i < root.visibleActions.length; i++) {
                        if (t === root.visibleActions[i].key) {
                            root.currentIndex = i
                            root.runAction(root.visibleActions[i])
                            event.accepted = true
                            return
                        }
                    }
                }

                // screen dim
                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: win.reveal ? root.dimOpacity / 100 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: root.animMs } }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.settingsOpen)
                            root.closeSettings()
                        else if (root.closeOnOutside)
                            root.closeMenu()
                    }
                }

                SnapGrid {
                    id: snapGrid
                    active: root.dragging
                    color: Theme.text
                }

                Rectangle {
                    id: panel
                    width: root.panelWidth
                    height: panelCol.height + 2 * root.effPad
                    radius: root.panelRadius
                    color: root.panelColor
                    transformOrigin: Item.TopRight
                    scale: root.menuSize / 100
                    anchors.top: parent.top
                    anchors.topMargin: root.topGap + root.offsetY
                    anchors.right: parent.right
                    anchors.rightMargin: root.sideGap - root.offsetX
                    opacity: win.reveal ? 1 : 0
                    visible: opacity > 0

                    Behavior on anchors.rightMargin {
                        enabled: !root.dragging && root.showing
                        NumberAnimation { duration: root.animMs * 1.1; easing.type: Easing.OutCubic }
                    }
                    Behavior on anchors.topMargin {
                        enabled: !root.dragging && root.showing
                        NumberAnimation { duration: root.animMs * 1.1; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        enabled: root.showing
                        NumberAnimation { duration: root.animMs; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: root.animMs * 0.9; easing.type: Easing.OutCubic }
                    }
                    onHeightChanged: { root.panelH = height; root.reclamp() }
                    Component.onCompleted: root.panelH = height

                    // swallow clicks on the panel background (also right clicks)
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                    }
                    // Drag strip: invisible, runs along the whole top edge of the panel,
                    // on top of the buttons. Left-drag moves the menu, right-click opens settings.
                    MouseArea {
                        id: dragArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 10
                        z: 50
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real pressX: 0
                        property real pressY: 0
                        property real startX: 0
                        property real startY: 0

                        onPressed: function (mouse) {
                            if (mouse.button === Qt.RightButton) {
                                root.openSettings()
                                return
                            }
                            var p = dragArea.mapToItem(menuRoot, mouse.x, mouse.y)
                            pressX = p.x
                            pressY = p.y
                            startX = root.offsetX
                            startY = root.offsetY
                            root.dragging = true
                        }

                        onPositionChanged: function (mouse) {
                            if (!root.dragging) return
                            var p = dragArea.mapToItem(menuRoot, mouse.x, mouse.y)
                            var x = startX + (p.x - pressX)
                            var y = startY + (p.y - pressY)
                            // the grid works in offsets from the screen centre
                            var snapped = snapGrid.snap(x - root.centerOffsetX,
                                                        y - root.centerOffsetY,
                                                        panel.width * root.panelScale,
                                                        panel.height * root.panelScale)
                            root.setPosition(root.centerOffsetX + snapped.x,
                                             root.centerOffsetY + snapped.y)
                        }

                        onReleased: {
                            if (!root.dragging) return
                            root.dragging = false
                            root.saveState()
                        }

                        onCanceled: {
                            if (!root.dragging) return
                            root.dragging = false
                            root.saveState()
                        }

                        Tip {
                            id: headerTip
                            allowed: root.showTooltips
                            hovered: dragArea.containsMouse && !root.dragging
                            side: "below"
                            text: "Drag to move · right-click: settings"
                        }
                    }
                    Column {
                        id: panelCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: root.effPad
                        spacing: 6


                        // ---- action list (vertical list or horizontal row) ----
                        Grid {
                            id: actionGrid
                            width: parent.width
                            columns: root.effCols
                            rowSpacing: root.itemSpacing
                            columnSpacing: root.itemSpacing

                            Repeater {
                                model: root.visibleActions
                                delegate: Rectangle {
                                    id: entry
                                    required property var modelData
                                    required property int index
                                    readonly property bool focused: index === root.currentIndex
                                    readonly property int count: root.visibleActions.length

                                    // "active" = selected, hovered or pressed; everything else is "inactive"
                                    readonly property bool active: entryArea.pressed || entryArea.containsMouse || entry.focused

                                    readonly property color labelCol: entry.active
                                        ? root.fade(root.themeColor(root.labelActiveColor), root.labelActiveOpacity)
                                        : root.fade(root.themeColor(root.labelColor), root.labelOpacity)
                                    readonly property color iconCol: entry.active
                                        ? root.fade(root.themeColor(root.iconActiveColor), root.iconActiveOpacity)
                                        : root.fade(root.themeColor(root.iconColor), root.iconOpacity)

                                    z: entryTip.shown ? 100 : (entry.active ? 10 : 0)
                                    width: root.horizontal
                                        ? Math.max(0, (actionGrid.width - root.itemSpacing * (root.effCols - 1)) / root.effCols)
                                        : actionGrid.width
                                    height: root.itemHeight
                                    radius: root.itemRadius
                                    // 1.1 must stay in sync with growPad (0.05 = (scale - 1) / 2)
                                    scale: !root.hoverGrow ? 1.0
                                         : entryArea.pressed ? 1.04
                                         : entry.active ? 1.1 : 1.0
                                    Behavior on scale {
                                        SpringAnimation { spring: 3.2; damping: 0.34; epsilon: 0.002 }
                                    }
                                    color: entry.active
                                        ? root.itemHoverColor
                                        : root.itemColor
                                    border.width: entry.focused ? root.borderWidth : root.inactiveBorderWidth
                                    border.color: entry.focused
                                        ? root.fade(root.themeColor(root.borderColor), root.borderOpacity)
                                        : root.fade(root.themeColor(root.inactiveBorderColor), root.inactiveBorderOpacity)
                                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Behavior on border.color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    Item {
                                        id: eThumb
                                        visible: root.showIcons
                                        width: root.iconBox
                                        height: root.iconBox
                                        x: root.horizontal ? (entry.width - width) / 2 : 10
                                        y: (root.horizontal && root.showLabels)
                                            ? (entry.height - height - eLabel.implicitHeight - 2) / 2
                                            : (entry.height - height) / 2

                                        // Font icon, coloured by the icon colour settings
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.horizontalCenterOffset: root.horizontal ? (entry.modelData.iconOffsetH ?? 0) : root.iconOffsetX
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: entry.modelData.glyph
                                            font.family: Theme.iconFont
                                            font.pixelSize: Math.round(root.iconSize * (entry.modelData.iconScale ?? 1))
                                            color: entry.iconCol
                                            Behavior on color { ColorAnimation { duration: 120 } }
                                        }
                                    }

                                    Text {
                                        id: eLabel
                                        visible: root.showLabels
                                        text: entry.modelData.label
                                        font.pixelSize: root.labelSize
                                        font.bold: true
                                        color: entry.labelCol
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                        elide: Text.ElideRight
                                        horizontalAlignment: root.horizontal ? Text.AlignHCenter : Text.AlignLeft
                                        x: root.horizontal
                                            ? 2
                                            : (root.showIcons ? eThumb.x + eThumb.width + 10 : 14)
                                        y: root.horizontal
                                            ? (root.showIcons
                                                ? eThumb.y + eThumb.height + 2
                                                : (entry.height - implicitHeight) / 2)
                                            : (entry.height - implicitHeight) / 2
                                        width: root.horizontal
                                            ? entry.width - 4
                                            : Math.max(0, entry.width - x - ((root.showKeyHints) ? 40 : 12))
                                    }

                                    Rectangle {
                                        visible: root.showKeyHints && !root.horizontal
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 20; height: 20; radius: 6
                                        color: root.fade(root.themeColor(root.keyHintBgColor), root.keyHintBgOpacity)

                                        Text {
                                            anchors.centerIn: parent
                                            text: entry.modelData.key.toUpperCase()
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.fade(root.themeColor(root.keyHintColor), root.keyHintOpacity)
                                        }
                                    }

                                    MouseArea {
                                        id: entryArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onEntered: if (root.hoverSelect) root.currentIndex = entry.index
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton) {
                                                root.openSettings()
                                                return
                                            }
                                            root.currentIndex = entry.index
                                            root.runAction(entry.modelData)
                                        }
                                    }

                                    Tip {
                                        id: entryTip
                                        allowed: root.showTooltips
                                        hovered: entryArea.containsMouse
                                        side: root.horizontal ? "below" : "left"
                                        text: entry.modelData.label
                                            + " (" + entry.modelData.key.toUpperCase() + ")"
                                            + " · right-click: settings"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- tooltip ------------------------------------------------------------
    component Tip: Rectangle {
        id: tp
        property string text: ""
        property bool allowed: false
        property bool hovered: false
        // Default cancels the panel's scale (menuSize / 100) so the tooltip
        // always renders at 12px.
        property real u: (100 / root.menuSize) * (root.tooltipScale / 100)
        property string family: Qt.application.font.family
        // left | below | belowStart | belowEnd | above
        property string side: "belowStart"
        property bool shown: false
        readonly property bool wanted: allowed && text !== "" && hovered

        onWantedChanged: {
            if (wanted) {
                tipDelay.restart()
            } else {
                tipDelay.stop()
                shown = false
            }
        }

        Timer {
            id: tipDelay
            interval: 450
            onTriggered: tp.shown = tp.wanted
        }

        z: 1000
        width: tipText.implicitWidth + 16 * u
        height: tipText.implicitHeight + 10 * u
        radius: 6 * u
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 1)
        border.width: 1
        border.color: Theme.alpha(Theme.text, 0.15)
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }

        x: side === "left" ? -width - 8 * u
         : side === "below" ? (parent.width - width) / 2
         : side === "belowEnd" ? parent.width - width
         : 0
        y: side === "left" ? (parent.height - height) / 2
         : side === "above" ? -height - 4 * u
         : parent.height + 4 * u

        Text {
            id: tipText
            anchors.centerIn: parent
            text: tp.text
            font.family: tp.family
            font.pixelSize: 12 * tp.u
            color: Theme.text
        }
    }
}
