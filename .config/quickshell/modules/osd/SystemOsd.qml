import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects

// System OSD: screenshot, OCR, keyboard layout and microphone popups.
//
// IPC:   qs ipc call screenshot notify <path> | cancelled | settings
//        qs ipc call ocr working | done <text> | empty | cancelled
//        qs ipc call mic state <true|false>
//        qs ipc call keyboard show <name>
// State: ~/.config/quickshell/state/screenshotosd-state.json
//        (file name kept from before the rename so saved settings survive)
Scope {
    id: root

    // ---- OSD state ---------------------------------------------------------
    property bool showing: false
    property bool cancelled: false
    property string imagePath: ""

    property string kind: "screenshot"   // "screenshot" | "ocr" | "keyboard" | "mic"
    property string kbLayout: ""         // xkb description, e.g. "English (US)"
    property string kbDevice: ""         // keyboard device name
    property double kbLastShown: 0
    property string kbCurrent: ""        // last layout seen, shown or not

    // read the current layout at startup
    Process {
        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards
                    const kb = kbs.find(d => d.main) || kbs[0]
                    if (kb && !root.kbCurrent) root.kbCurrent = kb.active_keymap
                } catch (e) {
                    console.warn("osd: could not read keyboard layout:", e)
                }
            }
        }
    }
    property string ocrState: ""         // "working" | "done" | "empty" | "cancelled"
    property bool micMuted: false        // used when kind === "mic"
    property string ocrText: ""

    // window size, reported by the OSD window (used to keep the card on screen)
    property real winW: 0
    property real winH: 0

    readonly property int topGap: 30         // default distance from the top edge
    readonly property int keepVisible: 40    // px that must stay on screen when dragged

    // ---- settings (right-click the OSD, or `qs ipc call screenshot settings`) ----
    // radius and imageRadius share the same default on purpose.
    readonly property var numSpec: ({
        uiScale:     { min: 50,   max: 200,  def: 85,   step: 5,   unit: " %" },
        osdWidth:    { min: 240,  max: 600,  def: 320,  step: 10,  unit: " px" },
        osdHeight:   { min: 56,   max: 200,  def: 70,   step: 2,   unit: " px" },
        radius:      { min: 0,    max: 100,  def: 20,   step: 1,   unit: " px" },
        thumbSize:   { min: 24,   max: 150,  def: 60,   step: 2,   unit: " px" },
        imageRadius: { min: 0,    max: 75,   def: 20,   step: 1,   unit: " px" },
        textSize:    { min: 9,    max: 28,   def: 13,   step: 1,   unit: " px" },
        bgOpacity:   { min: 0,    max: 100,  def: 60,   step: 5,   unit: " %" },
        borderWidth: { min: 0,    max: 4,    def: 0,    step: 1,   unit: " px" },
        borderOpacity: { min: 0,   max: 100,  def: 12,   step: 1,   unit: " %" },
        showMs:      { min: 1000, max: 8000, def: 2200, step: 200, unit: " ms" },
        animMs:      { min: 0,    max: 500,  def: 150,  step: 25,  unit: " ms" }
    })
    readonly property var numKeys: Object.keys(numSpec)

    readonly property var boolDefaults: ({
        showThumb: true,
        showDetail: false,
        hoverPause: true,
        kbOsd: true
    })
    readonly property var boolKeys: Object.keys(boolDefaults)

    readonly property var posKeys: ["offsetX", "offsetY"]

    property real offsetX: 0
    property real offsetY: 0

    property int uiScale: numSpec.uiScale.def
    readonly property real k: uiScale / 100
    readonly property int ts: Math.round(textSize * k)   // scaled text size

    property int osdWidth: numSpec.osdWidth.def
    property int osdHeight: numSpec.osdHeight.def
    property int radius: numSpec.radius.def
    property int thumbSize: numSpec.thumbSize.def
    property int imageRadius: numSpec.imageRadius.def
    property int textSize: numSpec.textSize.def
    property int bgOpacity: numSpec.bgOpacity.def
    property int showMs: numSpec.showMs.def
    property int animMs: numSpec.animMs.def

    property bool showThumb: boolDefaults.showThumb
    property bool showDetail: boolDefaults.showDetail
    property int borderWidth: numSpec.borderWidth.def
    property int borderOpacity: numSpec.borderOpacity.def
    property bool hoverPause: boolDefaults.hoverPause
    property bool kbOsd: boolDefaults.kbOsd

    property bool preview: false     // pinned open while customizing (Widgets page)
    property bool dragging: false

    readonly property bool moved: offsetX !== 0 || offsetY !== 0
    readonly property bool modified: moved
        || numKeys.some(k => root[k] !== numSpec[k].def)
        || boolKeys.some(k => root[k] !== boolDefaults[k])

    readonly property string statePath:
        Quickshell.env("HOME") + "/.config/quickshell/state/screenshotosd-state.json"

    function setNumber(key, v) {
        var s = numSpec[key]
        root[key] = Math.max(s.min, Math.min(s.max, Math.round(v)))
    }

    function toggleSetting(key) {
        root[key] = !root[key]
        saveState()
    }

    // Only called while dragging. Keeps at least `keepVisible` px on screen.
    function setPosition(x, y) {
        var nx = x, ny = y
        if (winW > 0 && winH > 0) {
            var w = osdWidth * k
            nx = Math.max(keepVisible - winW / 2 - w / 2,
                          Math.min(winW / 2 - keepVisible + w / 2, x))
            ny = Math.max(-topGap, Math.min(Math.max(-topGap, winH - keepVisible - topGap), y))
        }
        offsetX = nx
        offsetY = ny
    }

    function resetPosition() {
        offsetX = 0
        offsetY = 0
        saveState()
    }

    function resetAll() {
        offsetX = 0
        offsetY = 0
        numKeys.forEach(k => { root[k] = numSpec[k].def })
        boolKeys.forEach(k => { root[k] = boolDefaults[k] })
        saveState()
    }

    function saveState() {
        saveTimer.restart()
    }
    Timer {
        id: saveTimer
        interval: 400
        onTriggered: {
            var s = {}
            root.posKeys.concat(root.numKeys, root.boolKeys).forEach(k => { s[k] = root[k] })
            stateFile.setText(JSON.stringify(s))
        }
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        // live-reload when the Widgets settings page edits the file
        watchChanges: true
        onFileChanged: { if (!root.dragging) reload() }
        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                root.posKeys.forEach(k => { if (typeof s[k] === "number") root[k] = s[k] })
                root.numKeys.forEach(k => { if (typeof s[k] === "number") root.setNumber(k, s[k]) })
                root.boolKeys.forEach(k => { if (typeof s[k] === "boolean") root[k] = s[k] })
            } catch (e) {
                console.warn("systemosd: could not read saved state:", e)
            }
        }
    }
    // Right-click: hide the OSD and open the Widgets page of the settings window.
    function openSettings() {
        preview = false; dragging = false; showing = false
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }

    // Pins the OSD on screen so it can be edited live from the Widgets page.
    function setPreview(on) {
        if (on) {
            kind = "screenshot"
            cancelled = false
            ocrState = ""
            ocrText = ""
            imagePath = ""
            preview = true
            showing = true
            hideTimer.stop()
        } else {
            if (!preview) return
            preview = false
            dragging = false
            showing = false
        }
    }

    readonly property bool isOcr: kind === "ocr"
    readonly property bool isKb: kind === "keyboard"
    readonly property bool isMic: kind === "mic"
    readonly property string titleText: {
        if (isMic) return micMuted ? "Microphone muted" : "Microphone on"
        if (isKb) return kbLayout
        if (isOcr) {
            switch (ocrState) {
            case "working":   return "Reading text…"
            case "done":      return "Text copied"
            case "empty":     return "No text found"
            default:          return "OCR cancelled"
            }
        }
        return cancelled ? "Screenshot cancelled" : "Screenshot saved"
    }
    readonly property string subText: {
        if (isMic) return micMuted ? "Input is off" : "Input is live"
        if (isKb) return "Keyboard layout"
        if (isOcr) {
            switch (ocrState) {
            case "working":   return "Please wait"
            case "done":      return "Copied to clipboard"
            case "empty":     return "Try a larger area"
            default:          return "No area selected"
            }
        }
        return cancelled ? "No area selected" : "Copied to clipboard"
    }

    function showOsd(path) {
        kind = "screenshot"
        cancelled = false
        ocrState = ""
        ocrText = ""
        imagePath = path
        showing = true
        hideTimer.interval = root.showMs
        hideTimer.restart()
    }

    function showKeyboard(device, layoutName) {
        if (!kbOsd || preview) return
        // Hyprland fires one event per keyboard device, so collapse duplicates
        var now = Date.now()
        if (layoutName === kbLayout && now - kbLastShown < 200) return
        kbLastShown = now

        kind = "keyboard"
        kbDevice = device
        kbLayout = layoutName
        cancelled = false
        ocrState = ""
        ocrText = ""
        imagePath = ""
        showing = true
        hideTimer.interval = root.showMs
        hideTimer.restart()
    }

    function showMic(muted) {
        if (preview) return
        kind = "mic"
        micMuted = muted
        cancelled = false
        ocrState = ""
        ocrText = ""
        imagePath = ""
        showing = true
        hideTimer.interval = root.showMs
        hideTimer.restart()
    }

    function showCancelled() {
        kind = "screenshot"
        cancelled = true
        ocrState = ""
        ocrText = ""
        imagePath = ""
        showing = true
        hideTimer.interval = root.showMs
        hideTimer.restart()
    }

    function showOcr(state, text) {
        kind = "ocr"
        ocrState = state
        ocrText = text
        cancelled = false
        imagePath = ""
        showing = true
        // "working" gets a long fallback so the OSD can't get stuck if the script dies
        hideTimer.interval = state === "working" ? 15000 : root.showMs
        hideTimer.restart()
    }

    Timer {
        id: hideTimer
        interval: 2200
        repeat: false
        onTriggered: {
            // stays up while previewing, while dragging, or while hovered
            if (root.preview || root.dragging || (root.hoverPause && flyoutHover.hovered))
                hideTimer.restart()
            else
                root.showing = false
        }
    }

    IpcHandler {
        target: "screenshot"
        function notify(path: string): void {
            root.showOsd(path)
        }
        function cancelled(): void {
            root.showCancelled()
        }
        function settings(): void {
            root.openSettings()
        }
        function preview(kind: string): void { root.setPreview(true) }
        function previewOff(): void { root.setPreview(false) }
    }

    // "activelayout>>keyboardname,layoutname", also fired by the SUPER+X bind
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout") return
            const data = String(event.data)
            const comma = data.indexOf(",")
            if (comma < 0) return
            const layout = data.substring(comma + 1)
            if (layout === root.kbCurrent) return
            root.kbCurrent = layout
            root.showKeyboard(data.substring(0, comma), layout)
        }
    }

    // test: qs ipc call mic state true
    IpcHandler {
        target: "mic"
        function state(muted: bool): void { root.showMic(muted) }
    }

    // test: qs ipc call keyboard show "English (US)"
    IpcHandler {
        target: "keyboard"
        function show(name: string): void { root.showKeyboard("test", name) }
    }

    IpcHandler {
        target: "ocr"
        function working(): void { root.showOcr("working", "") }
        function done(preview: string): void { root.showOcr("done", preview) }
        function empty(): void { root.showOcr("empty", "") }
        function cancelled(): void { root.showOcr("cancelled", "") }
    }

    // ---- the OSD window ------------------------------------------------------
    // Covers the whole screen so the card can be dragged anywhere; only the card
    // itself receives input (mask).
    PanelWindow {
        id: win
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Unmap the surface when idle; stay mapped during the fade-out
        visible: root.showing || flyout.opacity > 0

        mask: Region {
            item: root.showing ? flyout : null
        }

        onWidthChanged: root.winW = width
        onHeightChanged: root.winH = height
        Component.onCompleted: {
            root.winW = width
            root.winH = height
        }

        // Release the decoded pixmap only after the fade-out has finished
        onVisibleChanged: if (!visible) root.imagePath = ""

        SnapGrid {
            id: snapGrid
            active: root.dragging
            color: Theme.text
        }

        Rectangle {
            id: flyout
            width: root.osdWidth * root.k
            height: root.osdHeight * root.k
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: root.offsetX
            anchors.top: parent.top
            anchors.topMargin: root.topGap + root.offsetY
            transformOrigin: Item.Top
            radius: root.radius * root.k
            color: Theme.alpha(Theme.bg, root.bgOpacity / 100)
            border.width: root.borderWidth
            border.color: Theme.alpha(Theme.text, root.borderOpacity / 100)
            opacity: root.showing ? 1 : 0
            scale: root.showing ? 1 : 0.9

            Behavior on opacity {
                NumberAnimation {
                    duration: root.animMs
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: root.animMs
                    easing.type: Easing.OutCubic
                }
            }

            HoverHandler {
                id: flyoutHover
                enabled: root.showing
            }

            Row {
                anchors.fill: parent
                anchors.margins: 12 * root.k
                spacing: 14 * root.k

                Rectangle {
                    id: thumb
                    visible: root.showThumb
                    width: Math.min(root.thumbSize * root.k, (root.osdHeight - 24) * root.k)
                    height: width
                    radius: root.imageRadius * root.k
                    color: "#33ffffff"
                    anchors.verticalCenter: parent.verticalCenter

                    // `clip: true` on a Rectangle only clips to its bounding box,
                    // not to its radius, so the picture is rounded with a mask.
                    Image {
                        id: shot
                        anchors.fill: parent
                        source: root.imagePath ? "file://" + root.imagePath : ""
                        sourceSize: Qt.size(240, 240)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        visible: false
                    }

                    Rectangle {
                        id: shotMask
                        anchors.fill: parent
                        radius: root.imageRadius * root.k
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: shot
                        maskEnabled: true
                        maskSource: shotMask
                        visible: root.imagePath !== ""
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !root.imagePath
                        text: root.isMic ? (root.micMuted ? "󰍭" : "󰍬")
                              : root.isKb ? "󰌌"
                              : root.isOcr
                              ? (root.ocrState === "done" || root.ocrState === "working" ? "Aa" : "󰜺")
                              : (root.cancelled ? "󰜺" : "󰄀")
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: Math.max(12, thumb.width * 0.37)
                        color: Theme.text
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    width: parent.width - (thumb.visible ? thumb.width + parent.spacing : 0)

                    // title
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.titleText
                        font.pixelSize: root.ts
                        font.bold: true
                        color: Theme.text
                    }
                    // middle line: filename for screenshots, text preview for OCR
                    Text {
                        visible: root.showDetail && !root.isMic && (root.isOcr ? root.ocrState === "done"
                                                   : root.isKb ? root.kbDevice !== ""
                                                   : !root.cancelled)
                        text: root.isOcr ? root.ocrText
                              : root.isKb ? root.kbDevice
                              : root.imagePath.split("/").pop()
                        font.pixelSize: Math.max(8, root.ts - 2)
                        color: Theme.textDim
                        elide: root.isOcr ? Text.ElideRight : Text.ElideMiddle
                        width: parent.width
                    }
                    // bottom line
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.subText
                        font.pixelSize: Math.max(8, root.ts - 3)
                        color: Theme.textDim
                    }
                }
            }

            // Drag anywhere on the card to move it. Right-click toggles the settings,
            // double-click puts it back to the default position.
            MouseArea {
                id: dragArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property real pressX: 0
                property real pressY: 0
                property real startX: 0
                property real startY: 0

                function finish() {
                    if (!root.dragging) return
                    root.dragging = false
                    root.saveState()
                }

                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        root.openSettings()
                        return
                    }
                    var p = dragArea.mapToItem(null, mouse.x, mouse.y)
                    pressX = p.x
                    pressY = p.y
                    startX = root.offsetX
                    startY = root.offsetY
                    root.dragging = true
                }
                onPositionChanged: mouse => {
                    if (!root.dragging) return
                    var p = dragArea.mapToItem(null, mouse.x, mouse.y)
                    var x = startX + (p.x - pressX), y = startY + (p.y - pressY)
                    // card centre relative to screen centre, when offsetY is 0
                    var base = root.topGap + flyout.height / 2 - snapGrid.height / 2
                    var s = snapGrid.snap(x, base + y, flyout.width, flyout.height)
                    root.setPosition(s.x, s.y - base)
                }
                onReleased: finish()
                onCanceled: finish()
                onDoubleClicked: mouse => {
                    if (mouse.button === Qt.LeftButton) root.resetPosition()
                }
            }
        }
    }
}