import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import qs.modules.settings.pages

Scope {
    id: root

    // ---- resize limits (tweak these) -------------------------------------
    property real minCardWidth: 700
    property real minCardHeight: 255
    property real maxCardWidth: 1600
    property real maxCardHeight: 1500
    property real resizeGripSize: 40     // hit area of each corner grip (px)

    // ---- sidebar collapse (tweak these) ----------------------------------
    property real sidebarExpandedWidth: 130   // current expanded width (drag the divider to change)
    property real sidebarDefaultWidth: 80    // double-click the divider to reset to this
    property real sidebarMinWidth: 30
    property real sidebarMaxWidth: 420
    property real sidebarHandleHitWidth: 9    // invisible grab area around the 1px divider line
    property bool sidebarResizing: false
    property real sidebarCollapsedWidth: 37   // only the toggle button stays visible
    property bool sidebarCollapsed: false

    // ---- lifecycle (open/close/toggle animation logic lives in PopupLifecycle.qml) ----
    property real winW: 0             // reported by the window while mounted
    property real winH: 0

    PopupLifecycle {
        id: life
        keepAliveMs: 5000
        sized: root.winW > 0 && root.winH > 0
        onUnmounted: {
            root.winW = 0
            root.winH = 0
            Qt.callLater(gc)
        }
    }

    readonly property bool showing: life.showing   // logical "settings are open"
    readonly property bool mounted: life.mounted   // window exists

    function show()   { life.show() }
    function hide()   { life.hide() }
    function toggle() { life.toggle() }

    function toggleSidebar() {
        sidebarCollapsed = !sidebarCollapsed
        saveState()
    }

    onShowingChanged: {
        if (!showing) {
            dragging = false
            resizing = false
            sidebarResizing = false
            searchQuery = ""
            focusTarget = "page"
        }
    }

    // ---- navigation -------------------------------------------------------
    property int selectedIndex: 0

property var navItems: [
    { name: "System",     icon: "\uf4a9", page: "SystemPage" },
    { name: "Audio",      icon: "\uEB51", page: "AudioPage", tabler: true },
    { name: "Display",    icon: "\ueb4c", page: "DisplayPage" },       // nf-cod-screen_full
    { name: "Keybinds",   icon: "\uf4b5", page: "KeybindsPage" },      // nf-oct-command_palette
    { name: "Themes",     icon: "\ueb5c", page: "ThemesPage" },        // nf-cod-symbol_color
    { name: "Bar",        icon: "\ue690", page: "BarPage" },
    { name: "Appearance", icon: "\uf48f", page: "AppearancePage" },    // nf-oct-paintbrush
    { name: "Side Panel", icon: "\uec02", page: "SidePanelPage" },
    { name: "Launcher", icon: "\uec0d", page: "AppLauncherPage" },   // nf-cod-search_fuzzy
    { name: "Widgets",    icon: "\udb84\udf55", page: "WidgetsPage" },
    { name: "Input",      icon: "\udb83\udfb0", page: "InputPage" },
    { name: "Network",    icon: "\uf484", page: "NetworkPage" },       // nf-oct-globe
    { name: "Bluetooth",  icon: "\uEA37", page: "BluetoothPage", tabler: true },
    { name: "Storage",    icon: "\uf0a0", page: "StoragePage" },
    { name: "Updates",    icon: "\uf46a", page: "UpdatesPage" },
]

    // ---- search -----------------------------------------------------------
    property string searchQuery: ""

    // Headers that search can jump to. title = the header text on the page (case ignored),
    // key = its fold key (unfolds it first), parentKey = a fold key of the group around it.
    // Add entries for pages not listed (Audio, Display, Bar, Input).
    property var searchSections: [
        { page: "SystemPage", title: "CPU" },
        { page: "SystemPage", title: "GPU" },
        { page: "SystemPage", title: "Memory" },
        { page: "SystemPage", title: "Network" },

        { page: "KeybindsPage", title: "Cheatsheet", key: "binds" },
        { page: "KeybindsPage", title: "Default browser", key: "browser" },
        { page: "KeybindsPage", title: "Screenshots", key: "screenshots" },
        { page: "KeybindsPage", title: "OCR languages", key: "ocr" },
        { page: "KeybindsPage", title: "Tips", key: "tips" },

        { page: "ThemesPage", title: "Profiles" },
        { page: "ThemesPage", title: "Themes" },

        { page: "AppearancePage", title: "Performance", key: "perf" },
        { page: "AppearancePage", title: "Hub", key: "hub" },
        { page: "AppearancePage", title: "Background image", key: "image" },
        { page: "AppearancePage", title: "Windows & gaps", key: "windows" },
        { page: "AppearancePage", title: "Animations & speed", key: "anim" },
        { page: "AppearancePage", title: "Blur & shadows", key: "blur" },

        { page: "BarPage", title: "Layout & appearance", key: "bar" },
        { page: "BarPage", title: "Strip options", key: "stripOpts", parentKey: "bar" },
        { page: "BarPage", title: "Modules", key: "modules" },
        { page: "BarPage", title: "Clock", key: "clock" },
        { page: "BarPage", title: "Weather", key: "weather" },
        { page: "BarPage", title: "Workspaces & open apps", key: "workspaces" },
        { page: "BarPage", title: "Media", key: "media" },
        { page: "BarPage", title: "System tray", key: "tray" },
        { page: "BarPage", title: "System stats", key: "stats" },
        { page: "BarPage", title: "Battery & volume", key: "battvol" },
        { page: "BarPage", title: "Brightness & night light", key: "light" },
        { page: "BarPage", title: "Icon position", key: "nudge" },
        { page: "BarPage", title: "Hover animation", key: "hover" },
        { page: "BarPage", title: "Tooltips", key: "tooltips" },
        { page: "BarPage", title: "Click actions", key: "actions" },

        { page: "SidePanelPage", title: "Appearance", key: "appearance" },
        { page: "SidePanelPage", title: "Calendar & weather", key: "calendar" },
        { page: "SidePanelPage", title: "Quick actions", key: "quick" },
        { page: "SidePanelPage", title: "Notifications", key: "notifs" },
        { page: "SidePanelPage", title: "Background image", key: "image" },
        { page: "SidePanelPage", title: "Sections", key: "sections" },
        { page: "SidePanelPage", title: "Tips", key: "tips" },

        { page: "AppLauncherPage", title: "Layout & appearance", key: "layout" },
        { page: "AppLauncherPage", title: "Behavior", key: "behavior" },
        { page: "AppLauncherPage", title: "Apps & windows", key: "search" },
        { page: "AppLauncherPage", title: "Calculator", key: "calculator" },
        { page: "AppLauncherPage", title: "Clipboard", key: "clipboard" },
        { page: "AppLauncherPage", title: "Opacity", key: "opacity" },
        { page: "AppLauncherPage", title: "Tips", key: "tips" },

        { page: "WidgetsPage", title: "Media", key: "media" },
        { page: "WidgetsPage", title: "Lyrics", key: "lyrics" },
        { page: "WidgetsPage", title: "Clock", key: "clock" },
        { page: "WidgetsPage", title: "Visualizer", key: "visualizer" },
        { page: "WidgetsPage", title: "OSDs", key: "osds" },
        { page: "WidgetsPage", title: "System", key: "screenshot", parentKey: "osds" },
        { page: "WidgetsPage", title: "Notifications", key: "notifications", parentKey: "osds" },
        { page: "WidgetsPage", title: "Volume & brightness", key: "volume", parentKey: "osds" },

        { page: "NetworkPage", title: "Ethernet" },
        { page: "BluetoothPage", title: "Devices" },

        { page: "StoragePage", title: "Drives" },
        { page: "StoragePage", title: "Filesystem" },
        { page: "StoragePage", title: "Cleanup" },

        { page: "UpdatesPage", title: "System packages" },
        { page: "UpdatesPage", title: "Desktop" },
        { page: "UpdatesPage", title: "Rollback" }
    ]

    // Pages matching the search text, each followed by its matching headers.
    // origIndex keeps the real page index.
    property var filteredNavItems: {
        var q = searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < navItems.length; i++) {
            var n = navItems[i]
            if (q === "" || n.name.toLowerCase().indexOf(q) >= 0)
                out.push({ kind: "page", name: n.name, icon: n.icon, page: n.page, origIndex: i, tabler: n.tabler === true })
            if (q === "") continue
            for (var j = 0; j < searchSections.length; j++) {
                var s = searchSections[j]
                if (s.page === n.page && s.title.toLowerCase().indexOf(q) >= 0)
                    out.push({ kind: "section", name: s.title, pageName: n.name, icon: n.icon,
                               page: n.page, origIndex: i, tabler: n.tabler === true,
                               key: s.key || "", parentKey: s.parentKey || "" })
            }
        }
        return out
    }

    // Opens a search result: a page, or a header inside a page.
    property var pendingSection: null
    signal sectionRequested()

    function openEntry(e) {
        if (!e) return
        if (e.kind !== "section") { pendingSection = null; selectedIndex = e.origIndex; return }
        pendingSection = e
        if (selectedIndex === e.origIndex) sectionRequested()   // page already open
        else selectedIndex = e.origIndex                        // the page's onLoaded continues
    }

    // Tab order: collapse button -> search box -> System -> ... -> Updates -> (wraps to collapse)
    property string focusTarget: "page"      // "collapse" | "search" | "page"

    function nextPage() {
        if (focusTarget === "collapse") {
            if (sidebarCollapsed) { focusTarget = "page"; selectedIndex = 0 }   // search is hidden
            else focusTarget = "search"
        } else if (focusTarget === "search") {
            focusTarget = "page"
            selectedIndex = 0
        } else if (selectedIndex < navItems.length - 1) {
            selectedIndex++
        } else {
            focusTarget = "collapse"
        }
    }

    function prevPage() {
        if (focusTarget === "search") {
            focusTarget = "collapse"
        } else if (focusTarget === "collapse") {
            focusTarget = "page"
            selectedIndex = navItems.length - 1
        } else if (selectedIndex > 0) {
            selectedIndex--
        } else {
            focusTarget = sidebarCollapsed ? "collapse" : "search"
        }
    }

    // ---- card geometry (persisted snap state) ----------------------------
    property real cardMargin: 10      // gap used by the snap presets only (top/bottom/left/right)
    property real dragMargin: 0       // gap to screen edge while dragging/resizing: 0 = touch every edge/corner
    // The visible card is scaled by Theme.settingsScale around its center, so clamp on the
    // VISIBLE edges: sc = scale, k = (1+sc)/2 (distance from card origin to visible far edge factor).
    readonly property real sc: Theme.settingsScale > 0 ? Theme.settingsScale : 1
    readonly property real k: (1 + sc) / 2
    property bool dragging: false
    property bool resizing: false

    property real cardHeightCenter: Math.min(670, root.winH - cardMargin * 2)
    property real cardHeightSnapped: cardHeightCenter * 0.6
    property real cardWidthCenter: Math.min(980, root.winW - cardMargin * 2)
    property real cardWidthSnapped: cardWidthCenter * 0.85
    property real cardHeightSideSnapped: cardHeightCenter * 1.4

    property real cardHeight: cardHeightCenter
    property real cardWidth: cardWidthCenter
    property real cardY: (root.winH - cardHeight) / 2
    property real cardX: (root.winW - cardWidth) / 2

    property string snapPosition: "center"
    property real freeX: 0
    property real freeY: 0
    property real freeW: 0
    property real freeH: 0

    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/settings-state.json"

    function saveState() {
        stateFile.setText(JSON.stringify({
            snap: root.snapPosition,
            x: root.freeX,
            y: root.freeY,
            w: root.freeW,
            h: root.freeH,
            sidebarCollapsed: root.sidebarCollapsed,
            sidebarWidth: root.sidebarExpandedWidth
        }))
    }

    function setSidebarWidth(w) {
        sidebarExpandedWidth = clampRange(w, sidebarMinWidth, sidebarMaxWidth)
    }

    function resetSidebarWidth() {
        setSidebarWidth(sidebarDefaultWidth)
        saveState()
    }

    function finishSidebarResize() {
        sidebarResizing = false
        saveState()
    }

    function clampX(v) {
        var inset = cardWidth * (1 - sc) / 2
        return Math.max(dragMargin - inset, Math.min(root.winW - cardWidth - dragMargin + inset, v))
    }

    function clampY(v) {
        var inset = cardHeight * (1 - sc) / 2
        return Math.max(dragMargin - inset, Math.min(root.winH - cardHeight - dragMargin + inset, v))
    }

    function clampRange(v, lo, hi) {
        return Math.min(hi, Math.max(lo, v))
    }

    function applySnap(pos) {
        switch (pos) {
        case "top":
            cardWidth = cardWidthCenter * 0.9
            cardHeight = cardHeightSnapped * 0.9
            cardX = (root.winW - cardWidth) / 2
            // compensate for scale so the *visible* top edge is ~10 px from the screen
            cardY = 10 - cardHeight * (1 - sc) / 2
            break
        case "bottom":
            cardWidth = cardWidthCenter * 0.9
            cardHeight = cardHeightSnapped * 0.9
            cardX = (root.winW - cardWidth) / 2
            // compensate for scale so the *visible* bottom edge is ~10 px from the screen
            cardY = root.winH - cardHeight + cardHeight * (1 - sc) / 2 - 10
            break
        case "left":
            cardWidth = cardWidthSnapped
            cardHeight = cardHeightSideSnapped
            cardX = cardMargin
            cardY = (root.winH - cardHeight) / 2
            break
        case "right":
            cardWidth = cardWidthSnapped
            cardHeight = cardHeightSideSnapped
            cardX = root.winW - cardWidth - cardMargin
            cardY = (root.winH - cardHeight) / 2
            break
        case "free":
            cardWidth = clampRange(freeW > 0 ? freeW : cardWidthCenter,
                                   Math.min(minCardWidth, root.winW - 2 * dragMargin),
                                   Math.min(maxCardWidth, (root.winW - 2 * dragMargin) / sc))
            cardHeight = clampRange(freeH > 0 ? freeH : cardHeightCenter,
                                    Math.min(minCardHeight, root.winH - 2 * dragMargin),
                                    Math.min(maxCardHeight, (root.winH - 2 * dragMargin) / sc))
            cardX = clampX(freeX)
            cardY = clampY(freeY)
            break
        default:
            cardHeight = cardHeightCenter
            cardWidth = cardWidthCenter
            cardY = (root.winH - cardHeight) / 2
            cardX = (root.winW - cardWidth) / 2
        }
    }

    function snapTo(pos) {
        root.snapPosition = pos
        root.applySnap(pos)
        root.saveState()
    }

    function snapTop()    { snapTo("top") }
    function snapBottom() { snapTo("bottom") }
    function snapLeft()   { snapTo("left") }
    function snapRight()  { snapTo("right") }
    function snapCenter() { snapTo("center") }

    function finishDrag() {
        root.dragging = false
        root.snapPosition = "free"
        root.freeX = root.cardX
        root.freeY = root.cardY
        root.freeW = root.cardWidth
        root.freeH = root.cardHeight
        root.saveState()
    }

    // corner: "tl" | "tr" | "bl" | "br"; sx/sy/sw/sh = card geometry at press; dx/dy = pointer delta
    function resizeCard(corner, sx, sy, sw, sh, dx, dy) {
        var onLeft = corner.charAt(1) === "l"
        var onTop  = corner.charAt(0) === "t"
        var maxW = Math.min(maxCardWidth,  (root.winW - 2 * dragMargin) / sc)
        var maxH = Math.min(maxCardHeight, (root.winH - 2 * dragMargin) / sc)
        var w, h, x, y, lo, hi

        if (onLeft) {
            hi = Math.min(maxW, (sx + sw - dragMargin) / k)
            lo = Math.min(minCardWidth, hi)
            w = clampRange(sw - dx, lo, hi)
            x = sx + sw - w
        } else {
            hi = Math.min(maxW, (root.winW - dragMargin - sx) / k)
            lo = Math.min(minCardWidth, hi)
            w = clampRange(sw + dx, lo, hi)
            x = sx
        }

        if (onTop) {
            hi = Math.min(maxH, (sy + sh - dragMargin) / k)
            lo = Math.min(minCardHeight, hi)
            h = clampRange(sh - dy, lo, hi)
            y = sy + sh - h
        } else {
            hi = Math.min(maxH, (root.winH - dragMargin - sy) / k)
            lo = Math.min(minCardHeight, hi)
            h = clampRange(sh + dy, lo, hi)
            y = sy
        }

        cardWidth = w
        cardHeight = h
        cardX = x
        cardY = y
    }

    function finishResize() {
        root.resizing = false
        root.snapPosition = "free"
        root.freeX = root.cardX
        root.freeY = root.cardY
        root.freeW = root.cardWidth
        root.freeH = root.cardHeight
        root.saveState()
    }

    // First launch: make sure the state directory exists before anything is saved.
    Process {
        id: mkStateDir
        command: ["mkdir", "-p", Quickshell.env("HOME") + "/.config/quickshell/state"]
        running: true
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                if (typeof s.sidebarCollapsed === "boolean")
                    root.sidebarCollapsed = s.sidebarCollapsed
                if (typeof s.sidebarWidth === "number")
                    root.setSidebarWidth(s.sidebarWidth)
                if (["center", "top", "bottom", "left", "right", "free"].indexOf(s.snap) >= 0) {
                    if (typeof s.x === "number") root.freeX = s.x
                    if (typeof s.y === "number") root.freeY = s.y
                    if (typeof s.w === "number") root.freeW = s.w
                    if (typeof s.h === "number") root.freeH = s.h
                    root.snapPosition = s.snap
                    if (root.winW > 0 && root.winH > 0)
                        root.applySnap(s.snap)
                }
            } catch (e) {
                console.warn("settings: could not read saved state:", e)
            }
        }
    }

    IpcHandler { // ipc call
        target: "settings"
        function toggle(): void { root.toggle() }
        function show(): void { root.show() }
        function hide(): void { root.hide() }
        function toggleSidebar(): void { root.toggleSidebar() }
        function resetSidebarWidth(): void { root.resetSidebarWidth() }
        function system(): void { root.selectedIndex = 0, root.show() }
        function sound(): void { root.selectedIndex = 1, root.show() }
        function bar(): void { root.selectedIndex = 5, root.show() }
        function appearance(): void { root.selectedIndex = 6, root.show() }
        function launcher(): void { root.selectedIndex = 8, root.show() }    
        function widgets(): void { root.selectedIndex = 9, root.show() }
        function network(): void { root.selectedIndex = 11, root.show() }
        function bluetooth(): void { root.selectedIndex = 12, root.show() }   
        function snapTop(): void { root.snapTop() }
        function snapCenter(): void { root.snapCenter() }
        function snapBottom(): void { root.snapBottom() }
        function snapLeft(): void { root.snapLeft() }
        function snapRight(): void { root.snapRight() }
    }

    // ---- the window: only exists while mounted ---------------------------
    LazyLoader {
        active: life.mounted

        PanelWindow {
            id: win
            property bool sized: false

            // Feed the window's readiness into the lifecycle (restored automatically
            // when the window is destroyed on unmount).
            Binding { target: life; property: "contentReady"; value: pageLoader.status === Loader.Ready }
            Binding { target: life; property: "assetsReady";  value: bgPic.ready }
            Binding { target: life; property: "frameWindow";  value: card.Window.window }

            readonly property bool reveal: life.reveal

            anchors { top: true; left: true; right: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "settings"
            WlrLayershell.keyboardFocus: root.showing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            // ---- Input region ----
            //
            // Only the card takes input; everywhere else the pointer passes through to the
            // windows underneath. While hidden/closing the region is empty (full click-through).
            // While dragging/resizing the whole window takes input so the pointer can't leave
            // the region mid-gesture.
            //
            // inputRect tracks the card's TARGET geometry (root.cardX/Y/Width/Height), not the
            // animated one, so the region is not re-sent to the compositor on every animation
            // frame. Region does not always update by itself (see Region.changed docs), so
            // changed() is emitted (coalesced) whenever an input changes, and again shortly
            // after the window is created to cover first-launch timing.
            Item {
                id: inputRect
                x: Math.round(root.cardX)
                y: Math.round(root.cardY)
                width: Math.round(root.cardWidth)
                height: Math.round(root.cardHeight)
                onXChanged: win.refreshMask()
                onYChanged: win.refreshMask()
                onWidthChanged: win.refreshMask()
                onHeightChanged: win.refreshMask()
            }

            mask: Region {
                id: inputMask
                item: !(root.showing && win.sized) ? null
                    : (root.dragging || root.resizing) ? backdrop
                    : inputRect
            }

            function emitMaskChanged() { inputMask.changed() }
            // Qt.callLater with the same function reference is coalesced into a single call
            function refreshMask() { Qt.callLater(win.emitMaskChanged) }

            onSizedChanged: refreshMask()
            onRevealChanged: refreshMask()

            Connections {
                target: root
                function onShowingChanged() { win.refreshMask() }
                function onWinWChanged()    { win.refreshMask() }
                function onWinHChanged()    { win.refreshMask() }
                function onDraggingChanged() { win.refreshMask() }
                function onResizingChanged() { win.refreshMask() }
            }

            // First-launch safety net: re-assert the region after things have settled.
            Timer {
                running: root.showing
                interval: 400
                repeat: false
                onTriggered: win.refreshMask()
            }
            Timer {
                running: root.showing
                interval: 1500
                repeat: false
                onTriggered: win.refreshMask()
            }

            function syncSize() {
                root.winW = width
                root.winH = height
                if (width > 0 && height > 0) {
                    root.applySnap(root.snapPosition)
                    sized = true
                }
            }

            onWidthChanged: syncSize()
            onHeightChanged: syncSize()
            Component.onCompleted: syncSize()

            // ---- jump to a header chosen in the search ----
            property string scrollTitle: ""

            Connections {
                target: root
                function onSectionRequested() { sectionTimer.restart() }
            }
            Timer { id: sectionTimer; interval: 180; onTriggered: win.gotoSection() }
            Timer { id: scrollTimer; interval: 100; onTriggered: win.scrollToTitle(win.scrollTitle) }
            NumberAnimation { id: scrollAnim; property: "contentY"; duration: 220; easing.type: Easing.OutCubic }

            function gotoSection() {
                const e = root.pendingSection
                root.pendingSection = null
                const pg = pageLoader.item
                if (!e || !pg) return
                // unfold the section (and its group) if the page can fold
                const keys = [e.parentKey, e.key]
                for (let i = 0; i < keys.length; i++) {
                    const k = keys[i]
                    if (k && typeof pg.isCollapsed === "function" && pg.isCollapsed(k))
                        pg.toggleSection(k)
                }
                scrollTitle = e.name
                scrollTimer.restart()      // wait for the unfolded layout
            }

            function scrollToTitle(title) {
                const pg = pageLoader.item
                if (!pg) return
                const want = title.toUpperCase()
                let best = null
                // the header is the biggest visible text with that exact content
                // (this avoids buttons that happen to share the word)
                function walk(it) {
                    if (!it) return
                    if (typeof it.text === "string" && it.visible && it.font
                            && it.text.toUpperCase() === want
                            && (!best || it.font.pixelSize > best.font.pixelSize))
                        best = it
                    const kids = it.children
                    for (let i = 0; i < kids.length; i++) walk(kids[i])
                    if (it.contentItem && it.contentItem !== it) walk(it.contentItem)
                }
                walk(pg)
                if (!best) return
                let f = best.parent
                while (f && !(f.contentY !== undefined && f.contentHeight !== undefined))
                    f = f.parent
                if (!f) return
                const p = best.mapToItem(f.contentItem, 0, 0)
                const maxY = Math.max(0, f.contentHeight - f.height)
                scrollAnim.stop()
                scrollAnim.target = f
                scrollAnim.to = Math.max(0, Math.min(maxY, p.y - 12))
                scrollAnim.start()
            }

            // Ctrl+F: expand the sidebar if collapsed, focus the search box and select its text
            function focusSearch() {
                if (root.sidebarCollapsed)
                    root.toggleSidebar()
                searchInput.forceActiveFocus()
                searchInput.selectAll()
            }

            Shortcut {
                sequence: "Ctrl+F"
                context: Qt.WindowShortcut
                enabled: root.showing
                onActivated: win.focusSearch()
            }

            // Tab stops: move real keyboard focus to match root.focusTarget
            Connections {
                target: root
                function onFocusTargetChanged() {
                    if (root.focusTarget === "search") {
                        if (!searchInput.activeFocus) {
                            searchInput.forceActiveFocus()
                            searchInput.selectAll()
                        }
                    } else if (searchInput.activeFocus) {
                        backdrop.forceActiveFocus()
                    }
                }
            }

            // Invisible full-window item that holds keyboard focus (Esc / Tab handling).
            // It has no MouseArea, and is outside the input region, so clicking outside
            // the card goes to the windows underneath.
            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: "transparent"

                focus: root.showing
                // Esc only closes settings while the pointer is over the card
                Keys.onEscapePressed: if (card.hovered) root.hide()
                Keys.onPressed: function (event) {
                    if (event.key === Qt.Key_Backtab ||
                    (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                        root.prevPage()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Tab) {
                        root.nextPage()
                        event.accepted = true
                    } else if (root.focusTarget === "collapse" &&
                               (event.key === Qt.Key_Return || event.key === Qt.Key_Enter ||
                                event.key === Qt.Key_Space)) {
                        root.toggleSidebar()
                        event.accepted = true
                    }
                }
            }

            // Keeps the 3D tilt/parallax, but with OSD-like timing (see PerspectivePanel.qml).
            PerspectivePanel {
                id: card
                // whole pixels so the cached texture is never sampled between pixels
                x: Math.round(root.cardX)
                y: Math.round(root.cardY)
                width: Math.round(root.cardWidth)
                height: Math.round(root.cardHeight)
                open: win.reveal

                cacheContent: true
                prewarm: win.sized && !life.opened
                fadeDuration: 260
                popDuration: 340
                tiltDuration: 380
                popEasing: Easing.OutCubic
                closedScale: 0.7

                Behavior on x      { enabled: !root.dragging && !root.resizing && win.reveal; NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                Behavior on y      { enabled: !root.dragging && !root.resizing && win.reveal; NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                Behavior on width  { enabled: !root.dragging && !root.resizing && win.reveal; NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: !root.dragging && !root.resizing && win.reveal; NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.bg
                    radius: Theme.radius
                    border.color: Theme.accent
                    border.width: Theme.settingsBorder ? 1 : 0
                    scale: Theme.settingsScale
                    transformOrigin: Item.Center
                    BackgroundImage {
                        id: bgPic
                        anchors.fill: parent
                        anchors.margins: Theme.settingsBorder ? 1 : 0
                        radius: Math.max(0, Theme.radius - (Theme.settingsBorder ? 1 : 0))
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {}
                    }

                    // drag strip: invisible, runs along the whole top edge of the card
                    MouseArea {
                        id: dragArea
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                        }
                        height: 16
                        acceptedButtons: Qt.LeftButton
                        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real pressX: 0
                        property real pressY: 0
                        property real startX: 0
                        property real startY: 0
                        property bool moved: false

                        onPressed: function (mouse) {
                            var p = dragArea.mapToItem(backdrop, mouse.x, mouse.y)
                            pressX = p.x
                            pressY = p.y
                            startX = root.cardX
                            startY = root.cardY
                            moved = false
                            root.dragging = true
                        }

                        onPositionChanged: function (mouse) {
                            if (!root.dragging) return
                            var p = dragArea.mapToItem(backdrop, mouse.x, mouse.y)
                            moved = true
                            root.cardX = root.clampX(startX + (p.x - pressX))
                            root.cardY = root.clampY(startY + (p.y - pressY))
                        }

                        onReleased: {
                            if (!root.dragging) return
                            if (moved) root.finishDrag()
                            else root.dragging = false
                        }

                        onCanceled: {
                            if (!root.dragging) return
                            if (moved) root.finishDrag()
                            else root.dragging = false
                        }
                    }

                    // snap buttons on the original tab (tab is visual only now;
                    // dragging is handled by the full-width strip above)
                    Item {
                        id: positionHandle
                        width: 100
                        height: 9
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                        }

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                id: tabPath
                                property real w: positionHandle.width
                                property real h: positionHandle.height
                                property real r: 6
                                property real fx: 0
                                property real fy: 0

                                strokeColor: Theme.accent
                                strokeWidth: 1
                                fillColor: "transparent"
                                capStyle: ShapePath.FlatCap

                                startX: 0.5 - fx
                                startY: 0.5

                                PathArc {
                                    x: 0.5; y: tabPath.fy + 0.5
                                    radiusX: tabPath.fx; radiusY: tabPath.fy
                                    direction: PathArc.Clockwise
                                }
                                PathLine { x: 0.5; y: tabPath.h - tabPath.r }
                                PathArc {
                                    x: tabPath.r + 0.5; y: tabPath.h - 0.5
                                    radiusX: tabPath.r; radiusY: tabPath.r
                                    direction: PathArc.Counterclockwise
                                }
                                PathLine { x: tabPath.w - tabPath.r - 0.5; y: tabPath.h - 0.5 }
                                PathArc {
                                    x: tabPath.w - 0.5; y: tabPath.h - tabPath.r
                                    radiusX: tabPath.r; radiusY: tabPath.r
                                    direction: PathArc.Counterclockwise
                                }
                                PathLine { x: tabPath.w - 0.5; y: tabPath.fy + 0.5 }
                                PathArc {
                                    x: tabPath.w - 0.5 + tabPath.fx; y: 0.5
                                    radiusX: tabPath.fx; radiusY: tabPath.fy
                                    direction: PathArc.Clockwise
                                }
                            }
                        }

                        Row {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -1
                            spacing: 20

                            Text {
                                text: "\uf077"
                                font.family: Theme.iconFont
                                font.pixelSize: 9
                                color: snapTopMouse.containsMouse ? Theme.accent : Theme.textDim
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: 1
                                MouseArea { id: snapTopMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.snapTop() }
                            }
                            Text {
                                text: "\uf4c3"
                                font.family: Theme.iconFont
                                font.pixelSize: 8
                                color: Theme.textDim
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: 1
                                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.snapCenter() }
                            }
                            Text {
                                text: "\uf078"
                                font.family: Theme.iconFont
                                font.pixelSize: 9
                                color: snapBottomMouse.containsMouse ? Theme.accent : Theme.textDim
                                anchors.verticalCenter: parent.verticalCenter
                                MouseArea { id: snapBottomMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.snapBottom() }
                            }
                        }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 15

                        // ---- sidebar (collapsible) ----
                        Column {
                            id: sidebar
                            width: (root.sidebarCollapsed ? root.sidebarCollapsedWidth : root.sidebarExpandedWidth) + 2
                            height: parent.height
                            spacing: 10
                            clip: true

                            Behavior on width { enabled: !root.sidebarResizing; NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                            Item {
                                id: sidebarHeader
                                width: parent.width
                                height: 26
                                clip: true

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 6
                                    spacing: 10

                                    Rectangle {
                                        id: collapseButton
                                        width: 26
                                        height: 26
                                        radius: Theme.radius
                                        readonly property bool kbFocus: root.focusTarget === "collapse"

                                        color: "transparent"
                                        border.width: 1
                                        border.color: (kbFocus || collapseMouse.containsMouse)
                                            ? Theme.accent
                                            : Theme.border

                                        Behavior on color        { ColorAnimation { duration: Theme.animFast } }
                                        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                                        // ChatGPT-style sidebar icon
                                        Item {
                                            anchors.centerIn: parent
                                            width: 12
                                            height: 12

                                            // Rounded window outline
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 2.5
                                                color: "transparent"
                                                border.width: 1.2
                                                border.color: (collapseMouse.containsMouse || collapseButton.kbFocus)
                                                    ? Theme.accent
                                                    : Theme.textDim
                                            }

                                            // Sidebar divider
                                            Rectangle {
                                                x: root.sidebarCollapsed ? 4 : 5
                                                y: 1.5
                                                width: 1.2
                                                height: parent.height - 3
                                                radius: 1
                                                color: (collapseMouse.containsMouse || collapseButton.kbFocus)
                                                    ? Theme.accent
                                                    : Theme.textDim

                                                Behavior on x { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                                            }
                                        }

                                        MouseArea {
                                            id: collapseMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleSidebar()
                                        }
                                    }

                                    // Search box (replaces the old "SETTINGS" title)
                                    Rectangle {
                                        id: searchBox
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: root.sidebarExpandedWidth - 6 - collapseButton.width - 10
                                        height: 26
                                        radius: Theme.radius
                                        color: "transparent"
                                        border.width: 1
                                        border.color: searchInput.activeFocus
                                            ? Theme.accent
                                            : Theme.border
                                        opacity: root.sidebarCollapsed ? 0 : 1

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: Theme.animFast
                                                easing.type: Easing.OutCubic
                                            }
                                        }

                                        Text {
                                            id: searchIcon
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰍉"
                                            font.family: Theme.iconFont
                                            font.pixelSize: 12
                                            color: searchInput.activeFocus
                                                ? Theme.accent
                                                : Theme.textDim
                                            visible: !Theme.hideSettingsIcons
                                        }

                                        TextInput {
                                            id: searchInput
                                            anchors.left: Theme.hideSettingsIcons
                                                ? parent.left
                                                : searchIcon.right
                                            anchors.leftMargin: 8
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            clip: true
                                            enabled: !root.sidebarCollapsed
                                            color: Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            selectByMouse: true

                                            onTextChanged: root.searchQuery = text

                                            // Tab / Shift+Tab keep working while typing in the search box
                                            Keys.onPressed: function (event) {
                                                if (event.key === Qt.Key_Backtab ||
                                                    (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                                                    root.prevPage()
                                                    event.accepted = true
                                                } else if (event.key === Qt.Key_Tab) {
                                                    root.nextPage()
                                                    event.accepted = true
                                                }
                                            }

                                            // clicking into the box makes it the current tab stop
                                            onActiveFocusChanged: {
                                                if (activeFocus)
                                                    root.focusTarget = "search"
                                                else if (root.focusTarget === "search")
                                                    root.focusTarget = "page"
                                            }

                                            // Enter jumps to the first match
                                            onAccepted: {
                                                if (root.filteredNavItems.length > 0)
                                                    root.openEntry(root.filteredNavItems[0])
                                            }

                                            // Esc clears the box first; a further Esc closes settings,
                                            // but only while the pointer is over the card
                                            Keys.onEscapePressed: {
                                                if (text !== "") {
                                                    root.searchQuery = ""
                                                } else if (card.hovered) {
                                                    focus = false
                                                    root.hide()
                                                }
                                            }

                                            // Keep the box in sync when searchQuery is cleared from outside
                                            Connections {
                                                target: root
                                                function onSearchQueryChanged() {
                                                    if (searchInput.text !== root.searchQuery)
                                                        searchInput.text = root.searchQuery
                                                }
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: ""
                                                font: parent.font
                                                color: Theme.textDim
                                                visible: parent.text === "" && !parent.activeFocus
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: !root.sidebarCollapsed
                                            acceptedButtons: Qt.NoButton
                                            hoverEnabled: true
                                            cursorShape: Qt.IBeamCursor
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "transparent"
                            }

                            Flickable {
                                id: sidebarFlickable
                                width: parent.width
                                height: Math.max(0, sidebar.height - sidebarHeader.height - 1 - sidebar.spacing * 2)
                                contentWidth: width
                                contentHeight: navColumn.height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: contentHeight > height
                                opacity: 1
                                visible: true
                                enabled: true

                                WheelHandler {
                                    target: sidebarFlickable
                                    property: "contentY"
                                    onActiveChanged: {
                                        if (!active)
                                            sidebarFlickable.returnToBounds()
                                    }
                                }

                                Column {
                                    id: navColumn
                                    width: sidebarFlickable.width
                                    spacing: 4

                                    Repeater {
                                        model: root.filteredNavItems
                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            readonly property bool isSelected: modelData.kind !== "section"
                                                                               && root.selectedIndex === modelData.origIndex

                                            width: sidebar.width - 2
                                            height: 38
                                            radius: Theme.radius
                                            color: isSelected
                                                ? Theme.alpha(Theme.accent, 0.12)
                                                : "transparent"
                                            border.width: isSelected ? 1 : 0
                                            border.color: Theme.accent

                                            // Icon – always visible, centers itself when collapsed.
                                            // The glyph is centered by its visible ink, so every icon font lines up.
                                            Item {
                                                id: navIcon
                                                visible: !Theme.hideSettingsIcons
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: Math.floor((root.sidebarCollapsedWidth - width) / 2)
                                                width: 19
                                                height: 20

                                                TextMetrics {
                                                    id: navIconMetrics
                                                    text: modelData.icon
                                                    font.family: modelData.tabler ? Theme.tabler300Font : Theme.iconFont
                                                    font.pixelSize: modelData.page === "BluetoothPage" ? 15 : 14
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    x: Math.round(navIcon.width / 2
                                                                  - (navIconMetrics.tightBoundingRect.x
                                                                     + navIconMetrics.tightBoundingRect.width / 2))
                                                    text: modelData.icon
                                                    font.family: navIconMetrics.font.family
                                                    font.pixelSize: navIconMetrics.font.pixelSize
                                                    color: isSelected ? Theme.text : Theme.textDim
                                                }
                                            }

                                            // Label – only visible when expanded
                                            Text {
                                                opacity: root.sidebarCollapsed ? 0 : 1
                                                Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: navIcon.right
                                                anchors.leftMargin: 10
                                                height: 20
                                                verticalAlignment: Text.AlignVCenter
                                                visible: modelData.kind !== "section"
                                                text: modelData.name
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 13
                                                color: isSelected ? Theme.text : Theme.textDim
                                            }

                                            // header result: title + the page it belongs to
                                            Column {
                                                visible: modelData.kind === "section"
                                                opacity: root.sidebarCollapsed ? 0 : 1
                                                Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: navIcon.right
                                                anchors.leftMargin: 10
                                                spacing: 0
                                                Text {
                                                    text: modelData.name
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    color: Theme.text
                                                }
                                                Text {
                                                    text: modelData.pageName ?? ""
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    color: Theme.textDim
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.openEntry(modelData)
                                                    if (root.focusTarget !== "search")
                                                        backdrop.forceActiveFocus()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ---- sidebar divider + thin drag handle ----
                        // 1px line; the MouseArea is a few px wider so it's easy to grab.
                        // Drag to resize the sidebar, double-click to reset its width.
                        Item {
                            id: sidebarDivider
                            width: 1
                            height: parent.height
                            z: 5

                            Rectangle {
                                anchors.fill: parent
                                color: !root.sidebarCollapsed
                                       && (sidebarResizeArea.containsMouse || root.sidebarResizing)
                                    ? Theme.accent
                                    : "transparent"

                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            }

                            MouseArea {
                                id: sidebarResizeArea
                                x: -Math.floor(root.sidebarHandleHitWidth / 2)
                                width: root.sidebarHandleHitWidth
                                height: parent.height
                                enabled: !root.sidebarCollapsed
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.SplitHCursor

                                property real pressX: 0
                                property real startW: 0

                                onPressed: function (mouse) {
                                    pressX = sidebarResizeArea.mapToItem(null, mouse.x, mouse.y).x
                                    startW = root.sidebarExpandedWidth
                                    root.sidebarResizing = true
                                }

                                onPositionChanged: function (mouse) {
                                    if (!pressed || !root.sidebarResizing) return
                                    var px = sidebarResizeArea.mapToItem(null, mouse.x, mouse.y).x
                                    root.setSidebarWidth(startW + (px - pressX))
                                }

                                onReleased: if (root.sidebarResizing) root.finishSidebarResize()
                                onCanceled: if (root.sidebarResizing) root.finishSidebarResize()
                                onDoubleClicked: root.resetSidebarWidth()
                            }
                        }

                        // ---- page area: one page loaded at a time ----
                        Item {
                            width: parent.width - sidebar.width - 29
                            height: parent.height
                            clip: true

                            Loader {
                                id: pageLoader
                                anchors.fill: parent
                                active: true
                                asynchronous: true
                                source: "pages/"
                                    + root.navItems[root.selectedIndex].page
                                    + ".qml"

                                // quick fade for every freshly loaded page
                                onLoaded: {
                                    fadeIn.restart()
                                    if (root.pendingSection) sectionTimer.restart()
                                    // The previous page (and whichever slider had focus) was destroyed,
                                    // so hand keyboard focus back to the backdrop or Esc/Tab stop working.
                                    if (root.focusTarget !== "search")
                                        backdrop.forceActiveFocus()
                                }

                                SequentialAnimation {
                                    id: fadeIn

                                    PropertyAction {
                                        target: pageLoader
                                        property: "opacity"
                                        value: 0
                                    }

                                    NumberAnimation {
                                        target: pageLoader
                                        property: "opacity"
                                        to: 1
                                        duration: 120
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                            Connections {
                                target: pageLoader.item
                                ignoreUnknownSignals: true   // other pages don't have these signals
                                function onCloseRequested() { root.hide() }
                                function onSearchFocusReleased() { backdrop.forceActiveFocus() }
                            }
                        }
                    }

                    // ---- corner resize grips ----
                    Repeater {
                        model: ["bl", "br"] 

                        delegate: MouseArea {
                            id: grip
                            required property string modelData

                            width: root.resizeGripSize
                            height: root.resizeGripSize
                            x: modelData.charAt(1) === "l" ? 0 : parent.width - width
                            y: modelData.charAt(0) === "t" ? 0 : parent.height - height
                            z: 10
                            acceptedButtons: Qt.LeftButton
                            hoverEnabled: true
                            cursorShape: (modelData === "tl" || modelData === "br")
                                ? Qt.SizeFDiagCursor
                                : Qt.SizeBDiagCursor

                            property real pressX: 0
                            property real pressY: 0
                            property real sx: 0
                            property real sy: 0
                            property real sw: 0
                            property real sh: 0

                            onPressed: function (mouse) {
                                var p = grip.mapToItem(null, mouse.x, mouse.y)
                                pressX = p.x
                                pressY = p.y
                                sx = root.cardX
                                sy = root.cardY
                                sw = root.cardWidth
                                sh = root.cardHeight
                                root.resizing = true
                            }

                            onPositionChanged: function (mouse) {
                                if (!pressed || !root.resizing) return
                                var p = grip.mapToItem(null, mouse.x, mouse.y)
                                root.resizeCard(modelData, sx, sy, sw, sh,
                                                p.x - pressX, p.y - pressY)
                            }

                            onReleased: if (root.resizing) root.finishResize()
                            onCanceled: if (root.resizing) root.finishResize()
                        }
                    }
                    // ---- invisible top-right close hotspot ----
                    MouseArea {
                        id: closeCorner
                        width: root.resizeGripSize
                        height: root.resizeGripSize
                        anchors.top: parent.top
                        anchors.right: parent.right
                        z: 10
                        acceptedButtons: Qt.LeftButton
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.hide()
                    }
                }
            }
        }
    }
}