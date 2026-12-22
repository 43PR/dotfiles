import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

// Volume + brightness OSD (the media card lives in MediaOsd.qml).
// Right-click a card to open the Widgets page of the settings window, where all
// of its options live (they are saved in the state file below and applied live).
//
// IPC:  qs ipc call volumeosd volume | brightness | settings | hide
//       (settings = open the Widgets page)
// State: ~/.config/quickshell/state/volumeosd-state.json
//
// Optional coordination with MediaOsd (so both don't pop up on a volume key):
//   MediaOsd  { id: media }
//   VolumeOsd { mediaWins: media.takesVolume }
Scope {
    id: root

    // When true, volume changes are left to the media OSD.
    property bool mediaWins: false

    // ---- window lifecycle ------------------------------------------------
    property bool mounted: false
    property real winW: 0; property real winH: 0

    // Must be longer than the fade-out (OsdCard opacity/scale = fadeMs).
    Timer {
        id: unmountTimer
        interval: root.fadeMs + 100
        onTriggered: { root.mounted = false; root.winW = 0; root.winH = 0; root.hovered = false }
    }

    // ---- constants / specs -----------------------------------------------
    readonly property int topGap: 30
    readonly property int keepVisible: 40
    readonly property int toolsHeight: 28

    readonly property var numSpec: ({
        volScale:      { min: 20,  max: 200,   def: 80 },
        volTimeout:    { min: 100, max: 30000, def: 1200 },
        flyoutWidth:   { min: 120, max: 800,   def: 320 },
        flyoutHeight:  { min: 20,  max: 60,    def: 28 },
        flyoutRadius:  { min: 0,   max: 40,    def: 40 },
        flyoutIconSize:{ min: 10,  max: 40,    def: 20 },
        flyoutTextSize:{ min: 8,   max: 24,    def: 12 },
        flyoutTrack:   { min: 2,   max: 16,    def: 5 },
        flyoutPad:     { min: 4,   max: 40,    def: 20 },
        fadeMs:        { min: 0,   max: 1500,  def: 150 },
        flyoutBgOpacity: { min: 0, max: 100,   def: 45 },
        borderOpacity: { min: 0,   max: 100,   def: 32 },
        borderWidth:   { min: 0,   max: 4,     def: 0 }
    })
    readonly property var numKeys: Object.keys(numSpec)

    readonly property var boolDefaults: ({
        volOsd: true, brightOsd: true,
        flyoutIcon: true, flyoutPercent: true,
        showTips: false
    })
    readonly property var boolKeys: Object.keys(boolDefaults)
    readonly property var posKeys: ["volOffsetX", "volOffsetY", "brightOffsetX", "brightOffsetY"]

    property real volOffsetX: 0; property real volOffsetY: 0
    property real brightOffsetX: 0; property real brightOffsetY: 0

    // Every key in numSpec needs a matching property here.
    property int volScale: numSpec.volScale.def
    property int volTimeout: numSpec.volTimeout.def
    property int flyoutWidth: numSpec.flyoutWidth.def
    property int flyoutHeight: numSpec.flyoutHeight.def; property int flyoutRadius: numSpec.flyoutRadius.def
    property int flyoutIconSize: numSpec.flyoutIconSize.def; property int flyoutTextSize: numSpec.flyoutTextSize.def
    property int flyoutTrack: numSpec.flyoutTrack.def; property int flyoutPad: numSpec.flyoutPad.def
    property int fadeMs: numSpec.fadeMs.def
    property int flyoutBgOpacity: numSpec.flyoutBgOpacity.def
    property int borderOpacity: numSpec.borderOpacity.def
    property int borderWidth: numSpec.borderWidth.def

    property bool volOsd: boolDefaults.volOsd; property bool brightOsd: boolDefaults.brightOsd
    property bool flyoutIcon: boolDefaults.flyoutIcon; property bool flyoutPercent: boolDefaults.flyoutPercent
    property bool showTips: boolDefaults.showTips

    // ---- colours -------------------------------------------------------------
    readonly property var colorChoices: ["text", "textDim", "accent", "accent2", "bg", "black", "white"]
    readonly property var colorDefaults: ({
        flyoutBgColor:     "bg",
        flyoutBorderColor: "text",
        flyoutIconColor:   "text",
        flyoutBarColor:    "text",
        flyoutTextColor:   "text"
    })
    readonly property var colorKeys: Object.keys(colorDefaults)

    property string flyoutBgColor: colorDefaults.flyoutBgColor
    property string flyoutBorderColor: colorDefaults.flyoutBorderColor
    property string flyoutIconColor: colorDefaults.flyoutIconColor
    property string flyoutBarColor: colorDefaults.flyoutBarColor
    property string flyoutTextColor: colorDefaults.flyoutTextColor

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
    // solid: backgrounds, alpha = pct (ignores the source colour's own alpha)
    function solid(c, pct) { return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, pct / 100))) }
    // fade: foreground, source alpha scaled by pct
    function fade(c, pct) { return Qt.rgba(c.r, c.g, c.b, c.a * Math.max(0, Math.min(1, pct / 100))) }

    // ---- the two cards: "vol", "bright" ---------------------------------------
    // mode: which card the OSD is showing right now
    readonly property string mode: showBright ? "bright" : "vol"

    readonly property real scaleFactor: volScale / 100        // volume + brightness share one scale
    readonly property real curX: offX(mode)
    readonly property real curY: offY(mode)

    function offX(k) { return k === "bright" ? brightOffsetX : volOffsetX }
    function offY(k) { return k === "bright" ? brightOffsetY : volOffsetY }
    function setOff(k, x, y) {
        if (k === "bright") { brightOffsetX = x; brightOffsetY = y }
        else { volOffsetX = x; volOffsetY = y }
    }

    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/volumeosd-state.json"

    // ---- volume watching ---------------------------------------------------
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.triggerOsd() }
        function onMutedChanged() { root.triggerOsd() }
    }

    // ---- scroll to change volume (same behaviour as the bar) ---------------
    // Step / max come from the bar's settings file so both stay in sync.
    property int volStep: 2
    property int volMax: 100
    property int brightStep: 5
    property real wheelAcc: 0

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var j = JSON.parse(text())
                if (typeof j.volStep === "number") root.volStep = j.volStep
                if (typeof j.volMax === "number") root.volMax = j.volMax
                if (typeof j.brightStep === "number") root.brightStep = j.brightStep
            } catch (e) {}
        }
    }

    function scrollVolume(delta) {
        if (!sink || !sink.audio) return

        // accumulate so smooth-scroll devices still give exactly one step per notch
        wheelAcc += delta
        if (Math.abs(wheelAcc) < 120) return
        var dir = wheelAcc > 0 ? 1 : -1
        wheelAcc = 0
        var step = Math.max(1, volStep)
        var cur = Math.round(sink.audio.volume * 100)
        // snap to the step grid (0, 3, 6, 9 ...)
        var next = dir > 0 ? (Math.floor(cur / step) + 1) * step
                           : (Math.ceil(cur / step) - 1) * step
        next = Math.max(0, Math.min(volMax, next))
        if (dir > 0 && sink.audio.muted) sink.audio.muted = false
        sink.audio.volume = next / 100
    }

    // ---- brightness watching ------------------------------------------------
    // Same source as the bar (brightnessctl). brightnessctl is asked once for the
    // backlight device; after that the device's sysfs "brightness" file is polled
    // (sysfs has no inotify events), so keyboard keys, the bar scroll and
    // `brightnessctl set` from anywhere all show the OSD.
    property real brightness: -1          // 0..1, -1 = no backlight
    property string brightDevPath: ""
    property real brightMaxRaw: 0
    property real brightAcc: 0
    readonly property bool hasBacklight: brightness >= 0
    readonly property int brightPct: Math.round(Math.max(0, brightness) * 100)

    Process {
        command: ["brightnessctl", "-m"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n").filter(l => l !== "")
                var line = lines.find(l => l.split(",")[1] === "backlight") ?? lines[0]
                if (!line) return
                var f = line.split(",")
                var cur = parseInt(f[2]), max = parseInt(f[4])
                if (f.length < 5 || isNaN(cur) || isNaN(max) || max <= 0) return
                root.brightMaxRaw = max
                root.brightness = cur / max
                root.brightDevPath = "/sys/class/" + f[1] + "/" + f[0]
            }
        }
    }

    FileView {
        id: brightFile
        path: root.brightDevPath !== "" ? root.brightDevPath + "/brightness" : ""
        printErrors: false

        onLoaded: {
            var raw = parseInt(brightFile.text())
            if (!isNaN(raw) && root.brightMaxRaw > 0) root.applyBrightness(raw / root.brightMaxRaw)
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: root.brightDevPath !== "" && root.brightOsd
        onTriggered: brightFile.reload()
    }

    function applyBrightness(v) {
        var changed = brightness >= 0 && Math.round(v * 100) !== Math.round(brightness * 100)
        brightness = v
        if (changed) triggerBrightOsd()
    }

    function scrollBrightness(delta) {
        if (!hasBacklight) return
        brightAcc += delta
        if (Math.abs(brightAcc) < 120) return
        var dir = brightAcc > 0 ? 1 : -1
        brightAcc = 0
        var step = Math.max(1, brightStep)
        var cur = Math.round(brightness * 100)
        var next = dir > 0 ? (Math.floor(cur / step) + 1) * step
                           : (Math.ceil(cur / step) - 1) * step
        next = Math.max(1, Math.min(100, next))
        brightness = next / 100
        Quickshell.execDetached(["brightnessctl", "set", next + "%"])
        hideTimer.restart()
    }

    // scrolling on a card: brightness card -> brightness, volume card -> volume
    function scrollFor(kind, delta) {
        if (kind === "bright") scrollBrightness(delta)
        else scrollVolume(delta)
    }

    // ---- OSD state ---------------------------------------------------------
    property bool ready: false; property bool showing: false
    property bool showBright: false
    property bool dragging: false
    property bool hovered: false     // driven by a Binding inside the OSD window
    property bool preview: false     // pinned open while customizing

    Timer { interval: 2000; running: true; onTriggered: root.ready = true }

    Timer {
        id: hideTimer
        interval: root.volTimeout   // volume + brightness share one timeout
        onTriggered: {
            if (root.hovered || root.dragging || root.preview)
                hideTimer.restart()
            else
                root.showing = false
        }
    }

    function triggerOsd() {
        if (!ready || !volOsd || mediaWins) return
        if (showing && !showBright) { hideTimer.restart(); return }
        showBright = false; showing = true
        hideTimer.restart()
    }

    function triggerBrightOsd() {
        if (!ready || !brightOsd) return
        if (showing && showBright) { hideTimer.restart(); return }
        showBright = true; showing = true
        hideTimer.restart()
    }

    // Settings live on the Widgets page of the settings window.
    function setPreview(on, kind) {
        preview = on
        if (on) {
            showBright = (kind === "bright")
            showing = true
            hideTimer.restart()
        } else {
            showing = false
        }
    }
    function openSettings() {
        preview = false
        dragging = false; showing = false
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }
    function closeAll() { preview = false; dragging = false; showing = false }

    onShowingChanged: {
        if (showing) {
            unmountTimer.stop()
            mounted = true
        } else {
            showBright = false; dragging = false
            unmountTimer.restart()
        }
    }

    IpcHandler {
        target: "volumeosd"
        function volume(): void { root.triggerOsd() }
        function brightness(): void { root.triggerBrightOsd() }
        function settings(): void { root.openSettings() }
        function hide(): void { root.closeAll() }
        function preview(kind: string): void { root.setPreview(true, kind) }
        function previewOff(): void { root.setPreview(false, "") }
    }

    // ---- helpers -------------------------------------------------------------
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, Math.round(v))) }

    // Only called while dragging; saved offsets are never rewritten by window resizes.
    function setPosition(kind, x, y) {
        var nx = x, ny = y
        var hw = flyoutWidth * scaleFactor
        if (winW > 0 && winH > 0) {
            var minY = -topGap
            nx = Math.max(keepVisible - winW / 2 - hw / 2, Math.min(winW / 2 - keepVisible + hw / 2, x))
            ny = Math.max(minY, Math.min(Math.max(minY, winH - keepVisible - topGap), y))
        }
        setOff(kind, nx, ny)
    }

    function resetPos(kind) {
        setOff(kind, 0, 0)
        saveState()
    }

    function saveState() {
        var s = {}
        posKeys.concat(numKeys, boolKeys, colorKeys).forEach(k => s[k] = root[k])
        stateFile.setText(JSON.stringify(s, null, 2))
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
                root.numKeys.forEach(k => {
                    if (typeof s[k] === "number") root[k] = root.clamp(s[k], root.numSpec[k].min, root.numSpec[k].max)
                })
                root.boolKeys.forEach(k => { if (typeof s[k] === "boolean") root[k] = s[k] })
                root.colorKeys.forEach(k => {
                    if (typeof s[k] === "string" && root.colorChoices.indexOf(s[k]) >= 0) root[k] = s[k]
                })
            } catch (e) {
                console.warn("volumeosd: could not read saved state:", e)
            }
        }
    }

    // ---- OSD window: only exists while mounted ----------------------------
    LazyLoader {
        active: root.mounted

        PanelWindow {
            id: win

            // Stays false until one tick after creation so cards animate in.
            property bool reveal: false
            readonly property Item activeCard: root.mode === "bright" ? brightPanel : flyout

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "volumeosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // The visible card (plus its hint bar) takes input. While dragging, the
            // whole window takes input so a fast cursor can't outrun the card and
            // fall onto click-through space.
            mask: Region {
                Region { item: flyout.open ? hitVol : null }
                Region { item: brightPanel.open ? hitBright : null }
                Region { item: root.dragging ? scene : null }
            }

            onWidthChanged: root.winW = width
            onHeightChanged: root.winH = height

            Component.onCompleted: {
                root.winW = width
                root.winH = height
                Qt.callLater(() => win.reveal = Qt.binding(() => root.showing))
            }

            Binding {
                target: root
                property: "hovered"
                value: flyout.hovered || brightPanel.hovered || toolsHover.hovered
            }

            Item {
                id: scene
                anchors.fill: parent

                Item {
                    id: hitVol
                    width: flyout.width * root.scaleFactor
                    height: (flyout.height + (root.mode === "vol" ? root.toolsHeight : 0)) * root.scaleFactor
                    x: (scene.width - width) / 2 + root.offX("vol")
                    y: root.topGap + root.offY("vol")
                }
                Item {
                    id: hitBright
                    width: brightPanel.width * root.scaleFactor
                    height: (brightPanel.height + (root.mode === "bright" ? root.toolsHeight : 0)) * root.scaleFactor
                    x: (scene.width - width) / 2 + root.offX("bright")
                    y: root.topGap + root.offY("bright")
                }

                SnapGrid {
                    id: snapGrid
                    active: root.dragging
                    color: Theme.text
                }

                // ---- volume popup ----
                OsdCard {
                    id: flyout
                    kind: "vol"
                    xOffset: root.volOffsetX
                    yOffset: root.volOffsetY
                    open: win.reveal && root.showing && root.mode === "vol"
                    width: root.flyoutWidth
                    height: root.flyoutHeight
                    radius: Math.min(root.flyoutRadius, height / 2)

                    DragArea { anchors.fill: parent; enabled: flyout.open; scene: scene; grid: snapGrid; kind: "vol" }

                    Text {
                        id: icon
                        anchors.left: parent.left
                        anchors.leftMargin: root.flyoutPad
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.muted ? "󰖁"
                            : root.volume <= 0 ? "󰕿"
                            : root.volume < 0.5 ? "󰖀"
                            : "󰕾"
                        visible: root.flyoutIcon
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.flyoutIconSize
                        color: root.themeColor(root.flyoutIconColor)
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: root.flyoutPad
                        visible: root.flyoutPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.muted ? "Muted" : Math.round(root.volume * 100) + "%"
                        font.pixelSize: root.flyoutTextSize
                        font.bold: true
                        color: root.themeColor(root.flyoutTextColor)
                    }

                    Rectangle {
                        anchors.left: icon.visible ? icon.right : parent.left
                        anchors.leftMargin: icon.visible ? 15 : root.flyoutPad
                        anchors.right: parent.right
                        anchors.rightMargin: root.flyoutPercent ? root.flyoutPad + 48 : root.flyoutPad
                        anchors.verticalCenter: parent.verticalCenter
                        height: root.flyoutTrack
                        radius: height / 2
                        color: "#555555"

                        Rectangle {
                            width: root.muted ? 0 : parent.width * Math.min(root.volume, 1)
                            height: parent.height
                            radius: parent.radius
                            color: root.themeColor(root.flyoutBarColor)
                            Behavior on width { NumberAnimation { duration: 100 } }
                        }
                    }
                }

                // ---- brightness popup (same look as the volume popup) ----
                OsdCard {
                    id: brightPanel
                    kind: "bright"
                    xOffset: root.brightOffsetX
                    yOffset: root.brightOffsetY
                    open: win.reveal && root.showing && root.mode === "bright"
                    width: root.flyoutWidth
                    height: root.flyoutHeight
                    radius: Math.min(root.flyoutRadius, height / 2)

                    DragArea { anchors.fill: parent; enabled: brightPanel.open; scene: scene; grid: snapGrid; kind: "bright" }

                    Text {
                        id: brightIcon
                        anchors.left: parent.left
                        anchors.leftMargin: root.flyoutPad
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.brightness < 0.34 ? "󰃞"
                            : root.brightness < 0.67 ? "󰃟"
                            : "󰃠"
                        visible: root.flyoutIcon
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: root.flyoutIconSize
                        color: root.themeColor(root.flyoutIconColor)
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: root.flyoutPad
                        visible: root.flyoutPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.hasBacklight ? root.brightPct + "%" : "N/A"
                        font.pixelSize: root.flyoutTextSize
                        font.bold: true
                        color: root.themeColor(root.flyoutTextColor)
                    }

                    Rectangle {
                        anchors.left: brightIcon.visible ? brightIcon.right : parent.left
                        anchors.leftMargin: brightIcon.visible ? 15 : root.flyoutPad
                        anchors.right: parent.right
                        anchors.rightMargin: root.flyoutPercent ? root.flyoutPad + 48 : root.flyoutPad
                        anchors.verticalCenter: parent.verticalCenter
                        height: root.flyoutTrack
                        radius: height / 2
                        color: "#555555"

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(root.brightness, 1))
                            height: parent.height
                            radius: parent.radius
                            color: root.themeColor(root.flyoutBarColor)
                            Behavior on width { NumberAnimation { duration: 100 } }
                        }
                    }
                }

                // ---- tools bar under the visible card: hint text ----
                Item {
                    id: tools
                    width: win.activeCard.width
                    height: root.toolsHeight
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: root.curX
                    anchors.top: parent.top
                    anchors.topMargin: root.topGap + root.curY + win.activeCard.height * root.scaleFactor
                    transformOrigin: Item.Top
                    scale: root.scaleFactor
                    visible: opacity > 0
                    opacity: (root.showing && (root.hovered || root.dragging)) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

                    HoverHandler { id: toolsHover; enabled: root.showing }

                    Text {
                        visible: root.showTips
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        font.pixelSize: 10
                        color: Theme.textDim
                        horizontalAlignment: Text.AlignHCenter
                        text: root.dragging ? "" : "RMB for settings · Drag to move · double-click resets"
                    }
                }
            }
        }
    }

    // ---- components --------------------------------------------------------

    component OsdCard: Rectangle {
        id: card
        property bool open: false
        property var host: root
        property string kind: "vol"          // "vol" | "bright"
        property real xOffset: 0
        property real yOffset: 0
        readonly property bool hovered: cardHover.hovered

        color: host.solid(host.themeColor(host.flyoutBgColor), host.flyoutBgOpacity)
        border.width: host.borderWidth
        border.color: host.fade(host.themeColor(host.flyoutBorderColor), host.borderOpacity)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: xOffset
        anchors.top: parent.top
        anchors.topMargin: host.topGap + yOffset
        transformOrigin: Item.Top
        opacity: open ? 1 : 0
        visible: opacity > 0
        scale: (open ? 1 : 0.9) * host.scaleFactor

        Behavior on opacity { NumberAnimation { duration: host.fadeMs } }
        Behavior on scale { NumberAnimation { duration: host.fadeMs; easing.type: Easing.OutCubic } }

        HoverHandler { id: cardHover; enabled: card.open }

        // scroll anywhere on the card: brightness card -> brightness, volume card -> volume
        WheelHandler {
            enabled: card.open
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => host.scrollFor(card.kind, e.angleDelta.y)
        }
    }

    // Fill a card with this to make the whole card draggable.
    // Right-click opens the Widgets settings page.
    component DragArea: MouseArea {
        id: da
        property var host: root
        property Item scene
        property var grid
        property string kind: "vol"
        property real pressX: 0; property real pressY: 0; property real startX: 0; property real startY: 0

        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: host.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        function finish() {
            if (!host.dragging) return
            host.dragging = false
            host.saveState()
        }

        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                host.openSettings()
                return
            }
            var p = da.mapToItem(da.scene, mouse.x, mouse.y)
            pressX = p.x; pressY = p.y
            startX = host.offX(da.kind); startY = host.offY(da.kind)
            host.dragging = true
        }
        onPositionChanged: mouse => {
            if (!host.dragging) return
            var p = da.mapToItem(da.scene, mouse.x, mouse.y)
            var x = startX + (p.x - pressX), y = startY + (p.y - pressY)
            if (da.grid) {
                var w = da.width * host.scaleFactor, h = da.height * host.scaleFactor
                // card centre relative to screen centre, when the y offset is 0
                var base = host.topGap + h / 2 - da.scene.height / 2
                var s = da.grid.snap(x, base + y, w, h)
                x = s.x
                y = s.y - base
            }
            host.setPosition(da.kind, x, y)
        }
        onReleased: finish()
        onCanceled: finish()
        onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) host.resetPos(da.kind) }
    }
}