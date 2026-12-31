import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell.Wayland

PanelWindow {
    id: main

    // ---- Resolution independence -----------------------------------------
    // ui  : vertical / general scale (1.0 at 1080p height). Heights, fonts, borders.
    // uiW : horizontal scale (1.0 at 1920px width). Every horizontal distance.
    readonly property real ui: Screen.height / 1080
    readonly property real uiW: Screen.width / 1920
    readonly property real screenW: Screen.width
    readonly property real refHeight: 500
    // ---- Settings spec ----------------------------------------------------
    // One entry per slider in the menu. To add an option:
    //   1. add it here, 2. add a matching `property real <key>` below,
    //   3. add a `SliderRow { key: "<key>" ... }` to the panel, 4. use it in the carousel.
    // mult/dec/unit only affect how the value is *displayed*.
    readonly property var numSpec: ({
        tileCount:          { min: 3,    max: 20,   def: 10,   step: 1,    dec: 0, mult: 1,   unit: "" },
        tileWidth:          { min: 0.3,  max: 2,    def: 1.0,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        tileHeight:         { min: 0.3,  max: 2,    def: 1.0,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        globalScale:        { min: 0.5,  max: 1.5,  def: 1.0,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        zoomScale:          { min: 0.3,  max: 1.2,  def: 0.4,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        edgeScale:          { min: 0.1,  max: 1.0,  def: 0.7,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        edgeSpacing:        { min: -200, max: 600,  def: 130,  step: 5,   dec: 0, mult: 1,   unit: " px" },
        edgeCurve:          { min: 1,    max: 4,    def: 1,    step: 0.25, dec: 2, mult: 1,   unit: "" },
        edgeFade:           { min: 0,    max: 1,    def: 1,    step: 0.05, dec: 0, mult: 100, unit: "%" },
        edgeFadeWidth:      { min: 0.05, max: 1,    def: 0.35, step: 0.05, dec: 0, mult: 100, unit: "%" },
        baseSpacing:        { min: -100,    max: 100,  def: 0,    step: 2,    dec: 0, mult: 1,   unit: " px" },
        laneSpacing:        { min: -400, max: 2000, def: 0,    step: 5,    dec: 0, mult: 1,   unit: " px" },
        skewFactor:         { min: -0.5, max: 0.5,  def: 0,    step: 0.05, dec: 2, mult: 1,   unit: "" },
        parallax:           { min: 0,    max: 1,    def: 1,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        shadowOpacity:      { min: 0,    max: 1,    def: 0.2,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        sizeCurve:          { min: 0.5,  max: 3,    def: 2.75, step: 0.25, dec: 2, mult: 1,   unit: "" },
        tiltAngle:          { min: -80,  max: 80,   def: -25,  step: 5,    dec: 0, mult: 1,   unit: "°" },
        tiltDepth:          { min: 1,    max: 8,    def: 3,    step: 0.5,  dec: 1, mult: 1,   unit: "×" },
        tiltCurve:          { min: 1,    max: 3,    def: 1.25, step: 0.25, dec: 2, mult: 1,   unit: "" },
        animDuration:       { min: 100,  max: 2000, def: 1000, step: 50,   dec: 0, mult: 1,   unit: " ms" },
        transitionDuration: { min: 0.2,  max: 3,    def: 1,    step: 0.1,  dec: 1, mult: 1,   unit: " s" },
        activeOpacity:      { min: 0.1,  max: 1,    def: 1.0,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        inactiveOpacity:    { min: 0,    max: 1,    def: 0.8,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        reactSensitivity:   { min: 0.2,  max: 4,    def: 1.0,  step: 0.1,  dec: 1, mult: 1,   unit: "×" },
        reactSmoothing:     { min: 0,    max: 1,    def: 0.8,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        glowAmount:         { min: 0,    max: 1,    def: 0.2,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        shakeAmount:        { min: 0,    max: 1,    def: 0,    step: 0.05, dec: 0, mult: 100, unit: "%" },
        bloomAmount:        { min: 0,    max: 1,    def: 0,    step: 0.05, dec: 0, mult: 100, unit: "%" },
        pulseAmount:        { min: 0,    max: 1,    def: 0.4,  step: 0.05, dec: 0, mult: 100, unit: "%" },
        dimAmount:          { min: 0,    max: 1,    def: 0.05, step: 0.05, dec: 0, mult: 100, unit: "%" }
    })
    readonly property var numKeys: Object.keys(numSpec)

    readonly property var boolDefaults: ({ shadowEnabled: false, reactiveEnabled: false })
    readonly property var boolKeys: Object.keys(boolDefaults)

    // Wallpaper change transition (passed to commands.sh -> awww)
    readonly property var transitions: ["none", "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "any", "outer", "random"]
    readonly property string transitionDefault: "outer"
    property string transition: transitionDefault

    readonly property var resizeModes: ["fill", "fit", "stretch", "center"]
    readonly property string resizeDefault: "fill"
    readonly property var layoutModes: ["horizontal", "vertical"]

    readonly property string layoutDefault: "horizontal"
    property string layoutMode: layoutDefault
    readonly property int lanesDefault: 1
    property int lanes: lanesDefault        // 1 or 2 rows (horizontal) / columns (vertical)
    property string resize: resizeDefault
    readonly property bool vertical: layoutMode === "vertical"
    // ---- Categories (subfolders of the wallpaper folder) -------------------
    property var categories: []          // "" = loose files in the root folder
    property string category: ""
    property string wantedCategory: ""   // last one you picked (saved)
    property string mainName: ""          // custom label for the Main category ("" = "Main")
    readonly property string wallpaperRoot: wallpaperPath.replace(/\/+$/, "")
    property string shownCategory: ""     // folder on screen (changes after the fade-out)
    readonly property string categoryDir: shownCategory === "" ? "" : encodeURIComponent(shownCategory) + "/"
    readonly property int categoryFade: 180   // ms, each direction

    function refreshCategories() {
        if (wallpaperPath === "" || categoryModel.status !== FolderListModel.Ready
                || rootModel.status !== FolderListModel.Ready) return
        var dirs = []
        for (var i = 0; i < categoryModel.count; i++)
            dirs.push(categoryModel.get(i, "fileName"))
        if (dirs.length === 0) { categories = []; setCategory(""); return }
        categories = rootModel.count > 0 ? [""].concat(dirs) : dirs
        setCategory(categories.indexOf(wantedCategory) >= 0 ? wantedCategory : categories[0])
    }
    function setCategory(name) {
        if (name === category) return
        category = name             // the name highlight moves right away
        list.catFade = 0
        fadeTimer.restart()
    }
    function pickCategory(name) {
        wantedCategory = name
        setCategory(name)
        saveState()
    }
    function stepCategory(d) {
        var n = categories.length
        if (n > 1) pickCategory(categories[(categories.indexOf(category) + d + n) % n])
    }
    // Length and scale along the scrolling direction
    readonly property real axisLen: vertical ? Screen.height : Screen.width
    readonly property real axisU: axisLen / 1920

    // tileCount follows config.json (number_of_pictures) until you change it in the menu.
    property real tileCount: configs.number_of_pictures
    // Scales the whole carousel (tiles, gaps, edge pull-in, tilt) around the screen center.
    property real globalScale: numSpec.globalScale.def
    property real tileWidth: numSpec.tileWidth.def     // screen-horizontal tile size multiplier
    property real tileHeight: numSpec.tileHeight.def   // screen-vertical tile size multiplier
    property real zoomScale: numSpec.zoomScale.def
    property real edgeScale: numSpec.edgeScale.def
    property real edgeSpacing: numSpec.edgeSpacing.def   // px @1920 wide, how far outer tiles are pulled inward
    property real edgeCurve: numSpec.edgeCurve.def       // 1 = linear, 2 = quadratic, 4 = only the very edge
    property real edgeFade: numSpec.edgeFade.def             // 0 = off, 1 = invisible at the border
    property real edgeFadeWidth: numSpec.edgeFadeWidth.def   // part of the center-to-border distance that fades
    // How tile size falls off from center to the screen edge: 1 = steady (linear), higher = stay big
    // longer then shrink near the edges, lower = shrink quickly near the center.
    property real sizeCurve: numSpec.sizeCurve.def
    property real baseSpacing: numSpec.baseSpacing.def   // px @1920 wide
    property real laneSpacing: numSpec.laneSpacing.def   // gap between rows / columns
    property real skewFactor: numSpec.skewFactor.def
    property real parallax: numSpec.parallax.def
    // 3D tilt: rotation around the vertical axis, growing toward the screen edges.
    property real tiltAngle: numSpec.tiltAngle.def       // degrees reached at the screen edge (negative = flips direction)
    property real tiltDepth: numSpec.tiltDepth.def       // camera distance in tile widths (lower = stronger perspective)
    property real tiltCurve: numSpec.tiltCurve.def       // 1 = linear with distance from center, higher = only near the edges
    property real shadowOpacity: numSpec.shadowOpacity.def
    property real activeOpacity: numSpec.activeOpacity.def       // selected tile
    property real inactiveOpacity: numSpec.inactiveOpacity.def   // all other tiles
    property real animDuration: numSpec.animDuration.def
    property real transitionDuration: numSpec.transitionDuration.def   // seconds, awww transition length
    property bool shadowEnabled: boolDefaults.shadowEnabled

    // Audio reactive wallpaper (rendered by reactive.qml, which reads settings.json)
    property bool reactiveEnabled: boolDefaults.reactiveEnabled
    property real reactSensitivity: numSpec.reactSensitivity.def
    property real reactSmoothing: numSpec.reactSmoothing.def
    property real glowAmount: numSpec.glowAmount.def
    property real shakeAmount: numSpec.shakeAmount.def
    property real bloomAmount: numSpec.bloomAmount.def
    property real pulseAmount: numSpec.pulseAmount.def
    property real dimAmount: numSpec.dimAmount.def

    // Not in the menu (yet)
    property int speed: 5000
    property color shadowColor: '#000000'
    property int shadowSize: 4      // how far the shadow spreads outside the tile

    property string wallpaperPath: configs.wallpaper_path.replace("$HOME", Quickshell.env("HOME"))
    property string cachePath: configs.cache_path.replace("$HOME", Quickshell.env("HOME"))

    // ---- Menu look ----------------------------------------------------------
    // Self-contained copy of the bits of Theme.qml the menu needs. It reads the same
    // files (palette + hub.json), so colours/radius/scale match the rest of the shell
    // without needing the Theme singleton to be importable from this folder.
    readonly property QtObject th: QtObject {
        property var palette: ({})
        property real bgAlpha: 0.7
        property real settingsScale: 1.0
        property real borderOpacity: 1.0
        property int radius: 10

        readonly property string fontFamily: "JetBrains Mono"
        readonly property string iconFont: "Symbols Nerd Font"
        readonly property int animFast: 120
        readonly property int animMed: 220
        readonly property int textSizeSection: 15
        readonly property int textSizeGroup: 12
        readonly property int textSizeBody: 11
        readonly property int textSizeSmall: 10

        function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

        readonly property color text: palette.text || "#ffffff"
        readonly property color textDim: palette.textDim || "#c2c2c2"
        readonly property color bgPanel: palette.bgPanel || "#050505"
        readonly property color accentSolid: palette.accent || "#ffffff"
        readonly property color accent: alpha(accentSolid, borderOpacity)
        readonly property color bgSolid: palette.bg || "#000000"
        readonly property color bg: alpha(bgSolid, bgAlpha)
    }

    // Shift + wheel over the settings panel changes this; saved in settings.json
    property real menuZoom: 1.0
    readonly property real menuZoomMin: 0.6
    readonly property real menuZoomMax: 2.0

    // Saved panel position (-1 = not saved yet, use the default spot)
    property real panelX: -1
    property real panelY: -1

    // Theme.settingsScale scales the whole menu, like it does for the settings window.
    // menuZoom is the extra Shift+wheel zoom on top of it (text, controls and panel size).
    readonly property real menuUi: ui * th.settingsScale * menuZoom

    function zoomMenu(delta) {
        var v = menuZoom + (delta > 0 ? 1 : -1) * 0.05 * Math.abs(delta) / 120
        menuZoom = parseFloat(Math.max(menuZoomMin, Math.min(menuZoomMax, v)).toFixed(3))
        saveTimer.restart()
    }
    Timer { id: saveTimer; interval: 300; onTriggered: main.saveState() }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/43pr/quickshell-theme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { main.th.palette = JSON.parse(text()) }
            catch (e) { console.warn("wallpaper picker: malformed quickshell-theme.json:", e) }
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const h = JSON.parse(text())
                if (typeof h.bgAlpha === "number") main.th.bgAlpha = Math.max(0, Math.min(1, h.bgAlpha))
                if (typeof h.settingsScale === "number") main.th.settingsScale = Math.max(0.6, Math.min(1.2, h.settingsScale))
                if (typeof h.borderOpacity === "number") main.th.borderOpacity = Math.max(0.1, Math.min(1, h.borderOpacity))
                if (typeof h.radius === "number") main.th.radius = Math.round(Math.max(0, Math.min(50, h.radius)))
            } catch (e) { console.warn("wallpaper picker: malformed hub.json:", e) }
        }
    }

    // ---- Settings state / helpers ----------------------------------------
    // ---- Folded menu sections (saved in settings.json as "collapsed": [...]) ----
    // Default for a new user: everything folded
    property var collapsedSections: ({
        layout: true, categories: true, edges: true, tilt3d: true, style: true,
        behavior: true, audio: true, change: true, tips: true
    })
    function isCollapsed(name) { return collapsedSections[name] === true }
    function toggleSection(name) {
        var c = Object.assign({}, collapsedSections)   // new object, so bindings update
        if (c[name]) delete c[name]
        else c[name] = true
        collapsedSections = c
        saveState()
    }

    property bool settingsOpen: false
    function openSettings() { settingsOpen = true }
    function closeSettings() { settingsOpen = false }
    function toggleSettings() { settingsOpen = !settingsOpen }

    // Keyboard focus follows the settings panel: while it is open the panel's focus
    // scope owns the keys (so Enter / arrows never act on the carousel behind it),
    // and when it closes the carousel gets them back. Deferred one tick so the panel
    // is already visible when it receives focus.
    onSettingsOpenChanged: Qt.callLater(function () {
        if (main.settingsOpen) panelScope.forceActiveFocus()
        else list.forceActiveFocus()
    })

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

    function defOf(key) { return key === "tileCount" ? configs.number_of_pictures : numSpec[key].def }

    readonly property bool modified:
        numKeys.some(k => Math.abs(main[k] - defOf(k)) > 1e-6)
        || boolKeys.some(k => main[k] !== boolDefaults[k])
        || transition !== transitionDefault
        || resize !== resizeDefault
        || layoutMode !== layoutDefault
        || lanes !== lanesDefault
        || mainName !== ""

    function snap(key, v) {
        var s = numSpec[key]
        var q = Math.round((v - s.min) / s.step) * s.step + s.min
        q = Math.max(s.min, Math.min(s.max, q))
        return parseFloat(q.toFixed(4))
    }
    function setNumber(key, v) { main[key] = snap(key, v) }
    function toggleSetting(key) {
        main[key] = !main[key]
        saveState()
        if (key === "reactiveEnabled") applyReactive()
    }
    function applyReactive() {
        Quickshell.execDetached(["bash", Quickshell.shellPath("reactive.sh"),
            main.reactiveEnabled ? "start" : "stop"])
    }

    function fmtValue(key, v) {
        var s = numSpec[key]
        return (v * s.mult).toFixed(s.dec) + s.unit
    }
    // Re-applies the current wallpaper with the selected fit mode: no transition, no theme re-run.
    function applyResizeLive() {
        Quickshell.execDetached(["bash", "-c",
            'f="$HOME/.cache/43pr/last-wallpaper"; [ -f "$f" ] || exit 0; exec bash "$1" "$(cat "$f")" none 0 notheme "$2"',
            "_", Quickshell.shellPath("commands.sh"), main.resize])
    }
    // Note: menuZoom and the panel position are deliberately not reset here.
    function resetAll() {
        numKeys.forEach(k => main[k] = defOf(k))
        boolKeys.forEach(k => main[k] = boolDefaults[k])
        transition = transitionDefault
        resize = resizeDefault
        layoutMode = layoutDefault
        lanes = lanesDefault
        mainName = ""
        applyResizeLive()
        applyReactive()
        saveState()
    }

    // Only values that differ from the defaults are written, so edits to
    // config.json (e.g. number_of_pictures) keep working until you override them.
    function saveState() {
        var s = {}
        numKeys.forEach(k => { if (Math.abs(main[k] - defOf(k)) > 1e-6) s[k] = main[k] })
        boolKeys.forEach(k => { if (main[k] !== boolDefaults[k]) s[k] = main[k] })
        if (transition !== transitionDefault) s.transition = transition
        if (resize !== resizeDefault) s.resize = resize
        if (layoutMode !== layoutDefault) s.layoutMode = layoutMode
        if (lanes !== lanesDefault) s.lanes = lanes
        if (Math.abs(menuZoom - 1) > 1e-6) s.menuZoom = menuZoom
        if (panelX >= 0 && panelY >= 0) { s.panelX = panelX; s.panelY = panelY }
        if (wantedCategory !== "") s.category = wantedCategory
        if (mainName !== "") s.mainName = mainName
        s.collapsed = Object.keys(collapsedSections)
        stateFile.setText(JSON.stringify(s))
    }

    FileView {
        id: stateFile
        path: Quickshell.shellPath("settings.json")
        printErrors: false

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                main.numKeys.forEach(k => { if (typeof s[k] === "number") main[k] = main.snap(k, s[k]) })
                main.boolKeys.forEach(k => { if (typeof s[k] === "boolean") main[k] = s[k] })
                if (typeof s.transition === "string" && main.transitions.indexOf(s.transition) >= 0)
                    main.transition = s.transition
                if (typeof s.resize === "string" && main.resizeModes.indexOf(s.resize) >= 0)
                    main.resize = s.resize
                if (main.layoutModes.indexOf(s.layoutMode) >= 0)
                    main.layoutMode = s.layoutMode
                if (s.lanes === 1 || s.lanes === 2)
                    main.lanes = s.lanes
                if (typeof s.menuZoom === "number")
                    main.menuZoom = Math.max(main.menuZoomMin, Math.min(main.menuZoomMax, s.menuZoom))
                if (typeof s.panelX === "number" && typeof s.panelY === "number") {
                    main.panelX = s.panelX
                    main.panelY = s.panelY
                }
                if (typeof s.category === "string") main.wantedCategory = s.category
                if (typeof s.mainName === "string") main.mainName = s.mainName
                if (Array.isArray(s.collapsed)) {
                    var folded = {}
                    s.collapsed.forEach(k => { if (typeof k === "string") folded[k] = true })
                    main.collapsedSections = folded
                }
                Qt.callLater(main.refreshCategories)
                Qt.callLater(panel.place)
            } catch (e) {
                console.warn("wallpaper picker: could not read saved settings:", e)
            }
        }
    }
    // -----------------------------------------------------------------------

    // ---- Launch animation -------------------------------------------------
    property int introDuration: 300
    property real introScale: 0.94
    property real introRise: 24
    property real intro: 0
    property real fade: 0

    NumberAnimation on intro {
        from: 0
        to: 1
        duration: main.introDuration
        easing.type: Easing.OutCubic
        running: true
    }

    NumberAnimation on fade {
        from: 0
        to: 1
        duration: main.introDuration
        easing.type: Easing.InOutQuad
        running: true
    }
    // -----------------------------------------------------------------------

    property bool showEmpty: false
    readonly property bool looksEmpty: wallpaperPath !== ""
                                       && folderModel.status === FolderListModel.Ready
                                       && folderModel.count === 0

    onLooksEmptyChanged: {
        if (looksEmpty) {
            emptyDelay.restart()
        } else {
            emptyDelay.stop()
            showEmpty = false
        }
    }

    implicitHeight: Screen.height
    implicitWidth: Screen.width
    color: "transparent"
    aboveWindows: true
    exclusionMode: "Ignore"
    exclusiveZone: 1
    WlrLayershell.namespace: "wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Component.onCompleted: Quickshell.execDetached(["bash", Quickshell.shellPath("cache.sh"), Quickshell.shellDir])

    FileView {
        path: Quickshell.shellPath("config.json")
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: configs
            property string wallpaper_path
            property string cache_path
            property int number_of_pictures
            property string border_color
            property int cache_batch_size
        }
    }

    FolderListModel {
        id: folderModel
        folder: "file://" + main.wallpaperRoot
                + (main.shownCategory === "" ? "" : "/" + encodeURIComponent(main.shownCategory))
        showDirs: false
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.mp4", "*.mkv", "*.webm", "*.mov"]
        sortField: FolderListModel.Name
    }

    FolderListModel {
        id: rootModel
        folder: "file://" + main.wallpaperRoot
        showDirs: false
        nameFilters: folderModel.nameFilters
        onStatusChanged: Qt.callLater(main.refreshCategories)
        onCountChanged: Qt.callLater(main.refreshCategories)
    }

    FolderListModel {
        id: categoryModel
        folder: "file://" + main.wallpaperRoot
        showFiles: false
        showDirs: true
        showDotAndDotDot: false
        sortField: FolderListModel.Name
        onStatusChanged: Qt.callLater(main.refreshCategories)
        onCountChanged: Qt.callLater(main.refreshCategories)
    }

    Timer {
        id: fadeTimer
        interval: main.categoryFade
        onTriggered: {
            if (main.shownCategory === main.category) {   // switched back mid-fade
                if (!switchTimer.running) list.catFade = 1
                return
            }
            list.switching = true
            list.userMoved = false
            list.ready = false
            list.selectedLane = 0
            main.shownCategory = main.category
            switchTimer.restart()
        }
    }

    Timer {
        id: switchTimer
        interval: 80
        repeat: true
        onTriggered: if (folderModel.status === FolderListModel.Ready) {
            stop()
            list.switching = false
            if (!fadeTimer.running) list.catFade = 1
        }
    }

    // Click on empty space: close the menu if it is open, otherwise quit.
    // Right-click anywhere opens / closes the menu.
    // Wheel anywhere (outside the settings panel) scrolls the wallpapers.
    MouseArea {
        id: outsideClickArea
        anchors.fill: parent
        z: 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) main.toggleSettings()
            else if (main.settingsOpen) main.closeSettings()
            else Qt.quit()
        }
    }

    // Catches the wheel everywhere, including gaps between tiles.
    // NoButton lets clicks and hover pass through to the tiles.
    MouseArea {
        anchors.fill: parent
        z: 2    // above the list (1), below the settings panel (50)
        acceptedButtons: Qt.NoButton
        onWheel: wheel => list.wheelScroll(wheel)
    }

    Timer {
        id: emptyDelay
        interval: 300
        onTriggered: main.showEmpty = main.looksEmpty
    }

    Column {
        id: emptyState
        anchors.centerIn: parent
        spacing: 10 * main.ui
        z: 2
        visible: main.showEmpty
        opacity: main.fade

        Text {
            text: "No wallpapers found"
            color: "#ffffff"
            font.pixelSize: 22 * main.ui
            font.bold: true
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Text {
            text: "Add images to:"
            color: "#aaaaaa"
            font.pixelSize: 13 * main.ui
            anchors.horizontalCenter: parent.horizontalCenter
        }

        TextEdit {
            id: pathText
            text: main.wallpaperPath
            color: "#dddddd"
            font.pixelSize: 14 * main.ui
            readOnly: true
            selectByMouse: true
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    Item {
        id: categoryBar
        readonly property real gap: 100 * main.ui      // horizontal distance from center to sides
        readonly property real rise: 22 * main.ui     // how much higher the selected one sits
        readonly property real nameWidth: 100 * main.ui
        readonly property real angle: 0               // horizontal
        readonly property string font: "Bebas Neue"
        readonly property int count: main.categories.length
        readonly property int current: Math.max(0, main.categories.indexOf(main.category))

        // Endless position: it keeps counting up / down, and wraps with mod()
        property int turn: 0
        property real pos: turn                       // animated version of turn
        property bool ready: false                    // no sliding on startup
        Behavior on pos {
            enabled: categoryBar.ready
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }

        function mod(a, m) { return ((a % m) + m) % m }

        // Rotates to the selected category, taking the shortest way around
        function follow() {
            if (count === 0) return
            let d = mod(current - mod(turn, count), count)
            if (d > count / 2) d -= count
            turn += d
            ready = true
        }
        onCurrentChanged: Qt.callLater(follow)
        onCountChanged: Qt.callLater(follow)

        visible: count > 0
        opacity: main.fade
        z: 5
        width: 2 * gap + nameWidth + 40 * main.ui
        height: 70 * main.ui
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24 * main.ui

        // Keeps clicks between names from closing the picker
        MouseArea {
            anchors.fill: parent
            property real acc: 0
            onWheel: wheel => {
                acc += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                while (Math.abs(acc) >= 120) {
                    const dir = acc > 0 ? -1 : 1
                    main.stepCategory(dir)
                    acc += dir * 120
                }
            }
        }

        // 3 visible names, plus one hidden on each side to fade in / out
        Repeater {
            model: 5
            delegate: Text {
                id: cat
                required property int index
                readonly property int virtualIndex: Math.round(categoryBar.pos) + index - 2
                readonly property real offset: virtualIndex - categoryBar.pos   // 0 = center
                readonly property real dist: Math.abs(offset)
                readonly property string name: categoryBar.count > 0
                    ? (main.categories[categoryBar.mod(virtualIndex, categoryBar.count)] ?? "") : ""

                text: name === "" ? (main.mainName.trim() || "Main") : name
                width: categoryBar.nameWidth
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                // Each step is a quarter turn: top -> side -> bottom (hidden)
                readonly property real turnAngle: offset * Math.PI / 2
                x: categoryBar.width / 2 - width / 2 + Math.sin(turnAngle) * categoryBar.gap
                y: 8 * main.ui + (1 - Math.cos(turnAngle)) * categoryBar.rise
                z: 2 - dist
                transformOrigin: Item.Center
                rotation: categoryBar.angle
                scale: 1 + 0.25 * Math.max(0, 1 - dist)
                opacity: categoryBar.count === 1 ? (dist < 0.5 ? 1 : 0)
                         : dist <= 1 ? 1 - 0.4 * dist
                         : 0.6 * Math.max(0, 2 - dist)
                visible: opacity > 0
                color: "#ffffff"
                style: Text.Raised
                styleColor: "#cc000000"
                font.family: categoryBar.font
                font.pixelSize: 14 * main.ui
                font.letterSpacing: 2 * main.ui

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const picked = cat.name
                        categoryBar.turn = cat.virtualIndex   // slide from the side you clicked
                        main.pickCategory(picked)
                    }
                }
            }
        }
    }
    ListView {
        id: list

        // The list is wider than the screen ("overscan") so edge tiles that are pulled
        // toward the center are not hidden while their slot is still off-screen.
        // The window clips whatever is really off-screen. Symmetric => same center.
        readonly property real overscan: Math.abs(main.edgeSpacing) * main.axisU + tileLen
        width: main.vertical ? stripCross : main.axisLen + 2 * overscan
        height: main.vertical ? main.axisLen + 2 * overscan : stripCross
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        z: 1
        focus: true
        orientation: main.vertical ? ListView.Vertical : ListView.Horizontal
        spacing: main.baseSpacing * main.axisU
        clip: false
        cacheBuffer: tileLen
        boundsBehavior: Flickable.StopAtBounds

        // ---- Infinite loop ---------------------------------------------------
        // The list shows the wallpapers repeated `reps` times (an odd number, so there is a
        // "middle copy"). `index` is therefore a *virtual* index; the real wallpaper is
        // index % n. Before every move the view is silently shifted by whole copies so it
        // always sits near the middle copy. Copies look identical, so the shift is invisible
        // and the strip never reaches an end.
        readonly property int n: folderModel.count          // real wallpapers
        function gcd(a, b) { return b === 0 ? a : gcd(b, a % b) }
        // cells per copy: shifting by nc cells shifts the wallpaper index by a multiple of n
        readonly property int nc: n > 0 ? Math.round(n / gcd(n, main.lanes)) : 0
        readonly property int halfVisible: Math.ceil(viewportCenter / Math.max(1, step)) + 2
        readonly property int sideCopies: nc > 0 ? Math.ceil(halfVisible / nc) + 1 : 0
        readonly property int reps: 2 * sideCopies + 1
        readonly property int midStart: sideCopies * nc
        property bool switching: false
        model: !switching && nc > 0 ? nc * reps : 0
        // ---------------------------------------------------------------------

        // Launch animation (fade + subtle scale-up + small rise) combined with the global scale.
        property real catFade: 1
        Behavior on catFade { NumberAnimation { duration: main.categoryFade; easing.type: Easing.InOutQuad } }
        opacity: main.fade * catFade
        scale: main.globalScale * (main.introScale + (1 - main.introScale) * main.intro)
        transformOrigin: Item.Center
        transform: Translate { y: (1 - main.intro) * main.introRise * main.ui }

        property int selectedIndex: 0   // highlighted tile (hover or keyboard), virtual index
        property int selectedLane: 0    // which row / column of the selected cell
        property int scrollIndex: 0     // tile the strip is centered on, virtual index

        readonly property real tileCross: main.refHeight * main.ui
                                          * (main.vertical ? main.tileWidth : main.tileHeight)   // across the strip
        readonly property real laneGap: main.laneSpacing * (main.vertical ? main.uiW : main.ui)
        // size of one row / column across the strip (== tileCross when lanes is 1)
        readonly property real laneCross: Math.max(1, tileCross / main.lanes)
        // total space across the strip, grows with the gap
        readonly property real stripCross: tileCross + Math.max(0, laneGap) * (main.lanes - 1)
        // tileCount tiles fill the screen along the scrolling direction
        readonly property real tileLen: Math.max(1, (main.axisLen / Math.max(1, main.tileCount)
                                                     - (10 + main.baseSpacing) * main.axisU)
                                                    * (main.vertical ? main.tileHeight : main.tileWidth))   // along the strip

        readonly property real viewportCenter: (main.vertical ? height : width) / 2
        readonly property real falloffRadius: main.axisLen / 2

        readonly property real step: tileLen + main.baseSpacing * main.axisU
        readonly property real sideMargin: Math.max(0, viewportCenter - tileLen / 2)
        readonly property real pos: main.vertical ? contentY : contentX
        property bool ready: false
        property bool userMoved: false
        property bool jumping: false
        property real lastMouseX: -1
        property real lastMouseY: -1
        property real wheelAcc: 0

        leftMargin: main.vertical ? 0 : sideMargin
        rightMargin: main.vertical ? 0 : sideMargin
        topMargin: main.vertical ? sideMargin : 0
        bottomMargin: main.vertical ? sideMargin : 0

        function setPos(v) {
            if (main.vertical) contentY = v
            else contentX = v
        }

        // Reset the unused axis when the direction changes
        function relayout() {
            jumping = true
            if (main.vertical) contentX = 0
            else contentY = 0
            forceLayout()
            jumping = false
            recenter()
        }

        Connections {
            target: main
            function onVerticalChanged() { Qt.callLater(list.relayout) }
            function onLanesChanged() {
                list.selectedLane = Math.min(list.selectedLane, main.lanes - 1)
                Qt.callLater(list.reanchor)
            }
        }

        function mod(a, m) { return ((a % m) + m) % m }
        function centerX(i) { return i * step - sideMargin }

        function centerOnStart() {
            if (userMoved || n <= 0 || main.tileCount <= 0) return
            selectedIndex = midStart + Math.floor((nc - 1) / 2)
            selectedLane = 0
            scrollIndex = selectedIndex
            jumping = true                      // never animate this initial placement
            setPos(centerX(scrollIndex))
            jumping = false
            ready = true
        }

        // The model was rebuilt (settings changed the number of copies): keep the same
        // wallpapers selected/centered, but move them into the new middle copy.
        function reanchor() {
            if (n <= 0) return
            selectedIndex = midStart + mod(selectedIndex, nc)
            scrollIndex = midStart + mod(scrollIndex, nc)
            jumping = true
            setPos(centerX(scrollIndex))
            jumping = false
        }

        // Called when tile size / spacing / overscan change (e.g. from the settings menu):
        // keeps the centered tile centered, without animating.
        function recenter() {
            if (count <= 0 || main.tileCount <= 0) return
            if (!userMoved) { centerOnStart(); return }
            jumping = true
            setPos(centerX(scrollIndex))
            jumping = false
        }

        // Shifts the view (and indices) by whole copies so the center tile sits in the middle
        // copy. Invisible, because every copy shows the same wallpapers in the same order.
        function normalize() {
            if (n <= 0 || step <= 0) return
            const c = Math.round((pos + sideMargin) / step)
            const k = Math.floor((c - midStart) / nc)
            if (k === 0) return
            const shift = k * nc
            jumping = true
            setPos(pos - shift * step) 
            selectedIndex = selectedIndex - shift
            scrollIndex = scrollIndex - shift
            jumping = false
        }

        function activateCurrent() {
            if (n <= 0) return
            Quickshell.execDetached(["bash", Quickshell.shellPath("commands.sh"),
                folderModel.get(mod(selectedIndex * main.lanes + selectedLane, n), "filePath"),
                main.transition, String(main.transitionDuration), "", main.resize])
            Qt.quit()
        }

        function moveSelection(delta, speedMultiplier) {
            if (n <= 0) return
            normalize()
            anim.velocity = main.speed * speedMultiplier
            const next = selectedIndex + delta
            selectedIndex = next
            scrollIndex = next
            setPos(centerX(next))
        }

        // Shared by the background, the strip and every tile, so the wheel works
        // wherever the cursor is. One wheel notch (120) = one tile, so it also loops.
        // Falls back to the horizontal axis for tilt wheels / touchpads.
        function wheelScroll(wheel) {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            userMoved = true
            wheelAcc += d
            while (Math.abs(wheelAcc) >= 120) {
                const dir = wheelAcc > 0 ? -1 : 1
                moveSelection(dir, 1)
                wheelAcc += dir * 120
            }
            wheel.accepted = true
        }

        onCountChanged: {
            if (count <= 0) return
            if (!userMoved) centerOnStart()
            else reanchor()
        }
        onWidthChanged: Qt.callLater(recenter)
        onHeightChanged: Qt.callLater(recenter)
        onTileLenChanged: Qt.callLater(recenter)
        onStepChanged: Qt.callLater(recenter)

        Behavior on contentX {
            enabled: list.ready && !list.jumping
            SmoothedAnimation { id: anim; property real velocity: main.speed; duration: main.animDuration }
        }
        Behavior on contentY {
            enabled: list.ready && !list.jumping
            SmoothedAnimation { duration: main.animDuration }
        }
        delegate: Item {
            id: delegateItem
            width: main.vertical ? list.stripCross : list.tileLen
            height: main.vertical ? list.tileLen : list.stripCross

            // `index` is the virtual *cell* index; a cell holds `main.lanes` tiles across the strip.
            readonly property int cell: index
            readonly property bool cellActive: cell === list.selectedIndex

            readonly property real baseCenter: (main.vertical ? y - list.contentY : x - list.contentX) + list.tileLen / 2
            readonly property real distance: Math.abs(baseCenter - list.viewportCenter)
            readonly property real fraction: Math.min(1, distance / list.falloffRadius)
            readonly property real compression: Math.pow(fraction, main.edgeCurve)
            readonly property real edgeOffset: {
                const amount = main.edgeSpacing * main.axisU * compression
                return baseCenter < list.viewportCenter ? amount : -amount
            }
            readonly property real drawnCenter: baseCenter + edgeOffset
            readonly property real drawnFraction: Math.min(1, Math.abs(drawnCenter - list.viewportCenter) / list.falloffRadius)
            readonly property real scaleFactor:
                main.zoomScale + (main.edgeScale - main.zoomScale) * Math.pow(drawnFraction, main.sizeCurve)
            readonly property real fadeFactor: {
                if (!(main.edgeFade > 0)) return 1
                const w = main.edgeFadeWidth > 0 ? main.edgeFadeWidth : 0.35
                const t = Math.max(0, Math.min(1, (drawnFraction - (1 - w)) / w))
                return 1 - main.edgeFade * t * t * (3 - 2 * t)
            }

            // Size of every tile in this cell (all lanes share it)
            readonly property real contentW: main.vertical ? list.laneCross * Math.min(1, scaleFactor)
                                                           : list.tileLen * scaleFactor
            readonly property real contentH: main.vertical ? list.tileLen * scaleFactor
                                                           : list.laneCross * Math.min(1, scaleFactor)

            // ---- 3D tilt ---------------------------------------------------
            readonly property real tiltRad: (drawnCenter < list.viewportCenter ? -1 : 1)
                                            * main.tiltAngle * Math.pow(drawnFraction, main.tiltCurve) * Math.PI / 180
            readonly property matrix4x4 tiltMatrix: {
                const a = tiltRad
                if (Math.abs(a) < 1e-4) return Qt.matrix4x4()
                const c = Math.cos(a), sn = Math.sin(a)
                const cx = contentW / 2, cy = contentH / 2
                const d = Math.max(1, (main.vertical ? contentH : contentW) * main.tiltDepth)
                if (main.vertical)
                    return Qt.matrix4x4(
                        1, cx * sn / d,     -cx * c / d,     -cx * sn * cy / d,
                        0, c + cy * sn / d, sn - cy * c / d, cy * (1 - c) - cy * cy * sn / d,
                        0, 0,               1,               0,
                        0, sn / d,          -c / d,          1 - sn * cy / d)
                return Qt.matrix4x4(
                    c + cx * sn / d, 0, sn - cx * c / d, cx * (1 - c) - cx * cx * sn / d,
                    cy * sn / d,     1, -cy * c / d,     -cy * sn * cx / d,
                    0,               0, 1,               0,
                    sn / d,          0, -c / d,          1 - sn * cx / d)
            }

            z: cellActive ? 1000 : Math.round(scaleFactor * 100)

            Repeater {
                model: main.lanes

                delegate: Item {
                    id: content
                    required property int index
                    readonly property int lane: index
                    // keeps the rows / columns centered, also with a negative gap
                    readonly property real laneStart:
                        (list.stripCross - main.lanes * list.laneCross - (main.lanes - 1) * list.laneGap) / 2
                        + lane * (list.laneCross + list.laneGap)

                    // `cell * lanes + lane` is the virtual wallpaper index; the real one is that % n.
                    readonly property int realIndex: list.n > 0 ? (delegateItem.cell * main.lanes + lane) % list.n : 0
                    readonly property string fileName: folderModel.get(realIndex, "fileName") || ""
                    readonly property string filePath: folderModel.get(realIndex, "filePath") || ""

                    readonly property bool active: delegateItem.cellActive && lane === list.selectedLane
                    readonly property bool isGif: fileName.toLowerCase().endsWith(".gif")
                    readonly property bool isVideo: /\.(mp4|mkv|webm|mov)$/i.test(fileName)
                    property bool videoArmed: false
                    onActiveChanged: {
                        if (active && isVideo) videoDelay.restart()
                        else { videoDelay.stop(); videoArmed = false }
                    }
                    Timer { id: videoDelay; interval: 250; onTriggered: content.videoArmed = true }

                    z: active ? 1 : 0
                    opacity: delegateItem.fadeFactor
                    width: delegateItem.contentW
                    height: delegateItem.contentH
                    x: main.vertical ? laneStart + (list.laneCross - width) / 2
                                     : (delegateItem.width - width) / 2 + delegateItem.edgeOffset
                    y: main.vertical ? (delegateItem.height - height) / 2 + delegateItem.edgeOffset
                                     : laneStart + (list.laneCross - height) / 2
                    transform: Matrix4x4 { matrix: delegateItem.tiltMatrix }

                    // Antialiasing for tilted tiles: draw into a texture with a transparent border
                    Item {
                        id: smoother
                        // room for the shadow and the skew, so nothing gets cut off
                        readonly property int pad: Math.ceil(main.shadowSize * 1.5 * main.ui
                            + Math.abs(main.skewFactor) * Math.max(content.width, content.height)) + 2
                        anchors.fill: parent
                        anchors.margins: -pad
                        layer.enabled: main.tiltAngle !== 0 || main.skewFactor !== 0
                        layer.smooth: true

                    Item {
                        anchors.fill: parent
                        anchors.margins: smoother.pad

                    // Hollow rings around the tile, fading outwards (nothing is drawn behind the image)
                    Item {
                        id: shadow
                        anchors.fill: parent
                        visible: main.shadowEnabled
                        transform: Shear { xFactor: main.vertical ? 0 : main.skewFactor; yFactor: main.vertical ? main.skewFactor : 0 }

                        readonly property int ringWidth: Math.max(1, Math.round(main.ui))

                        Repeater {
                            model: main.shadowSize
                            delegate: Rectangle {
                                required property int index
                                readonly property real strength: 1 - index / main.shadowSize

                                anchors.fill: parent
                                anchors.margins: -(index + 1) * shadow.ringWidth
                                color: "transparent"
                                border.width: shadow.ringWidth
                                border.color: Qt.rgba(main.shadowColor.r, main.shadowColor.g, main.shadowColor.b,
                                                      main.shadowOpacity * strength * strength)
                            }
                        }
                    }

                    Text {
                        id: alt
                        text: ""
                        color: configs.border_color
                        anchors.centerIn: parent
                        font.pixelSize: 16 * main.ui
                        transform: Shear { xFactor: main.vertical ? 0 : main.skewFactor; yFactor: main.vertical ? main.skewFactor : 0 }
                    }
                    Item {
                        id: frame
                        anchors.fill: parent
                        clip: true
                        layer.enabled: main.parallax > 0
                        layer.smooth: true
                        transform: Shear { xFactor: main.vertical ? 0 : main.skewFactor; yFactor: main.vertical ? main.skewFactor : 0 }

                        // -1 .. 1 : where this tile sits relative to the screen center
                        readonly property real offset: Math.max(-1, Math.min(1,
                            (delegateItem.drawnCenter - list.viewportCenter) / list.falloffRadius))
                        readonly property real extraW: main.vertical ? 0 : width * main.parallax
                        readonly property real extraH: main.vertical ? height * main.parallax : 0

                        Item {
                            x: -frame.extraW * (1 + frame.offset) / 2
                            y: -frame.extraH * (1 + frame.offset) / 2
                            width: frame.width + frame.extraW
                            height: frame.height + frame.extraH

                            Image {
                                id: img
                                anchors.fill: parent
                                opacity: content.active ? main.activeOpacity : main.inactiveOpacity
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                                source: content.fileName !== "" ? "file://" + main.cachePath + main.categoryDir + content.fileName : ""
                                sourceSize.width: (main.vertical ? list.laneCross : list.tileLen)
                                                  * (main.vertical ? 1 : main.zoomScale) * Math.max(1, main.globalScale)
                                sourceSize.height: (main.vertical ? list.tileLen : list.laneCross)
                                                   * (main.vertical ? main.zoomScale : 1) * Math.max(1, main.globalScale)

                                Timer {
                                    id: retryTimer
                                    interval: 1000
                                    repeat: false
                                    onTriggered: { const s = img.source; img.source = ""; img.source = s }
                                }

                                onStatusChanged: {
                                    if (status === Image.Error) { alt.text = "Caching"; retryTimer.start() }
                                    else if (status === Image.Ready) alt.text = ""
                                }
                            }
                            AnimatedImage {
                                id: gifImage
                                anchors.fill: parent
                                source: (content.isGif && content.active) ? "file://" + content.filePath : ""
                                visible: status === AnimatedImage.Ready
                                playing: visible
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                smooth: true
                            }
                            AnimatedImage {
                                id: videoPreview
                                anchors.fill: parent
                                source: content.videoArmed
                                        ? "file://" + main.cachePath + main.categoryDir + content.fileName + ".preview.gif" : ""
                                visible: status === AnimatedImage.Ready
                                playing: visible
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                smooth: true
                            }
                        }
                    }
                    Rectangle {
                        z: 10
                        anchors.fill: parent
                        visible: content.active
                        color: "transparent"
                        opacity: 0.3
                        border.width: 1
                        border.color: "white"
                        transform: Shear { xFactor: main.vertical ? 0 : main.skewFactor; yFactor: main.vertical ? main.skewFactor : 0 }
                    }

                    }   // end of tile body
                    }   // end of smoother

                    MouseArea {
                        anchors.fill: parent
                        z: 20
                        hoverEnabled: list.ready
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        function select() {
                            list.selectedIndex = delegateItem.cell
                            list.selectedLane = content.lane
                        }
                        onPositionChanged: function(mouse) {
                            const p = mapToItem(null, mouse.x, mouse.y)
                            if (p.x === list.lastMouseX && p.y === list.lastMouseY) return
                            list.lastMouseX = p.x
                            list.lastMouseY = p.y
                            list.userMoved = true
                            select()
                        }
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) main.toggleSettings()
                            else { select(); list.activateCurrent() }
                        }
                        onWheel: function(wheel) { list.wheelScroll(wheel) }
                    }
                }
            }
        }

        Keys.onPressed: function(event) {
            const fast = event.isAutoRepeat ? 2 : 1
            let dir = 0
            switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Left:
            case Qt.Key_A:
                dir = -1
                break
            case Qt.Key_Down:
            case Qt.Key_Right:
            case Qt.Key_D:
                dir = 1
                break
            case Qt.Key_Q:
            case Qt.Key_E:
                main.stepCategory(event.key === Qt.Key_Q ? -1 : 1)
                event.accepted = true
                return
            case Qt.Key_Tab:
                main.stepCategory(1)
                event.accepted = true
                return
            case Qt.Key_Backtab:
                main.stepCategory(-1)
                event.accepted = true
                return
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                if (count > 0) activateCurrent()
                event.accepted = true
                return
            case Qt.Key_W:
            case Qt.Key_Escape:
                if (main.settingsOpen) main.closeSettings()
                else Qt.quit()
                event.accepted = true
                return
            default:
                return
            }

            const sideKey = event.key === Qt.Key_Left || event.key === Qt.Key_Right
                            || event.key === Qt.Key_A || event.key === Qt.Key_D
            // With several lanes, the keys that point across the strip switch lane
            const acrossKey = main.lanes > 1 && (main.vertical ? sideKey : !sideKey)
            userMoved = true
            if (acrossKey) selectedLane = Math.max(0, Math.min(main.lanes - 1, selectedLane + dir))
            else moveSelection(dir, fast)
            event.accepted = true
        }
    }
    Rectangle {
        id: panel
        readonly property real u: main.menuUi
        z: 50
        width: 340 * u
        height: Math.min(Screen.height * 0.88, 720 * u)
        // x / y are set by place() (saved position or default spot), not bound,
        // because dragging breaks a binding anyway.
        radius: main.th.radius * u
        color: main.th.bg
        border.width: 1
        border.color: main.th.alpha(main.th.text, 0.12)
        opacity: main.settingsOpen ? 1 : 0
        // visible as soon as it opens (not only once the fade has started) so it
        // can take keyboard focus right away
        visible: main.settingsOpen || opacity > 0
        scale: main.settingsOpen ? 1 : 0.96
        transformOrigin: Item.TopRight
        Behavior on opacity { NumberAnimation { duration: main.th.animMed } }
        Behavior on scale { NumberAnimation { duration: main.th.animMed; easing.type: Easing.OutCubic } }

        // Saved position (clamped to the screen) or the default spot at the right edge.
        function place() {
            var maxX = Math.max(0, Screen.width - width)
            var maxY = Math.max(0, Screen.height - height)
            if (main.panelX >= 0 && main.panelY >= 0) {
                x = Math.max(0, Math.min(maxX, main.panelX))
                y = Math.max(0, Math.min(maxY, main.panelY))
            } else {
                x = Screen.width - width - 12 * u
                y = (Screen.height - height) / 2
            }
        }
        onWidthChanged: place()    // keeps it on screen when the zoom changes its size
        onHeightChanged: place()
        Component.onCompleted: place()

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => {
                if (wheel.modifiers & Qt.ShiftModifier)
                    main.zoomMenu(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x)
                wheel.accepted = true
            }
        }

        FocusScope {
            id: panelScope
            anchors.fill: parent

            Keys.onEscapePressed: main.closeSettings()

            // Fallback keys, only reached when the focused control did not handle the
            // key (or nothing is focused yet): scrolling. Tab / Shift+Tab are
            // deliberately NOT handled here so Qt's focus chain moves between controls.
            Keys.onPressed: function (event) {
                var maxY = Math.max(0, flick.contentHeight - flick.height)
                var step = 48 * panel.u
                var page = flick.height * 0.9
                var dy = 0

                switch (event.key) {
                case Qt.Key_Down:     dy = step;  break
                case Qt.Key_Up:       dy = -step; break
                case Qt.Key_PageDown: dy = page;  break
                case Qt.Key_PageUp:   dy = -page; break
                case Qt.Key_Home:     flick.contentY = 0;    event.accepted = true; return
                case Qt.Key_End:      flick.contentY = maxY; event.accepted = true; return
                default: return   // Tab, Escape etc. are handled elsewhere
                }
                flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + dy))
                event.accepted = true
            }

            Item {
                id: head
                anchors.top: parent.top
                width: parent.width
                height: 58 * panel.u

                MouseArea {
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: panel
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0
                    drag.maximumX: Screen.width - panel.width
                    drag.minimumY: 0
                    drag.maximumY: Screen.height - panel.height
                    onReleased: {
                        main.panelX = panel.x
                        main.panelY = panel.y
                        main.saveState()
                    }
                }

                Text {
                    x: 20 * panel.u; y: 9 * panel.u
                    text: "Wallpaper picker settings"
                    font.family: main.th.fontFamily
                    font.pixelSize: main.th.textSizeSection * panel.u
                    font.bold: true
                    color: main.th.text
                }
                Text {
                    x: 20 * panel.u; y: 34 * panel.u
                    text: "Drag · Tab · Shift+scroll"
                    font.family: main.th.fontFamily
                    font.pixelSize: main.th.textSizeSmall * panel.u
                    color: main.th.textDim
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 16 * panel.u
                    y: 8 * panel.u
                    width: 26 * panel.u; height: 26 * panel.u
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "×"
                    font.family: main.th.fontFamily
                    font.pixelSize: 22 * panel.u
                    color: closeArea.containsMouse ? main.th.text : main.th.textDim
                    MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; onClicked: main.closeSettings() }
                }
            }

            Flickable {
                id: flick
                anchors { top: head.bottom; bottom: foot.top; left: parent.left; right: parent.right }
                contentWidth: width
                contentHeight: contentCol.height + 16 * panel.u
                clip: true
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds

                // Shift + wheel zooms the menu; without Shift this handler does not
                // match, so the Flickable scrolls normally.
                WheelHandler {
                    acceptedModifiers: Qt.ShiftModifier
                    onWheel: event => main.zoomMenu(event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x)
                }

                Column {
                    id: contentCol
                    x: 20 * panel.u
                    width: flick.width - 40 * panel.u

                    FoldHeader { section: "layout"; title: "Layout" }
                    SectionBody {
                        section: "layout"
                        ChoiceRow {
                            label: "Layout direction"
                            options: main.layoutModes
                            current: main.layoutMode
                            onPicked: v => { main.layoutMode = v; main.saveState() }
                        }
                        ChoiceRow {
                            label: main.vertical ? "Columns" : "Rows"
                            options: ["1", "2"]
                            current: String(main.lanes)
                            onPicked: v => { main.lanes = parseInt(v); main.saveState() }
                        }
                        SliderRow { key: "globalScale"; label: "Scale" }
                        SliderRow { key: "tileCount"; label: "Tiles on screen" }
                        SliderRow { key: "tileWidth"; label: "Tile width" }
                        SliderRow { key: "tileHeight"; label: "Tile height" }
                        SliderRow { key: "baseSpacing"; label: "Gap between tiles" }
                        SliderRow { key: "laneSpacing"; label: main.vertical ? "Column spacing" : "Row spacing"; enabled: main.lanes > 1 }
                        SliderRow { key: "zoomScale"; label: "Center tile size" }
                        SliderRow { key: "edgeScale"; label: "Edge tile size" }
                        SliderRow { key: "sizeCurve"; label: "Size falloff curve" }
                    }

                    FoldHeader { section: "categories"; title: "Categories" }
                    SectionBody {
                        section: "categories"
                        TextRow { label: "Main category name" }
                    }

                    FoldHeader { section: "edges"; title: "Edges" }
                    SectionBody {
                        section: "edges"
                        SliderRow { key: "edgeSpacing"; label: "Edge pull-in" }
                        SliderRow { key: "edgeCurve"; label: "Edge curve" }
                        SliderRow { key: "edgeFade"; label: "Edge fade" }
                        SliderRow { key: "edgeFadeWidth"; label: "Fade width"; enabled: main.edgeFade > 0 }
                    }

                    FoldHeader { section: "tilt3d"; title: "3D" }
                    SectionBody {
                        section: "tilt3d"
                        SliderRow { key: "tiltAngle"; label: "Tilt at the edges" }
                        SliderRow { key: "tiltDepth"; label: "Perspective depth" }
                        SliderRow { key: "tiltCurve"; label: "Tilt curve" }
                    }

                    FoldHeader { section: "style"; title: "Style" }
                    SectionBody {
                        section: "style"
                        SliderRow { key: "skewFactor"; label: "Skew" }
                        SliderRow { key: "parallax"; label: "Parallax" }
                        SliderRow { key: "activeOpacity"; label: "Selected tile opacity" }
                        SliderRow { key: "inactiveOpacity"; label: "Other tiles opacity" }
                        ToggleRow { key: "shadowEnabled"; label: "Shadow" }
                        SliderRow { key: "shadowOpacity"; label: "Shadow opacity"; enabled: main.shadowEnabled }
                    }

                    FoldHeader { section: "behavior"; title: "Behavior" }
                    SectionBody {
                        section: "behavior"
                        SliderRow { key: "animDuration"; label: "Scroll animation" }
                    }

                    FoldHeader { section: "audio"; title: "Audio reactive" }
                    SectionBody {
                        section: "audio"
                        ToggleRow { key: "reactiveEnabled"; label: "Audio reactive wallpaper" }
                        SliderRow { key: "reactSensitivity"; label: "Sensitivity"; enabled: main.reactiveEnabled }
                        SliderRow { key: "reactSmoothing"; label: "Smoothing"; enabled: main.reactiveEnabled }
                        SliderRow { key: "glowAmount"; label: "Glow"; enabled: main.reactiveEnabled }
                        SliderRow { key: "shakeAmount"; label: "Shake"; enabled: main.reactiveEnabled }
                        SliderRow { key: "bloomAmount"; label: "Bloom"; enabled: main.reactiveEnabled }
                        SliderRow { key: "pulseAmount"; label: "Pulse"; enabled: main.reactiveEnabled }
                        SliderRow { key: "dimAmount"; label: "Dim"; enabled: main.reactiveEnabled }
                    }

                    FoldHeader { section: "change"; title: "Wallpaper change" }
                    SectionBody {
                        section: "change"
                        ChoiceRow {
                            label: "Transition"
                            options: main.transitions
                            current: main.transition
                            onPicked: v => { main.transition = v; main.saveState() }
                        }
                        SliderRow { key: "transitionDuration"; label: "Transition duration" }
                        ChoiceRow {
                            label: "Fit mode"
                            options: main.resizeModes
                            current: main.resize
                            onPicked: v => { main.resize = v; main.saveState(); main.applyResizeLive() }
                        }
                    }
                    FoldHeader { section: "tips"; title: "Tips" }
                    SectionBody {
                        section: "tips"
                        TipBlock {
                            title: "Browse"
                            body: "Scroll or arrows / A, D: move\n"
                                + "Click, Enter or Space: apply wallpaper\n"
                                + "Esc or W: close"
                        }
                        TipBlock {
                            title: "Categories"
                            body: "Subfolders of your wallpaper folder become categories.\n"
                                + "Q / E or Tab / Shift+Tab: switch"
                        }
                        TipBlock {
                            title: "This menu"
                            body: "Right-click: open or close\n"
                                + "Drag the title to move it\n"
                                + "Shift+scroll: zoom\n"
                                + "Double-click a slider: reset it"
                        }
                    }
                }
            }
            // Scrollbar lives outside the Flickable content so it doesn't scroll away.
            Rectangle {
                visible: flick.contentHeight > flick.height
                x: flick.x + flick.width - 14 * panel.u
                y: flick.y
                width: 4 * panel.u
                height: flick.height
                radius: 2 * panel.u
                color: main.th.alpha(main.th.text, 0.08)
            }

            Rectangle {
                id: sbHandle
                visible: flick.contentHeight > flick.height
                x: flick.x + flick.width - 14 * panel.u
                width: 4 * panel.u
                radius: 2 * panel.u
                height: Math.max(24 * panel.u, flick.height * flick.visibleArea.heightRatio)
                y: flick.y + flick.visibleArea.yPosition * flick.height
                color: main.th.text
                opacity: (sbArea.containsMouse || sbArea.pressed || flick.moving) ? 0.7 : 0.3
                Behavior on opacity { NumberAnimation { duration: 150 } }

                MouseArea {
                    id: sbArea
                    anchors.fill: parent
                    anchors.margins: -5 * panel.u
                    hoverEnabled: true

                    // Drive contentY instead of drag.target (which would break the y binding).
                    property real grabY: 0

                    onPressed: mouse => {
                        grabY = mapToItem(flick, mouse.x, mouse.y).y - flick.visibleArea.yPosition * flick.height
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        var span = flick.height - sbHandle.height
                        if (span <= 0) return
                        var r = Math.max(0, Math.min(1, (mapToItem(flick, mouse.x, mouse.y).y - grabY) / span))
                        flick.contentY = r * (flick.contentHeight - flick.height)
                    }
                }
            }
            Item {
                id: foot
                anchors.bottom: parent.bottom
                width: parent.width
                height: 58 * panel.u

                Rectangle { width: parent.width; height: 1; color: main.th.alpha(main.th.text, 0.08) }

                ActionButton {
                    x: 20 * panel.u
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Reset all"
                    enabled: main.modified
                    onClicked: main.resetAll()
                }

                ActionButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 20 * panel.u
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Done"
                    primary: true
                    onClicked: main.closeSettings()
                }
            }
        }
    }

    // ---- Reusable components ----------------------------------------------
    // ActionButton, ToggleRow, ChoiceRow and SliderRow are Tab-focusable
    // (activeFocusOnTab) and draw an accent ring while they hold keyboard focus.
    // Disabled controls are skipped by Tab automatically.
    component ActionButton: Rectangle {
        id: ab
        property var host: main
        property string label: ""
        property bool primary: false
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th
        signal clicked()

        activeFocusOnTab: true

        implicitWidth: abText.implicitWidth + 28 * u
        width: implicitWidth
        height: 30 * u
        radius: Math.min(height / 2, ab.th.radius * u)
        opacity: enabled ? 1 : 0.4
        color: primary ? ab.th.accent : ab.th.alpha(ab.th.text, abArea.containsMouse && enabled ? 0.18 : 0.1)
        border.width: ab.activeFocus ? Math.max(1, Math.round(2 * u)) : 0
        border.color: ab.primary ? ab.th.text : ab.th.accent
        Behavior on color { ColorAnimation { duration: ab.th.animFast } }

        onActiveFocusChanged: if (activeFocus) ab.host.ensureVisible(ab, 32 * u)

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Space
                    || event.key === Qt.Key_Return
                    || event.key === Qt.Key_Enter) {
                if (ab.enabled)
                    ab.clicked()
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                ab.host.focusStep(ab, false)
                event.accepted = true
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                ab.host.focusStep(ab, true)
                event.accepted = true
            }
        }

        Text {
            id: abText
            anchors.centerIn: parent
            text: ab.label
            font.family: ab.th.fontFamily
            font.pixelSize: ab.th.textSizeBody * ab.u
            font.bold: true
            color: ab.primary ? ab.th.bgPanel : ab.th.text
        }

        MouseArea {
            id: abArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: ab.enabled
            onClicked: {
                ab.forceActiveFocus()
                ab.clicked()
            }
        }
    }

    // Clickable section header with a fold chevron. `section` is the key in collapsedSections.
    // Keyboard: Space / Enter toggles, Left folds, Right unfolds, Up / Down move focus.
    component FoldHeader: Item {
        id: fh
        property var host: main
        property string section: ""
        property string title: ""
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th
        readonly property bool collapsed: host.isCollapsed(section)

        activeFocusOnTab: true
        width: parent?.width ?? 0
        height: 32 * u

        onActiveFocusChanged: if (activeFocus) fh.host.ensureVisible(fh, 32 * u)

        Keys.onPressed: function (event) {
            switch (event.key) {
            case Qt.Key_Space:
            case Qt.Key_Return:
            case Qt.Key_Enter:
                fh.host.toggleSection(fh.section); break
            case Qt.Key_Left:
                if (!fh.collapsed) fh.host.toggleSection(fh.section); break
            case Qt.Key_Right:
                if (fh.collapsed) fh.host.toggleSection(fh.section); break
            case Qt.Key_Down: fh.host.focusStep(fh, true);  break
            case Qt.Key_Up:   fh.host.focusStep(fh, false); break
            default: return
            }
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 4 * fh.u
            anchors.leftMargin: -8 * fh.u
            anchors.rightMargin: -8 * fh.u
            radius: Math.min(8 * fh.u, fh.th.radius * fh.u)
            color: "transparent"
            visible: fh.activeFocus
            border.width: Math.max(1, Math.round(fh.u))
            border.color: fh.th.accent
        }

        SectionHeader { host: fh.host; text: fh.title }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 4 * fh.u
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf077"
            font.family: fh.th.iconFont
            font.pixelSize: fh.th.textSizeBody * fh.u
            color: fh.th.textDim
            rotation: fh.collapsed ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: fh.th.animFast; easing.type: Easing.OutQuad } }
        }

        MouseArea {
            id: foldArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                fh.forceActiveFocus()
                fh.host.toggleSection(fh.section)
            }
        }
    }

    // Wrapper for a section's controls: takes no space while folded.
    component SectionBody: Column {
        property var host: main
        property string section: ""
        visible: !host.isCollapsed(section)
        width: parent?.width ?? 0
    }

    // One titled block of help text
    component TipBlock: Column {
        id: tip
        property var host: main
        property string title: ""
        property string body: ""
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th
        width: parent?.width ?? 0
        spacing: 4 * u
        topPadding: 6 * u
        bottomPadding: 6 * u

        Text {
            text: tip.title
            font.family: tip.th.fontFamily
            font.pixelSize: tip.th.textSizeGroup * tip.u
            font.bold: true
            color: tip.th.text
        }
        Text {
            width: parent.width
            text: tip.body
            wrapMode: Text.WordWrap
            lineHeight: 1.3
            font.family: tip.th.fontFamily
            font.pixelSize: tip.th.textSizeBody * tip.u
            color: tip.th.textDim
        }
    }

    component SectionHeader: Item {
        id: sh
        property var host: main
        property string text: ""
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th
        width: parent?.width ?? 0
        height: 32 * u

        Text {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4 * sh.u
            text: sh.text
            font.family: sh.th.fontFamily
            font.pixelSize: sh.th.textSizeSmall * sh.u
            font.bold: true
            font.letterSpacing: 1.2
            font.capitalization: Font.AllUppercase
            color: sh.th.textDim
        }
    }

    // Keyboard: Space / Enter toggles, Up / Down move focus.
    component ToggleRow: Item {
        id: tr
        property var host: main
        property string key: ""
        property string label: ""
        readonly property bool checked: host[key]
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th

        activeFocusOnTab: true

        width: parent?.width ?? 0
        height: 34 * u
        opacity: enabled ? 1 : 0.4

        onActiveFocusChanged: if (activeFocus) tr.host.ensureVisible(tr, 32 * u)

        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Space
                    || event.key === Qt.Key_Return
                    || event.key === Qt.Key_Enter) {
                tr.host.toggleSetting(tr.key)
                event.accepted = true
            } else if (event.key === Qt.Key_Down) {
                tr.host.focusStep(tr, true)
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                tr.host.focusStep(tr, false)
                event.accepted = true
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: -8 * tr.u
            anchors.rightMargin: -8 * tr.u
            radius: Math.min(8 * tr.u, tr.th.radius * tr.u)
            color: (trArea.containsMouse || tr.activeFocus) && tr.enabled
                ? tr.th.alpha(tr.th.text, 0.06) : "transparent"
            border.width: tr.activeFocus ? Math.max(1, Math.round(tr.u)) : 0
            border.color: tr.th.accent
        }

        Text {
            anchors.left: parent.left
            anchors.right: sw.left
            anchors.rightMargin: 12 * tr.u
            y: 9 * tr.u
            text: tr.label
            elide: Text.ElideRight
            font.family: tr.th.fontFamily
            font.pixelSize: tr.th.textSizeGroup * tr.u
            font.bold: true
            color: tr.th.text
        }

        Rectangle {
            id: sw
            anchors.right: parent.right
            y: 7 * tr.u
            width: 36 * tr.u; height: 20 * tr.u; radius: height / 2
            color: tr.checked ? tr.th.accent : "transparent"
            border.width: 1
            border.color: tr.checked ? tr.th.accent : tr.th.alpha(tr.th.text, 0.3)
            Behavior on color { ColorAnimation { duration: tr.th.animMed } }

            Rectangle {
                width: 14 * tr.u; height: 14 * tr.u; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: tr.checked ? parent.width - width - 3 * tr.u : 3 * tr.u
                color: tr.checked ? tr.th.bgPanel : tr.th.text
                Behavior on x { NumberAnimation { duration: tr.th.animMed; easing.type: Easing.OutCubic } }
            }
        }

        MouseArea {
            id: trArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: tr.enabled
            onClicked: {
                tr.forceActiveFocus()
                tr.host.toggleSetting(tr.key)
            }
        }
    }
    // Text field for the Main category name. Up / Down move focus, Esc closes the menu.
    component TextRow: Item {
        id: txr
        property var host: main
        property string label: ""
        readonly property string value: host.mainName
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th

        width: parent?.width ?? 0
        height: 62 * u

        // Keeps the field in sync after loading settings or "Reset all"
        onValueChanged: if (input.text !== value) input.text = value

        Text {
            y: 6 * txr.u
            text: txr.label
            font.family: txr.th.fontFamily
            font.pixelSize: txr.th.textSizeGroup * txr.u
            font.bold: true
            color: txr.th.text
        }

        Rectangle {
            y: 28 * txr.u
            width: parent.width
            height: 28 * txr.u
            radius: Math.min(8 * txr.u, txr.th.radius * txr.u)
            color: txr.th.alpha(txr.th.text, 0.1)
            border.width: input.activeFocus ? Math.max(1, Math.round(txr.u)) : 0
            border.color: txr.th.accent

            TextInput {
                id: input
                anchors.fill: parent
                anchors.leftMargin: 10 * txr.u
                anchors.rightMargin: 10 * txr.u
                verticalAlignment: TextInput.AlignVCenter
                activeFocusOnTab: true
                selectByMouse: true
                clip: true
                maximumLength: 20
                font.family: txr.th.fontFamily
                font.pixelSize: txr.th.textSizeBody * txr.u
                color: txr.th.text
                selectionColor: txr.th.accent
                selectedTextColor: txr.th.bgPanel

                Component.onCompleted: text = txr.value
                onActiveFocusChanged: if (activeFocus) txr.host.ensureVisible(txr, 32 * txr.u)
                onTextEdited: {
                    txr.host.mainName = text
                    saveTimer.restart()
                }
                onEditingFinished: txr.host.saveState()

                Keys.onUpPressed: txr.host.focusStep(input, false)
                Keys.onDownPressed: txr.host.focusStep(input, true)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text === ""
                    text: "Main"
                    font: input.font
                    color: txr.th.textDim
                }
            }
        }
    }
    // Row of selectable chips (one choice out of a list of strings).
    // Keyboard: Left / Right pick the previous / next option, Home / End the
    // first / last, Up / Down move focus.
    component ChoiceRow: Item {
        id: cr
        property var host: main
        property string label: ""
        property var options: []
        property string current: ""
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th
        signal picked(string value)

        activeFocusOnTab: true

        width: parent?.width ?? 0
        height: 28 * u + flow.implicitHeight + 8 * u
        opacity: enabled ? 1 : 0.4

        onActiveFocusChanged: if (activeFocus) cr.host.ensureVisible(cr, 32 * u)

        function pickAt(i) {
            if (cr.options.length === 0) return
            var j = Math.max(0, Math.min(cr.options.length - 1, i))
            cr.picked(cr.options[j])
        }

        Keys.onPressed: function (event) {
            var i = cr.options.indexOf(cr.current)
            switch (event.key) {
            case Qt.Key_Left:  cr.pickAt(i - 1); break
            case Qt.Key_Right: cr.pickAt(i + 1); break
            case Qt.Key_Home:  cr.pickAt(0); break
            case Qt.Key_End:   cr.pickAt(cr.options.length - 1); break
            case Qt.Key_Down:  cr.host.focusStep(cr, true);  break
            case Qt.Key_Up:    cr.host.focusStep(cr, false); break
            default: return
            }
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4 * cr.u
            radius: Math.min(8 * cr.u, cr.th.radius * cr.u)
            color: "transparent"
            visible: cr.activeFocus
            border.width: Math.max(1, Math.round(cr.u))
            border.color: cr.th.accent
        }

        Text {
            y: 6 * cr.u
            text: cr.label
            font.family: cr.th.fontFamily
            font.pixelSize: cr.th.textSizeGroup * cr.u
            font.bold: true
            color: cr.th.text
        }

        Flow {
            id: flow
            y: 28 * cr.u
            width: parent.width
            spacing: 6 * cr.u

            Repeater {
                model: cr.options
                delegate: Rectangle {
                    id: chip
                    required property string modelData
                    readonly property bool sel: modelData === cr.current
                    width: chipText.implicitWidth + 20 * cr.u
                    height: 24 * cr.u
                    radius: Math.min(height / 2, cr.th.radius * cr.u)
                    color: sel ? cr.th.accent
                               : cr.th.alpha(cr.th.text, chipArea.containsMouse ? 0.18 : 0.1)
                    Behavior on color { ColorAnimation { duration: cr.th.animFast } }

                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: chip.modelData
                        font.family: cr.th.fontFamily
                        font.pixelSize: cr.th.textSizeBody * cr.u
                        font.bold: chip.sel
                        color: chip.sel ? cr.th.bgPanel : cr.th.text
                    }
                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            cr.forceActiveFocus()
                            cr.picked(chip.modelData)
                        }
                    }
                }
            }
        }
    }

    // Slider bound to a numSpec entry; saves on release, double-click resets that value.
    // Keyboard: Left / Right = one step, PgUp / PgDn = five steps, Home / End = min / max,
    // Backspace / Delete = reset to default, Up / Down move focus.
    component SliderRow: Item {
        id: sr
        property var host: main
        property string key: ""
        property string label: ""
        readonly property real u: host.menuUi
        readonly property QtObject th: host.th

        readonly property var spec: host.numSpec[key]
        readonly property real ratio: Math.max(0, Math.min(1, (host[key] - spec.min) / (spec.max - spec.min)))

        activeFocusOnTab: true

        width: parent?.width ?? 0
        height: 46 * u
        opacity: enabled ? 1 : 0.4

        onActiveFocusChanged: if (activeFocus) sr.host.ensureVisible(sr, 32 * u)

        function nudge(delta) {
            sr.host.setNumber(sr.key, sr.host[sr.key] + delta)
            sr.host.saveState()
        }

        Keys.onPressed: function (event) {
            var st = sr.spec.step
            switch (event.key) {
            case Qt.Key_Left:     sr.nudge(-st);     break
            case Qt.Key_Right:    sr.nudge(st);      break
            case Qt.Key_PageDown: sr.nudge(-st * 5); break
            case Qt.Key_PageUp:   sr.nudge(st * 5);  break
            case Qt.Key_Home:
                sr.host.setNumber(sr.key, sr.spec.min); sr.host.saveState(); break
            case Qt.Key_End:
                sr.host.setNumber(sr.key, sr.spec.max); sr.host.saveState(); break
            case Qt.Key_Backspace:
            case Qt.Key_Delete:
                sr.host.setNumber(sr.key, sr.host.defOf(sr.key)); sr.host.saveState(); break
            case Qt.Key_Down:     sr.host.focusStep(sr, true);  break
            case Qt.Key_Up:       sr.host.focusStep(sr, false); break
            default: return
            }
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3 * sr.u
            radius: Math.min(8 * sr.u, sr.th.radius * sr.u)
            color: "transparent"
            visible: sr.activeFocus
            border.width: Math.max(1, Math.round(sr.u))
            border.color: sr.th.accent
        }

        Text {
            anchors.left: parent.left; y: 6 * sr.u
            text: sr.label
            font.family: sr.th.fontFamily
            font.pixelSize: sr.th.textSizeGroup * sr.u
            font.bold: true
            color: sr.th.text
        }
        Text {
            id: valText
            anchors.right: parent.right; y: 6 * sr.u
            text: sr.host.fmtValue(sr.key, sr.host[sr.key])
            font.family: sr.th.fontFamily
            font.pixelSize: sr.th.textSizeBody * sr.u
            color: sr.th.textDim
        }
        // Reset this slider to its default (only shown when it was changed)
        Text {
            id: resetBtn
            readonly property bool changed: Math.abs(sr.host[sr.key] - sr.host.defOf(sr.key)) > 1e-6
            visible: changed
            anchors.right: valText.left
            anchors.rightMargin: 8 * sr.u
            y: 6 * sr.u
            text: "\uf0e2"
            font.family: sr.th.iconFont
            font.pixelSize: sr.th.textSizeBody * sr.u
            color: resetArea.containsMouse ? sr.th.accentSolid : sr.th.textDim

            MouseArea {
                id: resetArea
                anchors.fill: parent
                anchors.margins: -5 * sr.u
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: sr.enabled
                onClicked: {
                    sr.host.setNumber(sr.key, sr.host.defOf(sr.key))
                    sr.host.saveState()
                }
            }
        }
        Rectangle {
            id: track
            anchors.left: parent.left
            anchors.right: parent.right
            y: 31 * sr.u
            height: 4 * sr.u
            radius: height / 2
            color: sr.th.alpha(sr.th.text, 0.15)

            Rectangle { width: knob.x; height: parent.height; radius: parent.radius; color: sr.th.accent }

            Rectangle {
                id: knob
                width: 14 * sr.u; height: 14 * sr.u; radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: sr.ratio * (track.width - width)
                color: sr.th.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.topMargin: 20 * sr.u
            preventStealing: true
            enabled: sr.enabled

            function apply(mx) {
                var usable = track.width - knob.width
                if (usable <= 0) return
                var r = Math.max(0, Math.min(1, (mx - knob.width / 2) / usable)), s = sr.spec
                sr.host.setNumber(sr.key, s.min + r * (s.max - s.min))
            }

            onPressed: mouse => {
                sr.forceActiveFocus()
                apply(mouse.x)
            }
            onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
            onReleased: sr.host.saveState()
            onDoubleClicked: { sr.host.setNumber(sr.key, sr.host.defOf(sr.key)); sr.host.saveState() }
        }
    }
}