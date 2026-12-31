import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Audio visualizer card: three styles (bars, wave, ring). Same structure as ClockOsd.qml.
// Audio data comes from cava (same setup as MediaOsd.qml, separate config file).
//
//   qs ipc call visualizer toggle      (also: show / hide / pin)
//
// Card: drag to move, click to hide (optional), right-click opens the Widgets page.
// Look is edited from the Widgets page, which writes
//   ~/.config/quickshell/state/visualizerosd-state.json
//
// Hook-up: add `VisualizerOsd {}` to shell.qml next to `ClockOsd {}`.
Scope {
    id: root

    // ---- style -------------------------------------------------------------------
    property string style: "ring"        // bars | wave | ring
    property bool mirror: true          // bars/wave: grow from the centre line, ring: left/right symmetric
    property bool roundCaps: true        // rounded bar ends
    property real vizRotation: 0         // degrees, set with the rotate button
    property bool rotating: false
    property bool resizing: false

    // ---- duplicate (bars / wave only) ---------------------------------------------
    property bool dupOn: false
    property real dupOffsetX: 0
    property real dupOffsetY: 150
    property real dupRotation: 0         // degrees, the duplicate's own angle
    property int dupVizWidth: 16384      // duplicate's own width (when dupCustomWidth is on)
    property bool dupCustomWidth: false  // false = duplicate fills the screen width
    readonly property bool isRing: style === "ring" || style === "ringwave"
    readonly property bool dupActive: dupOn && !isRing

    // ---- behaviour ---------------------------------------------------------------
    property bool clickToHide: false
    property bool onTop: false           // false = below windows (desktop style)
    property bool showOnStartup: false
    property bool pinToWorkspace: false

    // ---- look --------------------------------------------------------------------
    property int vizWidth: 16384         // wider than any screen = full width (clamped to the window)           // bars / wave
    property int vizHeight: 100          // bars / wave
    property bool customWidth: false     // false = fill the screen width
    property int ringSize: 500           // ring diameter
    property int ringInner: 45           // ring: inner radius in % of the outer radius
    property bool ringInnerBars: true    // ring: second set of bars pointing inward
    property int innerBarSize: 90        // ring: inner bar max length, % of the inner radius
    property int barCount: 56
    property int barSpacing: 10          // bars / ring
    property int barFps: 30
    property int sensitivity: 100
    property int lineWidth: 1            // wave line thickness
    property int fillOpacity: 25         // wave fill (0 = no fill)
    property int padding: 0
    property int cardRadius: 24
    property int vizOpacity: 70
    property int bgOpacity: 0
    property int borderOpacity: 0
    property int borderWidth: 1

    property string vizColor: "accent2"
    property bool vizCustom: false       // use vizHex instead of the theme colour
    property string vizHex: "#ffffff"    // #RRGGBB
    property bool dupOwnColor: false     // duplicate uses its own colour
    property string dupColor: "accent"
    property bool dupCustom: false       // use dupHex instead of the theme colour
    property string dupHex: "#ff66aa"
    property bool innerOwnColor: false   // ring inner bars use their own colour
    property string innerColor: "accent"
    property bool innerCustom: false     // use innerHex instead of the theme colour
    property string innerHex: "#66ccff"
    property string bgColor: "bg"
    property string borderColor: "accent2"

    // ---- position (drag offset from the screen centre) ---------------------------
    property real offsetX: 0
    property real offsetY: 0
    property bool dragging: false

    // ---- tilt (pose = pointer position, -0.5..0.5) -------------------------------
    property int tiltStrength: 0
    property bool tiltFrozen: false
    property real tiltPosX: 0
    property real tiltPosY: 0
    property bool dupTiltFrozen: false
    property real dupTiltPosX: 0
    property real dupTiltPosY: 0
    property real winW: 0
    property real winH: 0
    readonly property int keepVisible: 40

    // ---- state -------------------------------------------------------------------
    property bool shown: false
    property bool wasShown: false
    property bool initDone: false
    property bool pinned: false
    property bool previewing: false
    property bool windowPinned: false
    property real cardW: 200
    property real cardH: 100
    property Item windowHost: null
    readonly property bool pinnedHere: pinned || windowPinned

    onPinToWorkspaceChanged: { pinned = false; windowPinned = false }
    onWindowPinnedChanged: if (!windowPinned) winDragging = false

    // ---- pinned window size (fits the rotated card) --------------------------
    property bool mainRotating: false
    // a fixed square while rotating, so the window doesn't resize on every step
    readonly property int pinW: Math.ceil(mainRotating && !isRing ? Math.hypot(cardW, cardH) : boxW(cardW, cardH, vizRotation))
    readonly property int pinH: Math.ceil(mainRotating && !isRing ? Math.hypot(cardW, cardH) : boxH(cardW, cardH, vizRotation))

    // ---- dragging the pinned window ------------------------------------------
    property bool winDragging: false
    property bool winMoved: false
    property var gridRef: null
    property var winScreen: null
    property var cursorStart: null
    property real grabX: 0; property real grabY: 0

    function focusedScreen() {
        var want = Hyprland.focusedMonitor?.name
        for (var i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === want) return Quickshell.screens[i]
        return Quickshell.screens[0]
    }

    // put the pinned window where offsetX / offsetY say
    function moveWindow(scr) {
        var x = Math.round(scr.x + scr.width / 2 + offsetX - pinW / 2)
        var y = Math.round(scr.y + scr.height / 2 + offsetY - pinH / 2)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^visualizerosd$" })')
    }

    function startWindowDrag(px, py) {
        grabX = px; grabY = py
        cursorStart = null
        winMoved = false
        winScreen = focusedScreen()
        winDragging = true
    }

    function dragWindow(line) {
        if (!winDragging || !gridRef) return
        var c = line.split(",")
        var cx = parseFloat(c[0]), cy = parseFloat(c[1])
        if (isNaN(cx) || isNaN(cy)) return
        if (!cursorStart) { cursorStart = Qt.point(cx, cy); return }
        if (!winMoved && Math.abs(cx - cursorStart.x) + Math.abs(cy - cursorStart.y) < 4) return
        winMoved = true

        var scr = winScreen
        var x = cx - grabX + pinW / 2 - (scr.x + scr.width / 2)
        var y = cy - grabY + pinH / 2 - (scr.y + scr.height / 2)
        var s = gridRef.snap(x, y, pinW, pinH)
        setPosition(s.x, s.y, pinW, pinH)
        moveWindow(scr)
    }

    Process {
        running: root.winDragging
        command: ["sh", "-c", "while :; do hyprctl cursorpos || exit; sleep 0.016; done"]
        stdout: SplitParser { onRead: data => root.dragWindow(data) }
    }

    function togglePinned() {
        if (windowPinned) {
            windowPinned = false
            if (previewing) shown = wasShown
        } else if (pinToWorkspace) {
            windowPinned = true
        } else {
            pinned = !pinned
            if (!pinned && previewing) shown = wasShown
        }
    }

    readonly property var colorChoices: ["text", "textDim", "accent", "accent2", "bg", "black", "white"]
    readonly property var styleChoices: ["bars", "wave", "ring", "ringwave"]

    function themeColor(id) {
        switch (id) {
        case "text":    return Theme.text
        case "textDim": return Theme.textDim
        case "accent":  return Theme.accent
        case "accent2": return Theme.accent2 !== undefined ? Theme.accent2 : Theme.accent
        case "bg":      return Theme.bg
        case "black":   return Qt.rgba(0, 0, 0, 1)
        case "white":   return Qt.rgba(1, 1, 1, 1)
        }
        return Theme.text
    }
    // theme colour, or the custom hex when it is switched on and valid
    readonly property color vizBase: (vizCustom && /^#[0-9a-fA-F]{6}$/.test(vizHex)) ? vizHex : themeColor(vizColor)
    readonly property color dupBase: !dupOwnColor ? vizBase
        : (dupCustom && /^#[0-9a-fA-F]{6}$/.test(dupHex)) ? dupHex : themeColor(dupColor)
    readonly property color innerBase: !innerOwnColor ? vizBase
        : (innerCustom && /^#[0-9a-fA-F]{6}$/.test(innerHex)) ? innerHex : themeColor(innerColor)

    // size of the upright box around a rotated card (used for grabbing and clamping)
    function boxW(w, h, deg) {
        if (isRing) return w
        var a = deg * Math.PI / 180
        return Math.abs(w * Math.cos(a)) + Math.abs(h * Math.sin(a))
    }
    function boxH(w, h, deg) {
        if (isRing) return h
        var a = deg * Math.PI / 180
        return Math.abs(w * Math.sin(a)) + Math.abs(h * Math.cos(a))
    }
    function solid(c, pct) { return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, pct / 100))) }
    function fade(c, pct) { return Qt.rgba(c.r, c.g, c.b, c.a * Math.max(0, Math.min(1, pct / 100))) }
    // CSS colour string for the canvas
    function css(c, a) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + ","
               + Math.round(c.b * 255) + "," + (c.a * Math.max(0, Math.min(1, a))) + ")"
    }

    // smooth curve through points (quadratic through the midpoints)
    function traceCurve(ctx, pts, first) {
        if (pts.length < 2) return
        if (first) ctx.moveTo(pts[0].x, pts[0].y); else ctx.lineTo(pts[0].x, pts[0].y)
        for (var i = 1; i < pts.length - 1; i++) {
            var mx = (pts[i].x + pts[i + 1].x) / 2
            var my = (pts[i].y + pts[i + 1].y) / 2
            ctx.quadraticCurveTo(pts[i].x, pts[i].y, mx, my)
        }
        var last = pts[pts.length - 1]
        ctx.lineTo(last.x, last.y)
    }

    // smooth closed curve through points (quadratic through the midpoints)
    function traceClosed(ctx, pts) {
        var n = pts.length
        if (n < 3) return
        ctx.moveTo((pts[n - 1].x + pts[0].x) / 2, (pts[n - 1].y + pts[0].y) / 2)
        for (var i = 0; i < n; i++) {
            var nx = pts[(i + 1) % n]
            ctx.quadraticCurveTo(pts[i].x, pts[i].y, (pts[i].x + nx.x) / 2, (pts[i].y + nx.y) / 2)
        }
        ctx.closePath()
    }

    // ---- saved settings (written by the Widgets page) ----------------------------
    readonly property var numSpec: ({
        vizWidth:      { min: 60, max: 16384, def: 16384 },
        dupVizWidth:   { min: 60, max: 16384, def: 16384 },
        vizHeight:     { min: 20, max: 600,  def: 100 },
        ringSize:      { min: 80, max: 800,  def: 500 },
        ringInner:     { min: 10, max: 90,   def: 45 },
        innerBarSize:  { min: 10, max: 90,   def: 90 },
        barCount:      { min: 4,  max: 128,  def: 56 },
        barSpacing:    { min: 0,  max: 30,   def: 10 },
        barFps:        { min: 5,  max: 144,  def: 30 },
        sensitivity:   { min: 20, max: 300,  def: 100 },
        lineWidth:     { min: 1,  max: 12,   def: 1 },
        fillOpacity:   { min: 0,  max: 100,  def: 25 },
        padding:       { min: 0,  max: 80,   def: 0 },
        cardRadius:    { min: 0,  max: 80,   def: 24 },
        vizOpacity:    { min: 0,  max: 100,  def: 70 },
        bgOpacity:     { min: 0,  max: 100,  def: 0 },
        borderOpacity: { min: 0,  max: 100,  def: 0 },
        borderWidth:   { min: 0,  max: 4,    def: 1 },
        tiltStrength:  { min: 0,  max: 70,   def: 0 }
    })
    readonly property var boolKeys: ["mirror", "roundCaps", "ringInnerBars", "clickToHide", "onTop", "showOnStartup", "pinToWorkspace", "dupOn", "customWidth", "dupCustomWidth", "vizCustom", "dupOwnColor", "dupCustom", "innerOwnColor", "innerCustom", "tiltFrozen", "dupTiltFrozen"]
    readonly property var colorKeys: ["vizColor", "bgColor", "borderColor", "dupColor", "innerColor"]

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/visualizerosd-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: { if (!root.dragging && !root.winDragging && !root.rotating && !root.resizing) reload() }

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                if (typeof s.offsetX === "number") root.offsetX = s.offsetX
                if (typeof s.offsetY === "number") root.offsetY = s.offsetY
                if (typeof s.dupOffsetX === "number") root.dupOffsetX = s.dupOffsetX
                if (typeof s.dupOffsetY === "number") root.dupOffsetY = s.dupOffsetY
                if (typeof s.tiltPosX === "number") root.tiltPosX = s.tiltPosX
                if (typeof s.tiltPosY === "number") root.tiltPosY = s.tiltPosY
                if (typeof s.dupTiltPosX === "number") root.dupTiltPosX = s.dupTiltPosX
                if (typeof s.dupTiltPosY === "number") root.dupTiltPosY = s.dupTiltPosY
                Object.keys(root.numSpec).forEach(function (k) {
                    if (typeof s[k] === "number")
                        root[k] = Math.max(root.numSpec[k].min, Math.min(root.numSpec[k].max, Math.round(s[k])))
                })
                root.boolKeys.forEach(function (k) { if (typeof s[k] === "boolean") root[k] = s[k] })
                root.colorKeys.forEach(function (k) {
                    if (typeof s[k] === "string" && root.colorChoices.indexOf(s[k]) >= 0) root[k] = s[k]
                })
                if (typeof s.style === "string" && root.styleChoices.indexOf(s.style) >= 0) root.style = s.style
                if (typeof s.vizHex === "string" && /^#[0-9a-fA-F]{6}$/.test(s.vizHex)) root.vizHex = s.vizHex
                if (typeof s.dupHex === "string" && /^#[0-9a-fA-F]{6}$/.test(s.dupHex)) root.dupHex = s.dupHex
                if (typeof s.innerHex === "string" && /^#[0-9a-fA-F]{6}$/.test(s.innerHex)) root.innerHex = s.innerHex
                root.vizRotation = typeof s.vizRotation === "number" ? s.vizRotation : 0
                root.dupRotation = typeof s.dupRotation === "number" ? s.dupRotation : 0
            } catch (e) {
                console.warn("visualizerosd: could not read saved state:", e)
            }
            if (!root.initDone) {
                root.initDone = true
                if (root.showOnStartup) root.shown = true
            }
        }
    }

    // ---- dragging ----------------------------------------------------------------
    function setPosition(x, y, w, h) {
        var nx = x, ny = y
        if (winW > 0 && winH > 0) {
            nx = Math.max(keepVisible - winW / 2 - w / 2, Math.min(winW / 2 - keepVisible + w / 2, x))
            ny = Math.max(keepVisible - winH / 2 - h / 2, Math.min(winH / 2 - keepVisible + h / 2, y))
        }
        offsetX = nx; offsetY = ny
    }

    function savePosition() {
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        s.offsetX = Math.round(offsetX)
        s.offsetY = Math.round(offsetY)
        s.vizRotation = Math.round(vizRotation * 10) / 10
        s.dupRotation = Math.round(dupRotation * 10) / 10
        s.vizWidth = vizWidth
        s.customWidth = customWidth
        s.dupVizWidth = dupVizWidth
        s.dupCustomWidth = dupCustomWidth
        s.dupOn = dupOn
        s.dupOffsetX = Math.round(dupOffsetX)
        s.dupOffsetY = Math.round(dupOffsetY)
        s.tiltFrozen = tiltFrozen
        s.tiltPosX = tiltPosX
        s.tiltPosY = tiltPosY
        s.dupTiltFrozen = dupTiltFrozen
        s.dupTiltPosX = dupTiltPosX
        s.dupTiltPosY = dupTiltPosY
        stateFile.setText(JSON.stringify(s, null, 2))
    }

    // same clamping as setPosition, for the duplicate
    function setDupPosition(x, y, w, h) {
        var nx = x, ny = y
        if (winW > 0 && winH > 0) {
            nx = Math.max(keepVisible - winW / 2 - w / 2, Math.min(winW / 2 - keepVisible + w / 2, x))
            ny = Math.max(keepVisible - winH / 2 - h / 2, Math.min(winH / 2 - keepVisible + h / 2, y))
        }
        dupOffsetX = nx; dupOffsetY = ny
    }

    // turning it on places it next to the original, toward the screen centre
    function setDup(on) {
        if (on && !dupOn) {
            dupRotation = vizRotation
            dupCustomWidth = customWidth
            dupVizWidth = vizWidth
            var w = boxW(cardW, cardH, vizRotation), h = boxH(cardW, cardH, vizRotation)
            var sx = Math.min(w + 20, winW / 4), sy = Math.min(h + 20, winH / 4)
            if (h > w) setDupPosition(offsetX + (offsetX > 0 ? -sx : sx), offsetY, w, h)
            else setDupPosition(offsetX, offsetY + (offsetY > 0 ? -sy : sy), w, h)
        }
        dupOn = on
        savePosition()
    }

    function openSettings() {
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }

    onShownChanged: {
        if (!shown) {
            pinned = false; windowPinned = false; dragging = false; rotating = false; resizing = false; previewing = false
            levels = []
        }
    }

    // ---- IPC ---------------------------------------------------------------------
    IpcHandler {
        target: "visualizer"
        function toggle(): void { root.shown = !root.shown }
        function show(): void { root.shown = true }
        function hide(): void { root.shown = false }
        function pin(): void { if (root.shown) root.togglePinned() }
        function preview(kind: string): void {
            if (!root.previewing) root.wasShown = root.shown
            root.shown = true
            root.previewing = true
            if (root.pinToWorkspace) root.windowPinned = true
            else root.pinned = true
        }
        function previewOff(): void {
            root.windowPinned = false
            root.pinned = false
            root.previewing = false
            root.shown = root.wasShown
        }
    }

    // ---- audio levels (cava) -----------------------------------------------------
    property var levels: []              // 0-100 per bar
    property bool cavaPaused: false

    Timer { id: cavaResume; interval: 350; onTriggered: root.cavaPaused = false }

    function restartCava() {
        if (cavaProcess.running) { cavaPaused = true; cavaResume.restart() }
    }
    onBarCountChanged: restartCava()
    onBarFpsChanged: restartCava()

    Process {
        id: cavaProcess
        running: root.shown && !root.cavaPaused

        command: [
            "sh", "-c",
            "printf '%s\\n' " +
            "'[general]' 'bars = " + root.barCount + "' 'framerate = " + root.barFps + "' " +
            "'[input]' 'method = pipewire' " +
            "'[output]' 'method = raw' 'raw_target = /dev/stdout' " +
            "'data_format = ascii' 'ascii_max_range = 100' " +
            "'bar_delimiter = 59' 'frame_delimiter = 10' " +
            "> /tmp/quickshell-cava-viz.conf && exec cava -p /tmp/quickshell-cava-viz.conf"
        ]

        stdout: SplitParser {
            onRead: data => {
                var parts = data.split(";"), n = root.barCount, out = new Array(n)
                for (var i = 0; i < n; i++) out[i] = parseInt(parts[i]) || 0
                root.levels = out
            }
        }
    }

    // ---- overlay window: only exists while shown ---------------------------------
    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: root.onTop || root.winDragging ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "visualizerosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                Region { item: root.windowPinned ? null : cardHit }
                Region { item: (root.dragging || root.rotating || root.resizing) ? scene : null }
                Region { item: root.dupActive ? dupHit : null }
            }

            onWidthChanged: root.winW = width
            onHeightChanged: root.winH = height
            Component.onCompleted: { root.winW = width; root.winH = height }

            Binding { target: root; property: "cardW"; value: card.width }
            Binding { target: root; property: "cardH"; value: card.height }

            Item {
                id: scene
                anchors.fill: parent

                SnapGrid {
                    id: snapGrid
                    active: root.dragging || root.winDragging
                    color: Theme.text
                    Component.onCompleted: root.gridRef = snapGrid
                }

                // invisible outlines of the grab areas, used by the click mask
                Item {
                    id: cardHit
                    width: da.width; height: da.height
                    x: (scene.width - width) / 2 + root.offsetX
                    y: (scene.height - height) / 2 + root.offsetY
                }
                Item {
                    id: dupHit
                    width: dupDa.width; height: dupDa.height
                    x: (scene.width - width) / 2 + root.dupOffsetX
                    y: (scene.height - height) / 2 + root.dupOffsetY
                }

                // duplicate of the visualizer (bars / wave only): same look, own position and angle
                Rectangle {
                    id: dupCard
                    visible: root.dupActive
                    readonly property real contentW: {
                        if (!(root.winW > 0)) return root.dupVizWidth
                        if (!root.dupCustomWidth) return Math.max(1, root.winW - root.padding * 2)
                        return Math.min(root.dupVizWidth, Math.ceil(Math.hypot(root.winW, root.winH)))
                    }
                    width: contentW + root.padding * 2
                    height: card.height
                    x: (scene.width - width) / 2 + root.dupOffsetX
                    y: (scene.height - height) / 2 + root.dupOffsetY
                    radius: card.radius
                    color: card.color
                    border.width: card.border.width
                    border.color: card.border.color

                    readonly property real outL: Math.max(0, -(x + dupDa.x))
                    readonly property real outT: Math.max(0, -(y + dupDa.y))
                    readonly property real outR: Math.max(0, x + dupDa.x + dupDa.width - scene.width)
                    readonly property bool hovering: dupHover.hovered || dupDaHover.hovered
                        || dupRotArea.containsMouse || dupCloseArea.containsMouse

                    HoverHandler { id: dupHover }

                    property real liveX: 0
                    property real liveY: 0
                    readonly property real poseX: root.dupTiltFrozen ? root.dupTiltPosX : liveX
                    readonly property real poseY: root.dupTiltFrozen ? root.dupTiltPosY : liveY
                    onHoveringChanged: if (!hovering) { liveX = 0; liveY = 0 }

                    function toggleFreeze() {
                        if (!root.dupTiltFrozen) { root.dupTiltPosX = liveX; root.dupTiltPosY = liveY }
                        root.dupTiltFrozen = !root.dupTiltFrozen
                        root.savePosition()
                    }

                    transform: [
                        Rotation {
                            origin.x: dupCard.width / 2; origin.y: dupCard.height / 2
                            axis { x: 1; y: 0; z: 0 }
                            angle: -dupCard.poseY * root.tiltStrength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        },
                        Rotation {
                            origin.x: dupCard.width / 2; origin.y: dupCard.height / 2
                            axis { x: 0; y: 1; z: 0 }
                            angle: dupCard.poseX * root.tiltStrength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        }
                    ]

                    // drag to move, right-click opens settings
                    MouseArea {
                        id: dupDa
                        anchors.centerIn: parent
                        width: root.boxW(dupCard.width, dupCard.height, root.dupRotation)
                        height: root.boxH(dupCard.width, dupCard.height, root.dupRotation)
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real pressX: 0; property real pressY: 0
                        property real startX: 0; property real startY: 0
                        property bool moved: false

                        HoverHandler {
                            id: dupDaHover
                            onPointChanged: {
                                if (!hovered || root.dragging || root.rotating || root.resizing) return
                                dupCard.liveX = Math.max(-0.5, Math.min(0.5, point.position.x / dupDa.width - 0.5))
                                dupCard.liveY = Math.max(-0.5, Math.min(0.5, point.position.y / dupDa.height - 0.5))
                            }
                        }

                        function finish() {
                            if (!root.dragging) return
                            root.dragging = false
                            if (moved) root.savePosition()
                        }

                        onPressed: mouse => {
                            if (mouse.button === Qt.MiddleButton) { dupCard.toggleFreeze(); return }
                            if (mouse.button === Qt.RightButton) { root.openSettings(); return }
                            var p = dupDa.mapToItem(scene, mouse.x, mouse.y)
                            pressX = p.x; pressY = p.y
                            startX = root.dupOffsetX; startY = root.dupOffsetY
                            moved = false
                            root.dragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!root.dragging) return
                            var p = dupDa.mapToItem(scene, mouse.x, mouse.y)
                            var dx = p.x - pressX, dy = p.y - pressY
                            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return
                            moved = true
                            var s = snapGrid.snap(startX + dx, startY + dy, dupDa.width, dupDa.height)
                            root.setDupPosition(s.x, s.y, dupDa.width, dupDa.height)
                        }
                        onReleased: mouse => {
                            var wasClick = !moved && mouse.button === Qt.LeftButton
                            finish()
                            if (wasClick && root.clickToHide && !root.pinnedHere) root.shown = false
                        }
                        onCanceled: finish()
                    }

                    Canvas {
                        id: dupCanvas
                        anchors.centerIn: parent
                        width: dupCard.contentW
                        height: card.contentH
                        rotation: root.dupRotation

                        // repaint with the original, and when the card becomes visible
                        readonly property string key: canvas.paintKey + "|" + root.css(root.dupBase, root.vizOpacity / 100) + "|" + dupCard.visible + "|" + width
                        onKeyChanged: requestPaint()
                        onPaint: canvas.paintInto(getContext("2d"), width, height, root.dupBase)

                        Connections {
                            target: root
                            function onLevelsChanged() { if (dupCard.visible) dupCanvas.requestPaint() }
                        }

                        // width handles for the duplicate (left / right edge).
                        // Width is shared with the original; this card's own position shifts so the opposite edge stays put.
                        Repeater {
                            model: [-1, 1]

                            delegate: MouseArea {
                                id: dupEdge
                                readonly property int side: modelData
                                property real pressX: 0; property real pressY: 0
                                property real startW: 0
                                property real startOX: 0; property real startOY: 0

                                x: side < 0 ? 0 : dupCanvas.width - width
                                y: 0
                                width: 14
                                height: dupCanvas.height
                                enabled: dupCard.visible
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: Qt.SizeHorCursor

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 4
                                    height: Math.min(40, parent.height - 8)
                                    radius: 2
                                    color: dupEdge.pressed ? Theme.accent : Theme.text
                                    opacity: (dupCard.hovering || dupEdge.pressed)
                                             ? (dupEdge.containsMouse || dupEdge.pressed ? 0.9 : 0.35) : 0
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                }

                                onPressed: mouse => {
                                    var p = dupEdge.mapToItem(scene, mouse.x, mouse.y)
                                    pressX = p.x; pressY = p.y
                                    startW = dupCard.contentW
                                    startOX = root.dupOffsetX; startOY = root.dupOffsetY
                                    root.resizing = true
                                }
                                onPositionChanged: mouse => {
                                    if (!root.resizing || !pressed) return
                                    var p = dupEdge.mapToItem(scene, mouse.x, mouse.y)
                                    var a = root.dupRotation * Math.PI / 180
                                    var ux = Math.cos(a), uy = Math.sin(a)
                                    // cursor movement along the duplicate's own horizontal axis
                                    var m = (p.x - pressX) * ux + (p.y - pressY) * uy
                                    var maxW = Math.ceil(Math.hypot(root.winW, root.winH))
                                    var nw = Math.round(Math.max(60, Math.min(maxW, startW + side * m)))
                                    var shift = side * (nw - startW) / 2
                                    root.dupCustomWidth = true
                                    root.dupVizWidth = nw
                                    root.setDupPosition(startOX + ux * shift, startOY + uy * shift, dupDa.width, dupDa.height)
                                }
                                onReleased: { root.resizing = false; root.savePosition() }
                                onCanceled: { root.resizing = false; root.savePosition() }
                                // double-click a handle: duplicate back to full screen width
                                onDoubleClicked: { root.dupCustomWidth = false; root.savePosition() }
                            }
                        }
                    }

                    // rotate button (top left)
                    Rectangle {
                        z: 10
                        anchors { top: dupDa.top; left: dupDa.left; topMargin: 6 + dupCard.outT; leftMargin: 6 + dupCard.outL }
                        width: 22; height: 22; radius: 7
                        color: dupRotArea.pressed ? Theme.alpha(Theme.accent, 0.18)
                             : dupRotArea.containsMouse ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        opacity: (dupCard.hovering || dupRotArea.pressed)
                                 ? (dupRotArea.containsMouse || dupRotArea.pressed ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB81\uDC67"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                            font.bold: true
                            color: dupRotArea.pressed ? Theme.accent : (dupRotArea.containsMouse ? Theme.text : Theme.textDim)
                        }

                        MouseArea {
                            id: dupRotArea
                            property real startAngle: 0
                            property real startRot: 0

                            function angleAt(mouse) {
                                var p = dupRotArea.mapToItem(dupCard, mouse.x, mouse.y)
                                return Math.atan2(p.y - dupCard.height / 2, p.x - dupCard.width / 2) * 180 / Math.PI
                            }

                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            onPressed: mouse => {
                                startAngle = angleAt(mouse)
                                startRot = root.dupRotation
                                root.rotating = true
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return
                                var r = startRot + (angleAt(mouse) - startAngle)
                                root.dupRotation = (((r + 180) % 360) + 360) % 360 - 180
                            }
                            onReleased: { root.rotating = false; root.savePosition() }
                            onCanceled: { root.rotating = false; root.savePosition() }
                            onDoubleClicked: { root.dupRotation = 0; root.savePosition() }
                        }
                    }

                    // remove button (top right)
                    Rectangle {
                        z: 10
                        anchors { top: dupDa.top; right: dupDa.right; topMargin: 6 + dupCard.outT; rightMargin: 6 + dupCard.outR }
                        width: 22; height: 22; radius: 7
                        color: dupCloseArea.containsMouse ? Theme.alpha(Theme.text, 0.12) : "transparent"
                        opacity: dupCard.hovering ? (dupCloseArea.containsMouse ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: dupCloseArea.containsMouse ? Theme.text : Theme.textDim
                        }

                        MouseArea {
                            id: dupCloseArea
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setDup(false)
                        }
                    }
                }

                Rectangle {
                    id: card
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    // bars / wave: full screen width, or a custom width up to the screen diagonal
                    readonly property real contentW: {
                        if (root.isRing) return root.ringSize
                        if (!(root.winW > 0)) return root.vizWidth
                        if (!root.customWidth) return Math.max(1, root.winW - root.padding * 2)
                        return Math.min(root.vizWidth, Math.ceil(Math.hypot(root.winW, root.winH)))
                    }
                    readonly property real contentH: root.isRing ? root.ringSize : root.vizHeight

                    // how far the grab area sticks out past each screen edge (keeps buttons visible)
                    readonly property real outL: root.windowPinned ? 0 : Math.max(0, -(x + da.x))
                    readonly property real outT: root.windowPinned ? 0 : Math.max(0, -(y + da.y))
                    readonly property real outR: root.windowPinned ? 0 : Math.max(0, x + da.x + da.width - scene.width)

                    width: contentW + root.padding * 2
                    height: contentH + root.padding * 2
                    x: root.windowPinned ? (parent.width - width) / 2 : (scene.width - width) / 2 + root.offsetX
                    y: root.windowPinned ? (parent.height - height) / 2 : (scene.height - height) / 2 + root.offsetY
                    radius: root.cardRadius
                    color: root.solid(root.themeColor(root.bgColor), root.bgOpacity)
                    border.width: root.borderWidth
                    border.color: root.fade(root.themeColor(root.borderColor), root.borderOpacity)

                    readonly property bool hovering: cardHover.hovered || daHover.hovered
                        || rotArea.containsMouse || dupBtnArea.containsMouse || pinArea.containsMouse

                    HoverHandler { id: cardHover }

                    property real liveX: 0
                    property real liveY: 0
                    readonly property real poseX: root.tiltFrozen ? root.tiltPosX : liveX
                    readonly property real poseY: root.tiltFrozen ? root.tiltPosY : liveY
                    onHoveringChanged: if (!hovering) { liveX = 0; liveY = 0 }

                    function toggleFreeze() {
                        if (!root.tiltFrozen) { root.tiltPosX = liveX; root.tiltPosY = liveY }
                        root.tiltFrozen = !root.tiltFrozen
                        root.savePosition()
                    }

                    transform: [
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 1; y: 0; z: 0 }
                            angle: -card.poseY * root.tiltStrength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        },
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 0; y: 1; z: 0 }
                            angle: card.poseX * root.tiltStrength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        }
                    ]

                    // drag to move, click to hide (optional), right-click opens settings
                    MouseArea {
                        id: da
                        anchors.centerIn: parent
                        width: root.boxW(card.width, card.height, root.vizRotation)
                        height: root.boxH(card.width, card.height, root.vizRotation)
                        HoverHandler {
                            id: daHover
                            onPointChanged: {
                                if (!hovered || root.dragging || root.winDragging || root.rotating || root.resizing) return
                                card.liveX = Math.max(-0.5, Math.min(0.5, point.position.x / da.width - 0.5))
                                card.liveY = Math.max(-0.5, Math.min(0.5, point.position.y / da.height - 0.5))
                            }
                        }
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: root.dragging || root.winDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real pressX: 0; property real pressY: 0
                        property real startX: 0; property real startY: 0
                        property bool moved: false

                        function finish() {
                            if (root.winDragging) {
                                root.winDragging = false
                                if (root.winMoved) root.savePosition()
                                return
                            }
                            if (!root.dragging) return
                            root.dragging = false
                            if (moved) root.savePosition()
                        }

                        onPressed: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                card.toggleFreeze()
                                return
                            }
                            if (mouse.button === Qt.RightButton) {
                                root.openSettings()
                                return
                            }
                            if (root.windowPinned) {
                                var local = da.mapToItem(null, mouse.x, mouse.y)
                                root.startWindowDrag(local.x, local.y)
                                return
                            }
                            var p = da.mapToItem(scene, mouse.x, mouse.y)
                            pressX = p.x; pressY = p.y
                            startX = root.offsetX; startY = root.offsetY
                            moved = false
                            root.dragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!root.dragging) return
                            var p = da.mapToItem(scene, mouse.x, mouse.y)
                            var dx = p.x - pressX, dy = p.y - pressY
                            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return
                            moved = true
                            var s = snapGrid.snap(startX + dx, startY + dy, da.width, da.height)
                            root.setPosition(s.x, s.y, da.width, da.height)
                        }
                        onReleased: mouse => {
                            var wasClick = !moved && mouse.button === Qt.LeftButton
                            finish()
                            if (wasClick && root.clickToHide && !root.pinnedHere) root.shown = false
                        }
                        onCanceled: finish()
                    }

                    // ---- the visualizer: one canvas, three styles ----
                    Canvas {
                        id: canvas
                        anchors.centerIn: parent
                        width: card.contentW
                        height: card.contentH
                        rotation: root.vizRotation

                        // anything that changes the picture goes in here
                        readonly property string paintKey: [
                            root.style, root.barCount, root.barSpacing, root.lineWidth, root.fillOpacity,
                            root.sensitivity, root.mirror, root.roundCaps, root.ringInner,
                            root.ringInnerBars, root.innerBarSize,
                            root.css(root.vizBase, root.vizOpacity / 100),
                            root.css(root.innerBase, root.vizOpacity / 100),
                            width, height
                        ].join("|")
                        onPaintKeyChanged: requestPaint()

                        Connections {
                            target: root
                            function onLevelsChanged() { canvas.requestPaint() }
                        }

                        // width handles (left / right edge): drag to resize, the opposite edge stays put.
                        // They live inside the canvas, so they rotate with it.
                        Repeater {
                            model: [-1, 1]

                            delegate: MouseArea {
                                id: edge
                                readonly property int side: modelData
                                property real pressX: 0; property real pressY: 0
                                property real startW: 0
                                property real startOX: 0; property real startOY: 0

                                x: side < 0 ? 0 : canvas.width - width
                                y: 0
                                width: 14
                                height: canvas.height
                                visible: !root.isRing && !root.windowPinned
                                enabled: visible
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: Qt.SizeHorCursor

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 4
                                    height: Math.min(40, parent.height - 8)
                                    radius: 2
                                    color: edge.pressed ? Theme.accent : Theme.text
                                    opacity: (card.hovering || edge.pressed)
                                             ? (edge.containsMouse || edge.pressed ? 0.9 : 0.35) : 0
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                }

                                onPressed: mouse => {
                                    var p = edge.mapToItem(scene, mouse.x, mouse.y)
                                    pressX = p.x; pressY = p.y
                                    startW = card.contentW
                                    startOX = root.offsetX; startOY = root.offsetY
                                    root.resizing = true
                                }
                                onPositionChanged: mouse => {
                                    if (!root.resizing || !pressed) return
                                    var p = edge.mapToItem(scene, mouse.x, mouse.y)
                                    var a = root.vizRotation * Math.PI / 180
                                    var ux = Math.cos(a), uy = Math.sin(a)
                                    // cursor movement along the card's own horizontal axis
                                    var m = (p.x - pressX) * ux + (p.y - pressY) * uy
                                    var maxW = Math.ceil(Math.hypot(root.winW, root.winH))
                                    var nw = Math.round(Math.max(60, Math.min(maxW, startW + side * m)))
                                    var shift = side * (nw - startW) / 2   // centre moves half the change
                                    root.customWidth = true
                                    root.vizWidth = nw
                                    root.setPosition(startOX + ux * shift, startOY + uy * shift, da.width, da.height)
                                }
                                onReleased: { root.resizing = false; root.savePosition() }
                                onCanceled: { root.resizing = false; root.savePosition() }
                                // double-click a handle: back to full screen width
                                onDoubleClicked: { root.customWidth = false; root.savePosition() }
                            }
                        }

                        onPaint: paintInto(getContext("2d"), width, height, root.vizBase)

                        // draws the picture into any canvas context (the duplicate uses it too)
                        function paintInto(ctx, width, height, baseColor) {
                            ctx.clearRect(0, 0, width, height)
                            var n = root.barCount
                            if (n < 2 || width < 2 || height < 2) return

                            var W = width, H = height
                            var k = root.sensitivity / 100
                            var lv = root.levels
                            var round = root.roundCaps
                            var base = baseColor
                            var col = root.css(base, root.vizOpacity / 100)
                            var innerCol = root.css(root.innerBase, root.vizOpacity / 100)
                            var fillCol = root.css(base, root.vizOpacity / 100 * root.fillOpacity / 100)

                            function lvl(i) { return Math.max(0, Math.min(1, (lv[i] || 0) / 100 * k)) }

                            ctx.strokeStyle = col
                            ctx.fillStyle = fillCol
                            ctx.lineCap = round ? "round" : "butt"
                            ctx.lineJoin = "round"

                            if (root.style === "bars") {
                                var gap = root.barSpacing
                                var bw = Math.max(1, (W - gap * (n - 1)) / n)
                                var cap = round ? bw / 2 : 0
                                ctx.lineWidth = bw
                                ctx.beginPath()
                                for (var i = 0; i < n; i++) {
                                    var x = i * (bw + gap) + bw / 2
                                    var vis = Math.min(H, Math.max(round ? bw : 2, lvl(i) * H))
                                    var len = Math.max(0.01, vis - 2 * cap)
                                    var yTop, yBot
                                    if (root.mirror) { yTop = H / 2 - len / 2; yBot = H / 2 + len / 2 }
                                    else { yBot = H - cap; yTop = yBot - len }
                                    ctx.moveTo(x, yTop)
                                    ctx.lineTo(x, yBot)
                                }
                                ctx.stroke()

                            } else if (root.style === "wave") {
                                var pad = root.lineWidth / 2
                                var step = W / (n - 1)
                                var up = [], dn = []
                                for (var j = 0; j < n; j++) {
                                    var l = lvl(j)
                                    var px = j * step
                                    if (root.mirror) {
                                        var hh = l * (H / 2 - pad)
                                        up.push({ x: px, y: H / 2 - hh })
                                        dn.push({ x: px, y: H / 2 + hh })
                                    } else {
                                        up.push({ x: px, y: H - pad - l * (H - 2 * pad) })
                                    }
                                }
                                if (root.fillOpacity > 0) {
                                    ctx.beginPath()
                                    root.traceCurve(ctx, up, true)
                                    if (root.mirror) root.traceCurve(ctx, dn.slice().reverse(), false)
                                    else { ctx.lineTo(W, H); ctx.lineTo(0, H) }
                                    ctx.closePath()
                                    ctx.fill()
                                }
                                ctx.lineWidth = root.lineWidth
                                ctx.beginPath()
                                root.traceCurve(ctx, up, true)
                                ctx.stroke()
                                if (root.mirror) {
                                    ctx.beginPath()
                                    root.traceCurve(ctx, dn, true)
                                    ctx.stroke()
                                }

                            } else if (root.style === "ringwave") {
                                // ring wave: a closed smooth wave around a circle
                                var wcx = W / 2, wcy = H / 2
                                var wR = Math.min(W, H) / 2 - root.lineWidth / 2
                                var wr0 = wR * root.ringInner / 100
                                var wOut = Math.max(0, wR - wr0)
                                var wIn = wr0 * root.innerBarSize / 100
                                var outerPts = [], innerPts = []
                                for (var w = 0; w < n; w++) {
                                    var tw = w / n
                                    var syw = tw < 0.5 ? tw * 2 : (1 - tw) * 2
                                    var lw = lvl(Math.min(n - 1, Math.round(syw * (n - 1))))
                                    var aw = -Math.PI / 2 + tw * 2 * Math.PI
                                    var ro = wr0 + lw * wOut
                                    var rin = wr0 - lw * wIn
                                    outerPts.push({ x: wcx + Math.cos(aw) * ro, y: wcy + Math.sin(aw) * ro })
                                    innerPts.push({ x: wcx + Math.cos(aw) * rin, y: wcy + Math.sin(aw) * rin })
                                }
                                if (root.fillOpacity > 0) {
                                    ctx.beginPath()
                                    root.traceClosed(ctx, outerPts)
                                    // opposite direction = hole, so only the band between the waves is filled
                                    if (root.ringInnerBars) root.traceClosed(ctx, innerPts.slice().reverse())
                                    ctx.fill()
                                }
                                ctx.lineWidth = root.lineWidth
                                ctx.beginPath()
                                root.traceClosed(ctx, outerPts)
                                ctx.stroke()
                                if (root.ringInnerBars) {
                                    ctx.strokeStyle = innerCol
                                    ctx.beginPath()
                                    root.traceClosed(ctx, innerPts)
                                    ctx.stroke()
                                }

                            } else {
                                // ring: bars pointing outward from an inner circle
                                var cx = W / 2, cy = H / 2
                                var R = Math.min(W, H) / 2
                                var r0 = R * root.ringInner / 100
                                var avail = R - r0
                                var bwr = Math.max(1, 2 * Math.PI * r0 / n - root.barSpacing)
                                var capR = round ? bwr / 2 : 0
                                ctx.lineWidth = bwr
                                ctx.beginPath()
                                for (var m = 0; m < n; m++) {
                                    var t = m / n
                                    var sym = t < 0.5 ? t * 2 : (1 - t) * 2
                                    var li = Math.min(n - 1, Math.round(sym * (n - 1)))
                                    var rv = Math.min(avail, Math.max(round ? bwr : 2, lvl(li) * avail))
                                    var ang = -Math.PI / 2 + t * 2 * Math.PI
                                    var rs = r0 + capR
                                    var re = Math.max(rs + 0.01, r0 + rv - capR)
                                    ctx.moveTo(cx + Math.cos(ang) * rs, cy + Math.sin(ang) * rs)
                                    ctx.lineTo(cx + Math.cos(ang) * re, cy + Math.sin(ang) * re)
                                }
                                ctx.stroke()

                                // inner bars: start just inside the inner circle, point toward the centre
                                if (root.ringInnerBars) {
                                    var baseIn = Math.max(2, r0 - root.barSpacing)
                                    var availIn = baseIn * root.innerBarSize / 100
                                    // width is sized for the tip so neighbouring bars never overlap
                                    var bwi = Math.max(1, 2 * Math.PI * (baseIn - availIn) / n - root.barSpacing)
                                    var capI = round ? bwi / 2 : 0
                                    ctx.lineWidth = bwi
                                    ctx.strokeStyle = innerCol
                                    ctx.beginPath()
                                    for (var q = 0; q < n; q++) {
                                        var tq = q / n
                                        var symq = tq < 0.5 ? tq * 2 : (1 - tq) * 2
                                        var lq = Math.min(n - 1, Math.round(symq * (n - 1)))
                                        var rq = Math.min(availIn, Math.max(round ? bwi : 2, lvl(lq) * availIn))
                                        var aq = -Math.PI / 2 + tq * 2 * Math.PI
                                        var rs2 = baseIn - capI
                                        var re2 = Math.min(rs2 - 0.01, baseIn - rq + capI)
                                        ctx.moveTo(cx + Math.cos(aq) * rs2, cy + Math.sin(aq) * rs2)
                                        ctx.lineTo(cx + Math.cos(aq) * re2, cy + Math.sin(aq) * re2)
                                    }
                                    ctx.stroke()
                                }
                            }
                        }
                    }

                    // rotate button (top left): hold it and move the cursor around the card centre
                    Rectangle {
                        z: 10
                        anchors { top: da.top; left: da.left; topMargin: 6 + card.outT; leftMargin: 6 + card.outL }
                        width: 22; height: 22; radius: 7
                        color: rotArea.pressed ? Theme.alpha(Theme.accent, 0.18)
                             : rotArea.containsMouse ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        opacity: (card.hovering || rotArea.pressed)
                                 ? (rotArea.containsMouse || rotArea.pressed ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB81\uDC67"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                            font.bold: true
                            color: rotArea.pressed ? Theme.accent : (rotArea.containsMouse ? Theme.text : Theme.textDim)
                        }

                        Binding { target: root; property: "mainRotating"; value: rotArea.pressed }

                        MouseArea {
                            id: rotArea
                            property real startAngle: 0
                            property real startRot: 0

                            // cursor angle around the card centre, in degrees
                            function angleAt(mouse) {
                                var p = rotArea.mapToItem(card, mouse.x, mouse.y)
                                return Math.atan2(p.y - card.height / 2, p.x - card.width / 2) * 180 / Math.PI
                            }

                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: root.rotating ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            onPressed: mouse => {
                                startAngle = angleAt(mouse)
                                startRot = root.vizRotation
                                root.rotating = true
                            }
                            onPositionChanged: mouse => {
                                if (!root.rotating) return
                                var r = startRot + (angleAt(mouse) - startAngle)
                                root.vizRotation = (((r + 180) % 360) + 360) % 360 - 180
                            }
                            onReleased: { root.rotating = false; root.savePosition() }
                            onCanceled: { root.rotating = false; root.savePosition() }
                            onDoubleClicked: { root.vizRotation = 0; root.savePosition() }
                        }
                    }

                    // duplicate button (left of the pin button): bars and wave only
                    Rectangle {
                        z: 10
                        anchors { top: da.top; right: da.right; topMargin: 6 + card.outT; rightMargin: 34 + card.outR }
                        width: 22; height: 22; radius: 7
                        color: root.dupOn ? Theme.alpha(Theme.accent, 0.18)
                             : dupBtnArea.containsMouse ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        opacity: (!root.isRing && card.hovering) ? (dupBtnArea.containsMouse ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB80\uDD8F"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                            font.bold: true
                            color: root.dupOn ? Theme.accent : (dupBtnArea.containsMouse ? Theme.text : Theme.textDim)
                        }

                        MouseArea {
                            id: dupBtnArea
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setDup(!root.dupOn)
                        }
                    }

                    // pin button (top right), declared last so it sits above the drag area
                    Rectangle {
                        z: 10
                        anchors { top: da.top; right: da.right; topMargin: 6 + card.outT; rightMargin: 6 + card.outR }
                        width: 22; height: 22; radius: 7
                        color: root.pinnedHere ? Theme.alpha(Theme.accent, 0.18)
                             : pinArea.containsMouse ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        opacity: card.hovering ? (pinArea.containsMouse ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB81\uDC03"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                            font.bold: true
                            color: root.pinnedHere ? Theme.accent : (pinArea.containsMouse ? Theme.text : Theme.textDim)
                        }

                        MouseArea {
                            id: pinArea
                            anchors.fill: parent
                            anchors.margins: -3
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePinned()
                        }
                    }
                }
            }
        }
    }

    // ---- pinned to a workspace: a real window that holds the card ----------------
    LazyLoader {
        active: root.shown && root.windowPinned

        FloatingWindow {
            title: "visualizerosd"
            color: "transparent"
            implicitWidth: root.pinW
            implicitHeight: root.pinH
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: { root.windowPinned = false; if (root.previewing) root.shown = root.wasShown }

            Timer {
                interval: 200            // give Hyprland time to map the window
                running: true
                onTriggered: {
                    root.winScreen = root.focusedScreen()
                    root.moveWindow(root.winScreen)
                }
            }

            // Rotating or changing style resizes the window: keep the same centre.
            onImplicitWidthChanged: replaceTimer.restart()
            onImplicitHeightChanged: replaceTimer.restart()
            Timer {
                id: replaceTimer
                interval: 30
                onTriggered: if (root.winScreen && !root.winDragging) root.moveWindow(root.winScreen)
            }

            Item {
                id: pinHost
                anchors.fill: parent
                Component.onCompleted: root.windowHost = pinHost
                Component.onDestruction: root.windowHost = null
            }
        }
    }
}