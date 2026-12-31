import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
// Layered date card. Every element (day, month, weekday) has its own
// size, position, rotation, opacity and colour.
//
//   qs ipc call date toggle      (also: show / hide)
//
// Card: drag to move, click to hide (optional), right-click opens the Widgets page.
// Settings: ~/.config/quickshell/state/dateosd-state.json (watched, applies live).
// Hook-up: add `DateOsd {}` to shell.qml.
Scope {
    id: root

    // keep in sync with dateDefaults in WidgetsPage.qml
    readonly property var defaults: ({
        tiltStrength: 0, tiltFrozen: false, tiltPosX: 0, tiltPosY: 0,
        globalScale: 80, cardW: 340, cardH: 240, cardRadius: 24, bgOpacity: 0, bgColor: "bg", fontFamily: "",
        gradient: true, gradStart: 0, gradEnd: 100, gradColorA: "textDim", gradColorB: "text",
        dayPad: true, dayBold: false, monBold: true, wdBold: false, wdShort: true, wdUpper: true, monShort: false, monUpper: true,
        dayOn: true, daySize: 30,  dayX: 0, dayY: 41,  dayRot: 0, dayOp: 60,  daySpacing: 0, dayWeight: 700, dayColor: "text",
        monOn: true, monSize: 40,  monX: 0, monY: 0,   monRot: 0, monOp: 60,  monSpacing: 4, monWeight: 700, monColor: "text",
        wdOn: true,  wdSize: 30,   wdX: 0,  wdY: -41,  wdRot: 0,  wdOp: 60,   wdSpacing: 6,  wdWeight: 500,  wdColor: "textDim"
    })
    property var cfg: defaults

    property bool shown: false
    property bool wasShown: false
    property bool previewing: false
    property bool initDone: false
    property bool dragging: false
    property real offsetX: 0
    property real offsetY: 0

    // ---- pinning ----
    property bool pinned: false          // ignores click-to-hide
    property bool windowPinned: false    // card lives in a floating window
    property Item windowHost: null
    readonly property bool pinToWorkspace: cfg.pinToWorkspace === true
    readonly property bool pinnedHere: pinned || windowPinned
    readonly property real pinW: cfg.cardW * cfg.globalScale / 100
    readonly property real pinH: cfg.cardH * cfg.globalScale / 100

    onPinToWorkspaceChanged: { pinned = false; windowPinned = false }
    onWindowPinnedChanged: if (!windowPinned) winDragging = false
    onShownChanged: if (!shown) { pinned = false; windowPinned = false; dragging = false; previewing = false }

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

    // ---- dragging the pinned window ----
    property bool winDragging: false
    property bool winMoved: false
    property var gridRef: null
    property var winScreen: null
    property var cursorStart: null
    property real grabX: 0
    property real grabY: 0

    function focusedScreen() {
        var want = Hyprland.focusedMonitor?.name
        for (var i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === want) return Quickshell.screens[i]
        return Quickshell.screens[0]
    }
    function moveWindow(scr) {
        var x = Math.round(scr.x + scr.width / 2 + offsetX - Math.ceil(pinW) / 2)
        var y = Math.round(scr.y + scr.height / 2 + offsetY - Math.ceil(pinH) / 2)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^dateosd$" })')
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
        var x = cx - grabX + pinW / 2 - (winScreen.x + winScreen.width / 2)
        var y = cy - grabY + pinH / 2 - (winScreen.y + winScreen.height / 2)
        var s = gridRef.snap(x, y, pinW, pinH)
        offsetX = s.x
        offsetY = s.y
        moveWindow(winScreen)
    }

    Process {
        running: root.winDragging
        command: ["sh", "-c", "while :; do hyprctl cursorpos || exit; sleep 0.016; done"]
        stdout: SplitParser { onRead: data => root.dragWindow(data) }
    }

    function themeColor(id) {
        if (String(id).charAt(0) === "#") return id
        switch (id) {
        case "textDim": return Theme.textDim
        case "accent":  return Theme.accent
        case "accent2": return Theme.accent2 !== undefined ? Theme.accent2 : Theme.accent
        case "bg":      return Theme.bg
        case "black":   return "#000000"
        case "white":   return "#ffffff"
        }
        return Theme.text
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    function textFor(el) {
        var d = clock.date, c = cfg, t = ""
        if (el === "day") return Qt.formatDateTime(d, c.dayPad ? "dd" : "d")
        if (el === "wd") {
            t = Qt.formatDateTime(d, c.wdShort ? "ddd" : "dddd")
            return c.wdUpper ? t.toUpperCase() : t
        }
        if (el === "mon") {
            t = Qt.formatDateTime(d, c.monShort ? "MMM" : "MMMM")
            return c.monUpper ? t.toUpperCase() : t
        }
        return ""
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/dateosd-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: if (!root.dragging && !root.winDragging) reload()
        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                root.cfg = Object.assign({}, root.defaults, s)
                root.offsetX = s.offsetX || 0
                root.offsetY = s.offsetY || 0
            } catch (e) {
                console.warn("dateosd: could not read saved state:", e)
            }
            root.start()
        }
        onLoadFailed: root.start()
    }

    function start() {
        if (initDone) return
        initDone = true
        if (cfg.showOnStartup) shown = true
    }

    function savePosition() {
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        s.offsetX = Math.round(offsetX)
        s.offsetY = Math.round(offsetY)
        stateFile.setText(JSON.stringify(s, null, 2))
    }

    function saveTilt(frozen, px, py) {
        var t = { tiltFrozen: frozen, tiltPosX: px, tiltPosY: py }
        cfg = Object.assign({}, cfg, t)      // apply right away
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        stateFile.setText(JSON.stringify(Object.assign(s, t), null, 2))
    }

    IpcHandler {
        target: "date"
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
            if (!root.previewing) return
            root.windowPinned = false
            root.pinned = false
            root.previewing = false
            root.shown = root.wasShown
        }
    }

    LazyLoader {
        active: root.shown && root.windowPinned

        FloatingWindow {
            title: "dateosd"
            color: "transparent"
            implicitWidth: Math.ceil(root.pinW)
            implicitHeight: Math.ceil(root.pinH)
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: { root.windowPinned = false; if (root.previewing) root.shown = root.wasShown }

            Timer { interval: 200; running: true; onTriggered: root.moveWindow(root.focusedScreen()) }

            Item {
                id: pinHost
                anchors.fill: parent
                Component.onCompleted: root.windowHost = pinHost
                Component.onDestruction: root.windowHost = null
            }
        }
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: root.cfg.onTop || root.dragging || root.winDragging ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "dateosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                Region { item: root.windowPinned ? null : card }
                Region { item: root.dragging ? scene : null }
            }

            Item {
                id: scene
                anchors.fill: parent

                SnapGrid {
                    id: snapGrid
                    active: root.dragging || root.winDragging
                    color: Theme.text
                    Component.onCompleted: root.gridRef = snapGrid
                }

                Item {
                    id: card
                    readonly property real gs: root.cfg.globalScale / 100
                    width: root.cfg.cardW * gs
                    height: root.cfg.cardH * gs
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    x: root.windowPinned ? 0 : (scene.width - width) / 2 + root.offsetX
                    y: root.windowPinned ? 0 : (scene.height - height) / 2 + root.offsetY

                    Rectangle {
                        anchors.fill: parent
                        radius: root.cfg.cardRadius
                        color: root.themeColor(root.cfg.bgColor)
                        opacity: root.cfg.bgOpacity / 100
                    }

                    Item {
                        id: content
                        anchors.centerIn: parent
                        width: root.cfg.cardW
                        height: root.cfg.cardH
                        scale: card.gs
                        // texts; also the mask for the gradient
                        Item {
                            id: textSrc
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                            layer.textureSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))

                            Repeater {
                                model: ["day", "mon", "wd"]
                                delegate: Text {
                                    required property string modelData
                                    readonly property var c: root.cfg
                                    // empty text instead of visible: false (hidden layer)
                                    text: c[modelData + "On"] ? root.textFor(modelData) : ""
                                    color: root.themeColor(c[modelData + "Color"])
                                    opacity: c[modelData + "Op"] / 100
                                    rotation: c[modelData + "Rot"]
                                    font.family: c.fontFamily !== "" ? c.fontFamily : Theme.fontFamily
                                    font.pixelSize: c[modelData + "Size"]
                                    font.weight: c[modelData + "Bold"]
                                                 ? Math.max(c[modelData + "Weight"], Font.Bold)
                                                 : Math.min(c[modelData + "Weight"], Font.Normal)
                                    font.letterSpacing: c[modelData + "Spacing"]
                                    x: (content.width - width) / 2 + c[modelData + "X"] + c[modelData + "Spacing"] / 2
                                    y: (content.height - height) / 2 + c[modelData + "Y"]
                                }
                            }
                        }

                        Rectangle {
                            id: gradFill
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            // span the gradient over the text, not the whole card
                            readonly property var activeKeys: ["day", "mon", "wd"].filter(k => root.cfg[k + "On"])
                            readonly property real textTop: Math.min(...activeKeys.map(k => height / 2 + root.cfg[k + "Y"] - root.cfg[k + "Size"] / 2))
                            readonly property real textBottom: Math.max(...activeKeys.map(k => height / 2 + root.cfg[k + "Y"] + root.cfg[k + "Size"] / 2))
                            function stop(pct) {
                                if (activeKeys.length === 0) return pct / 100
                                return Math.max(0, Math.min(1, (textTop + (textBottom - textTop) * pct / 100) / height))
                            }

                            gradient: Gradient {
                                GradientStop { position: gradFill.stop(Math.min(root.cfg.gradStart, root.cfg.gradEnd)); color: root.themeColor(root.cfg.gradColorA) }
                                GradientStop { position: gradFill.stop(Math.max(root.cfg.gradStart, root.cfg.gradEnd)); color: root.themeColor(root.cfg.gradColorB) }
                            }
                        }

                        MultiEffect {
                            anchors.fill: parent
                            visible: !root.cfg.gradient
                            source: textSrc
                            autoPaddingEnabled: false
                        }
                        MultiEffect {
                            anchors.fill: parent
                            visible: root.cfg.gradient
                            source: gradFill
                            maskEnabled: true
                            maskSource: textSrc
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                            autoPaddingEnabled: false
                        }
                    }

                    property real liveX: 0
                    property real liveY: 0
                    readonly property real poseX: root.cfg.tiltFrozen ? root.cfg.tiltPosX : liveX
                    readonly property real poseY: root.cfg.tiltFrozen ? root.cfg.tiltPosY : liveY
                    readonly property real strength: Math.max(0, Math.min(70, root.cfg.tiltStrength))

                    function toggleFreeze() {
                        if (root.cfg.tiltFrozen) root.saveTilt(false, root.cfg.tiltPosX, root.cfg.tiltPosY)
                        else root.saveTilt(true, liveX, liveY)
                    }

                    transform: [
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 1; y: 0; z: 0 }
                            angle: -card.poseY * card.strength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        },
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 0; y: 1; z: 0 }
                            angle: card.poseX * card.strength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        }
                    ]

                    HoverHandler {
                        id: cardHover
                        onPointChanged: {
                            if (!hovered || root.dragging || root.winDragging) return
                            card.liveX = Math.max(-0.5, Math.min(0.5, point.position.x / card.width - 0.5))
                            card.liveY = Math.max(-0.5, Math.min(0.5, point.position.y / card.height - 0.5))
                        }
                        onHoveredChanged: if (!hovered) { card.liveX = 0; card.liveY = 0 }
                    }

                    MouseArea {
                        id: da
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: root.dragging || root.winDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property point press
                        property real startX: 0
                        property real startY: 0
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
                            moved = false
                            if (mouse.button === Qt.MiddleButton) {
                                card.toggleFreeze()
                                return
                            }
                            if (mouse.button === Qt.RightButton) {
                                Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
                                return
                            }
                            if (root.windowPinned) {
                                var local = da.mapToItem(null, mouse.x, mouse.y)
                                root.startWindowDrag(local.x, local.y)
                                return
                            }
                            press = da.mapToItem(scene, mouse.x, mouse.y)
                            startX = root.offsetX
                            startY = root.offsetY
                            root.dragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!root.dragging) return
                            var p = da.mapToItem(scene, mouse.x, mouse.y)
                            var dx = p.x - press.x, dy = p.y - press.y
                            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return
                            moved = true
                            var s = snapGrid.snap(startX + dx, startY + dy, card.width, card.height)
                            root.offsetX = s.x
                            root.offsetY = s.y
                        }
                        onReleased: mouse => {
                            var wasClick = !moved && mouse.button === Qt.LeftButton
                            finish()
                            if (wasClick && root.cfg.clickToHide && !root.pinnedHere) root.shown = false
                        }
                        onCanceled: finish()
                    }

                    // pin button, above the drag area
                    Rectangle {
                        z: 10
                        anchors { top: parent.top; right: parent.right; margins: 6 }
                        width: 22; height: 22; radius: 7
                        color: root.pinnedHere ? Theme.alpha(Theme.accent, 0.18)
                             : pinArea.containsMouse ? Theme.alpha(Theme.text, 0.12) : "transparent"
                        opacity: cardHover.hovered ? (pinArea.containsMouse ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB81\uDC03"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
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

}