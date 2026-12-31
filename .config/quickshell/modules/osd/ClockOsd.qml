import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Simple clock card (template). Same structure as LyricsOsd.qml.
//
//   qs ipc call clock toggle      (also: show / hide)
//
// Card:  drag to move, click to hide (optional), right-click opens the Widgets page.
//
// Look is customised from the Widgets page of the settings window, which edits
//   ~/.config/quickshell/state/clockosd-state.json
// (this file watches it, so changes apply live).
//
// Hook-up: add `ClockOsd {}` to shell.qml next to `LyricsOsd {}`.
Scope {
    id: root

    // ---- content ----------------------------------------------------------------
    property bool showSeconds: true
    property bool use24h: true
    property bool showAmPm: false        // only used when use24h is off
    property bool showDate: false
    property bool dateUpper: false
    property bool bold: false
    property bool vertical: true         // hour on top, minutes below
    property int vertSpacing: -10        // gap between stacked lines (negative = tighter)
    property int hourOpacity: 60
    property int minuteOpacity: 60
    property int secondsOpacity: 60
    property int dateOpacity: 100
    property string dateFormat: "short"  // long | short | numeric
    property string dateOrder: "md"      // dm = day / month, md = month / day
    property bool clockGradient: true
    property string gradColorA: "textDim"
    property string gradColorB: "text"
    property int gradStart: 0
    property int gradEnd: 100

    // ---- behaviour --------------------------------------------------------------
    property bool clickToHide: false
    property bool onTop: false           // above windows (off = below windows, desktop style)
    property bool showOnStartup: false
    property bool pinToWorkspace: false  // pin button turns the card into a real window

    // ---- look (all editable from the Widgets page) --------------------------------
    property int hourSize: 56
    property int minuteSize: 72
    property int secondsSize: 56
    property int dateSize: 18
    property int letterSpacing: 0
    property int lineSpacing: 4
    property int padding: 20
    property int cardRadius: 24
    property int bgOpacity: 0
    property int borderOpacity: 0
    property int borderWidth: 1
    property int globalScale: 80                 // % of everything inside the card
    readonly property real gs: globalScale / 100

    property string bgColor: "bg"
    property string borderColor: "accent2"
    property string hourColor: "text"
    property string minuteColor: "text"
    property string secondsColor: "text"
    property string dateColor: "textDim"

    // clock font (separate from the global Theme.fontFamily; "" = use the global font)
    property string fontFamily: ""
    readonly property string effectiveFont: fontFamily !== "" ? fontFamily : Theme.fontFamily

    // ---- position (drag offset from the default spot: screen centre) ---------------
    property real offsetX: 0
    property real offsetY: 0

    // ---- tilt -------------------------------------------------------------------
    property int tiltStrength: 0
    property bool tiltFrozen: false
    property real tiltPosX: 0            // frozen pointer position, -0.5..0.5
    property real tiltPosY: 0
    property bool dragging: false
    property real winW: 0
    property real winH: 0
    readonly property int keepVisible: 40

    // ---- state ------------------------------------------------------------------
    property bool shown: false
    property bool wasShown: false        // restored when a preview ends
    property bool initDone: false

    // ---- pinning ----------------------------------------------------------------
    property bool pinned: false          // card ignores click-to-hide
    property bool previewing: false      // opened by the Widgets page preview
    property bool windowPinned: false    // card lives in a real (floating) window
    property real cardW: 200             // card size, reported by the card (sizes the window)
    property real cardH: 100
    property Item windowHost: null       // item inside the pinned window that holds the card
    readonly property bool pinnedHere: pinned || windowPinned

    onPinToWorkspaceChanged: { pinned = false; windowPinned = false }
    onWindowPinnedChanged: if (!windowPinned) winDragging = false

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
        var x = Math.round(scr.x + scr.width / 2 + offsetX - Math.ceil(cardW) / 2)
        var y = Math.round(scr.y + scr.height / 2 + offsetY - Math.ceil(cardH) / 2)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^clockosd$" })')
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
        // offsets are measured from the screen centre
        var x = cx - grabX + cardW / 2 - (scr.x + scr.width / 2)
        var y = cy - grabY + cardH / 2 - (scr.y + scr.height / 2)
        var s = gridRef.snap(x, y, cardW, cardH)
        setPosition(s.x, s.y, cardW, cardH)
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
    readonly property var dateFormats: ({ long: "dddd, d MMMM", short: "ddd d MMM", numeric: "dd/MM/yyyy" })
    readonly property var dateFormatsMd: ({ long: "dddd, MMMM d", short: "ddd MMM d", numeric: "MM/dd/yyyy" })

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

    // ---- time text ----------------------------------------------------------------
    SystemClock {
        id: clock
        precision: root.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property string hourText: {
        var h = clock.date.getHours()
        if (use24h) return (h < 10 ? "0" : "") + h
        return String(h % 12 || 12)
    }
    readonly property string minText: Qt.formatDateTime(clock.date, "mm")
    readonly property string ampm: (!use24h && showAmPm) ? (clock.date.getHours() < 12 ? "AM" : "PM") : ""
    readonly property string ampmText: ampm !== "" ? " " + ampm : ""

    // horizontal layout
    readonly property string timeMain: hourText + ":" + minText + (showSeconds ? "" : ampmText)
    readonly property string secText:
        showSeconds ? Qt.formatDateTime(clock.date, ":ss") + ampmText : ""
    // vertical layout: small third line with seconds and/or AM/PM
    readonly property string belowText:
        showSeconds ? Qt.formatDateTime(clock.date, "ss") + ampmText : ampm
    readonly property var activeDateFormats: dateOrder === "md" ? dateFormatsMd : dateFormats
    readonly property string dateText:
        Qt.formatDateTime(clock.date, activeDateFormats[dateFormat] ?? activeDateFormats.long)

    // ---- saved settings (written by the Widgets page) ---------------------------
    readonly property var numSpec: ({
        globalScale:   { min: 30, max: 200, def: 80 },
        hourSize:      { min: 24, max: 300, def: 56 },
        minuteSize:    { min: 24, max: 300, def: 72 },
        secondsSize:   { min: 8,  max: 300, def: 56 },
        dateSize:      { min: 8,  max: 80,  def: 18 },
        letterSpacing: { min: 0,  max: 20,  def: 0 },
        lineSpacing:   { min: 0,  max: 40,  def: 4 },
        padding:       { min: 0,  max: 80,  def: 20 },
        cardRadius:    { min: 0,  max: 80,  def: 24 },
        bgOpacity:     { min: 0,  max: 100, def: 0 },
        borderOpacity: { min: 0,  max: 100, def: 0 },
        borderWidth:   { min: 0,  max: 4,   def: 1 },
        vertSpacing:   { min: -80, max: 40, def: -10 },
        hourOpacity:    { min: 0, max: 100, def: 40 },
        minuteOpacity:  { min: 0, max: 100, def: 60 },
        secondsOpacity: { min: 0, max: 100, def: 40 },
        dateOpacity:    { min: 0, max: 100, def: 100 },
        gradStart:      { min: 0, max: 100, def: 0 },
        gradEnd:        { min: 0, max: 100, def: 100 },
        tiltStrength:   { min: 0, max: 70,  def: 0 }
    })
    readonly property var boolKeys: ["showSeconds", "use24h", "showAmPm", "showDate", "dateUpper", "bold",
                                     "clickToHide", "onTop", "showOnStartup", "pinToWorkspace", "vertical", "clockGradient", "tiltFrozen"]
    readonly property var colorKeys: ["bgColor", "borderColor", "hourColor", "minuteColor", "secondsColor", "dateColor", "gradColorA", "gradColorB"]

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/clockosd-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: { if (!root.dragging && !root.winDragging) reload() }

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                if (typeof s.offsetX === "number") root.offsetX = s.offsetX
                if (typeof s.offsetY === "number") root.offsetY = s.offsetY
                if (typeof s.tiltPosX === "number") root.tiltPosX = s.tiltPosX
                if (typeof s.tiltPosY === "number") root.tiltPosY = s.tiltPosY
                Object.keys(root.numSpec).forEach(function (k) {
                    if (typeof s[k] === "number")
                        root[k] = Math.max(root.numSpec[k].min, Math.min(root.numSpec[k].max, Math.round(s[k])))
                })
                root.boolKeys.forEach(function (k) { if (typeof s[k] === "boolean") root[k] = s[k] })
                root.colorKeys.forEach(function (k) {
                    if (typeof s[k] === "string" && root.colorChoices.indexOf(s[k]) >= 0) root[k] = s[k]
                })
                if (typeof s.dateFormat === "string" && root.dateFormats[s.dateFormat] !== undefined)
                    root.dateFormat = s.dateFormat
                if (typeof s.fontFamily === "string") root.fontFamily = s.fontFamily
                if (s.dateOrder === "dm" || s.dateOrder === "md") root.dateOrder = s.dateOrder
            } catch (e) {
                console.warn("clockosd: could not read saved state:", e)
            }
            if (!root.initDone) {
                root.initDone = true
                if (root.showOnStartup) root.shown = true
            }
        }
    }

    // ---- dragging -------------------------------------------------------------
    // Keeps at least `keepVisible` px of the card on screen.
    function setPosition(x, y, w, h) {
        var nx = x, ny = y
        if (winW > 0 && winH > 0) {
            nx = Math.max(keepVisible - winW / 2 - w / 2, Math.min(winW / 2 - keepVisible + w / 2, x))
            ny = Math.max(keepVisible - winH / 2 - h / 2, Math.min(winH / 2 - keepVisible + h / 2, y))
        }
        offsetX = nx; offsetY = ny
    }

    // Merge into the existing file so the Widgets page settings are kept.
    function savePosition() {
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        s.offsetX = Math.round(offsetX)
        s.offsetY = Math.round(offsetY)
        stateFile.setText(JSON.stringify(s, null, 2))
    }

    function saveTilt() {
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        s.tiltFrozen = tiltFrozen
        s.tiltPosX = tiltPosX
        s.tiltPosY = tiltPosY
        stateFile.setText(JSON.stringify(s, null, 2))
    }

    // Right-click: open the Widgets page of the settings window.
    function openSettings() {
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }

    onShownChanged: {
        if (!shown) { pinned = false; windowPinned = false; dragging = false; previewing = false }
    }

    // ---- IPC ----------------------------------------------------------------
    IpcHandler {
        target: "clock"
        function toggle(): void { root.shown = !root.shown }
        function show(): void { root.shown = true }
        function hide(): void { root.shown = false }
        function pin(): void { if (root.shown) root.togglePinned() }
        function preview(kind: string): void {
            if (!root.previewing) root.wasShown = root.shown
            root.shown = true
            root.previewing = true
            if (root.pinToWorkspace) root.windowPinned = true
            else root.pinned = true           // click-to-hide can't close it mid-edit
        }
        function previewOff(): void {
            root.windowPinned = false
            root.pinned = false
            root.previewing = false
            root.shown = root.wasShown
        }
    }

    // ---- overlay window: only exists while shown ------------------------------------
    // Full-screen and transparent; only the card takes input.
    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: root.winDragging ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "clockosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // The card takes input. While dragging, the whole window does, so a fast
            // cursor can't outrun the card.
            mask: Region {
                Region { item: root.windowPinned ? null : card }
                Region { item: root.dragging ? scene : null }
            }

            onWidthChanged: root.winW = width
            onHeightChanged: root.winH = height
            Component.onCompleted: { root.winW = width; root.winH = height }

            // Card size, reported to the root (used to size the pinned window).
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

                Rectangle {
                    id: card
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    // size follows the text
                    width: Math.max(timeRow.width, dateLabel.visible ? dateLabel.implicitWidth : 0)
                           * root.gs + root.padding * 2
                    height: col.height * root.gs + root.padding * 2
                    x: root.windowPinned ? 0 : (scene.width - width) / 2 + root.offsetX
                    y: root.windowPinned ? 0 : (scene.height - height) / 2 + root.offsetY
                    radius: root.cardRadius
                    color: root.solid(root.themeColor(root.bgColor), root.bgOpacity)
                    border.width: root.borderWidth
                    border.color: root.fade(root.themeColor(root.borderColor), root.borderOpacity)

                    property real liveX: 0
                    property real liveY: 0
                    readonly property real poseX: root.tiltFrozen ? root.tiltPosX : liveX
                    readonly property real poseY: root.tiltFrozen ? root.tiltPosY : liveY

                    function toggleFreeze() {
                        if (!root.tiltFrozen) { root.tiltPosX = liveX; root.tiltPosY = liveY }
                        root.tiltFrozen = !root.tiltFrozen
                        root.saveTilt()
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

                    HoverHandler {
                        id: cardHover
                        onPointChanged: {
                            if (!hovered || root.dragging || root.winDragging) return
                            card.liveX = Math.max(-0.5, Math.min(0.5, point.position.x / card.width - 0.5))
                            card.liveY = Math.max(-0.5, Math.min(0.5, point.position.y / card.height - 0.5))
                        }
                        onHoveredChanged: if (!hovered) { card.liveX = 0; card.liveY = 0 }
                    }

                    // drag to move, click to hide (optional), right-click opens settings
                    MouseArea {
                        id: da
                        anchors.fill: parent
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
                            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return   // ignore tiny jitter
                            moved = true
                            var s = snapGrid.snap(startX + dx, startY + dy, card.width, card.height)
                            root.setPosition(s.x, s.y, card.width, card.height)
                        }
                        onReleased: mouse => {
                            var wasClick = !moved && mouse.button === Qt.LeftButton
                            finish()
                            if (wasClick && root.clickToHide && !root.pinnedHere) root.shown = false
                        }
                        onCanceled: finish()
                    }

                    Column {
                        id: col
                        anchors.centerIn: parent
                        spacing: root.lineSpacing
                        scale: root.gs
                        transformOrigin: Item.Center

                        Item {
                            id: timeRow
                            anchors.horizontalCenter: parent.horizontalCenter
                            // shared baseline for the horizontal layout
                            readonly property real base: Math.max(timeLabel.baselineOffset, minLabel.baselineOffset)
                            width: root.vertical
                                   ? Math.max(timeLabel.implicitWidth, minLabel.implicitWidth, secLabel.implicitWidth)
                                   : timeLabel.implicitWidth + colonLabel.implicitWidth
                                     + minLabel.implicitWidth + secLabel.implicitWidth
                            height: root.vertical
                                    ? timeLabel.implicitHeight + root.vertSpacing + minLabel.implicitHeight
                                      + (secLabel.text !== "" ? root.vertSpacing + secLabel.implicitHeight : 0)
                                    : base + Math.max(timeLabel.implicitHeight - timeLabel.baselineOffset,
                                                      minLabel.implicitHeight - minLabel.baselineOffset)

                            // the texts; with the gradient on they only act as a mask
                            Item {
                            id: clockSrc
                            anchors.fill: parent
                            // always a hidden 2x layer; shown through one of the effects below
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 2)),
                                                       Math.max(1, Math.ceil(height * 2)))

                            // hour
                            Text {
                                id: timeLabel
                                x: root.vertical ? (timeRow.width - width) / 2 : 0
                                y: root.vertical ? 0 : timeRow.base - baselineOffset
                                text: root.hourText
                                renderType: Text.QtRendering
                                font.family: root.effectiveFont
                                font.pixelSize: root.hourSize
                                font.bold: root.bold
                                font.letterSpacing: root.letterSpacing
                                color: root.fade(root.themeColor(root.hourColor), root.hourOpacity)
                            }

                            // ":" (horizontal only, follows the hour)
                            Text {
                                id: colonLabel
                                x: timeLabel.implicitWidth
                                y: timeLabel.y
                                text: root.vertical ? "" : ":"
                                renderType: Text.QtRendering
                                font: timeLabel.font
                                color: timeLabel.color
                            }

                            // minutes
                            Text {
                                id: minLabel
                                x: root.vertical ? (timeRow.width - width) / 2
                                                 : timeLabel.implicitWidth + colonLabel.implicitWidth
                                y: root.vertical ? timeLabel.implicitHeight + root.vertSpacing
                                                 : timeRow.base - baselineOffset
                                text: root.minText + (!root.vertical && !root.showSeconds ? root.ampmText : "")
                                renderType: Text.QtRendering
                                font.family: root.effectiveFont
                                font.pixelSize: root.minuteSize
                                font.bold: root.bold
                                font.letterSpacing: root.letterSpacing
                                color: root.fade(root.themeColor(root.minuteColor), root.minuteOpacity)
                            }

                            // seconds: beside the minutes, or under them
                            Text {
                                id: secLabel
                                x: root.vertical ? (timeRow.width - width) / 2 : minLabel.x + minLabel.implicitWidth
                                y: root.vertical
                                   ? minLabel.y + minLabel.implicitHeight + root.vertSpacing
                                   : timeRow.base - baselineOffset
                                text: root.vertical ? root.belowText : root.secText
                                renderType: Text.QtRendering
                                font.family: root.effectiveFont
                                font.pixelSize: root.secondsSize
                                font.bold: root.bold
                                font.letterSpacing: root.letterSpacing
                                color: root.fade(root.themeColor(root.secondsColor), root.secondsOpacity)
                            }
                            }   // end of clockSrc

                            // gradient fill (top to bottom), shown through the text shapes
                            Rectangle {
                                id: clockFill
                                anchors.fill: parent
                                visible: false
                                layer.enabled: true
                                layer.smooth: true
                                layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * 2)),
                                                           Math.max(1, Math.ceil(height * 2)))
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: root.themeColor(root.gradColorA) }
                                    GradientStop { position: Math.min(root.gradStart, root.gradEnd) / 100
                                                   color: root.themeColor(root.gradColorA) }
                                    GradientStop { position: Math.max(root.gradStart, root.gradEnd) / 100
                                                   color: root.themeColor(root.gradColorB) }
                                    GradientStop { position: 1.0; color: root.themeColor(root.gradColorB) }
                                }
                            }
                            // gradient off: just show the text layer as it is
                            MultiEffect {
                                anchors.fill: parent
                                visible: !root.clockGradient
                                source: clockSrc
                                autoPaddingEnabled: false
                            }
                            // gradient on: gradient shown through the text shape
                            MultiEffect {
                                anchors.fill: parent
                                visible: root.clockGradient
                                source: clockFill
                                maskEnabled: true
                                maskSource: clockSrc
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                                autoPaddingEnabled: false
                            }
                        }

                        Text {
                            id: dateLabel
                            visible: root.showDate
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.dateText
                            font.family: root.effectiveFont
                            font.pixelSize: root.dateSize
                            font.capitalization: root.dateUpper ? Font.AllUppercase : Font.MixedCase
                            color: root.fade(root.themeColor(root.dateColor), root.dateOpacity)
                        }
                    }
                    // pin button (top right), declared last so it sits above the drag area
                    Rectangle {
                        z: 10
                        anchors { top: parent.top; right: parent.right; margins: 6 }
                        width: 22; height: 22; radius: 7
                        color: root.pinnedHere ? Theme.alpha(Theme.accent, 0.18)
                             : pinArea.containsMouse ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        opacity: cardHover.hovered ? (pinArea.containsMouse ? 1 : 0.6) : 0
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

    // ---- pinned to a workspace: a real window that holds the card ------------------------
    LazyLoader {
        active: root.shown && root.windowPinned

        FloatingWindow {
            title: "clockosd"
            color: "transparent"
            implicitWidth: Math.ceil(root.cardW)
            implicitHeight: Math.ceil(root.cardH)
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: { root.windowPinned = false; if (root.previewing) root.shown = root.wasShown }

            // Open at the same spot as the overlay card.
            Timer {
                interval: 200            // give Hyprland time to map the window
                running: true
                onTriggered: root.moveWindow(root.focusedScreen())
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