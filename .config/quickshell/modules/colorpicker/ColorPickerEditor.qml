import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import Quickshell.Wayland
import "ColorUtil.js" as CU

PanelWindow {
    id: win
    property var ctl

    readonly property bool active: ctl.mode === "editing"
    property real h: 0
    property real s: 0
    property real l: 0
    readonly property var rgb: CU.hslToRgb(h, s, l)
    readonly property string hexStr: CU.hex(rgb)

    function setRgb(r, g, b) { var c = CU.rgbToHsl(r, g, b); h = c.h; s = c.s; l = c.l; }
    function copyAs(kind) { ctl.copyText(CU.format(rgb, kind)); ctl.pushHistory(hexStr); }

    onActiveChanged: if (active) setRgb(ctl.picked.r, ctl.picked.g, ctl.picked.b)

    screen: {
        for (var i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === ctl.curScreen) return Quickshell.screens[i];
        return Quickshell.screens[0];
    }
    visible: active
    color: "transparent"
    // only the card takes mouse input; everything else goes to the windows below
    mask: Region {
        x: card.x; y: card.y
        width: card.width * card.scale
        height: card.height * card.scale
    }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "colorpicker-editor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // ── Small building blocks ──

    // Ghost pill button: transparent, hairline border, accent on hover
    component Btn: Rectangle {
        property string text: ""
        property bool checked: false
        readonly property bool lit: checked || m.containsMouse
        signal clicked()
        implicitWidth: t.implicitWidth + 20; height: 24; radius: 12
        color: lit ? Theme.alpha(Theme.accent, 0.16) : "transparent"
        border.width: 1
        border.color: lit ? Theme.accent : Theme.borderAccent
        Behavior on color { ColorAnimation { duration: 120 } }
        Text { id: t; anchors.centerIn: parent; text: parent.text
               font.family: Theme.fontFamily; font.pixelSize: 10; font.letterSpacing: 0.5
               color: parent.lit ? Theme.accent : Theme.textDim }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
    }

    // Flat input row: LABEL  value  [Copy]
    component Field: Rectangle {
        id: f
        property var ed
        property string kind: "hex"
        function refresh() { inp.text = CU.format(ed.rgb, kind); }
        height: 34; radius: 8; color: "transparent"
        border.width: 1
        border.color: inp.activeFocus ? Theme.accent : Theme.alpha(Theme.text, 0.12)
        Component.onCompleted: refresh()
        Connections { target: f.ed; function onRgbChanged() { f.refresh(); } }
        Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: f.kind.toUpperCase()
               color: Theme.textFaint; font.family: Theme.fontFamily; font.pixelSize: 9
               font.bold: true; font.letterSpacing: 1.5; width: 28 }
        TextInput {
            id: inp
            x: 46; width: parent.width - 46 - copyBtn.width - 14
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text; selectionColor: Theme.accent
            selectedTextColor: CU.readable(Theme.accent); selectByMouse: true
            font.family: Theme.fontFamily; font.pixelSize: 12
            onAccepted: {
                var c = CU.parse(text);
                if (c) f.ed.setRgb(c.r, c.g, c.b); else f.refresh();
            }
        }
        Btn { id: copyBtn; text: "Copy"; height: 22; radius: 11
              anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
              onClicked: f.ed.copyAs(f.kind) }
    }

    // Thin gradient track with a ring handle
    component HSlider: Item {
        id: sl
        property string label: ""
        property real from: 0
        property real to: 100
        property real value: 0
        property var colors: []
        signal moved(real v)
        height: 18
        Text { id: lt; text: sl.label; color: Theme.textFaint; font.family: Theme.fontFamily
               font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.5
               width: 14; anchors.verticalCenter: parent.verticalCenter }
        Item {
            id: track
            anchors { left: lt.right; right: vt.left; leftMargin: 6; rightMargin: 6; top: parent.top; bottom: parent.bottom }
            Canvas {
                id: cv
                x: 6; width: parent.width - 12; height: 4; anchors.verticalCenter: parent.verticalCenter
                onWidthChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var g = ctx.createLinearGradient(0, 0, width, 0);
                    for (var i = 0; i < sl.colors.length; i++) g.addColorStop(i / (sl.colors.length - 1), sl.colors[i]);
                    ctx.fillStyle = g;
                    ctx.roundedRect(0, 0, width, height, 2, 2);
                    ctx.fill();
                }
                Connections { target: sl; function onColorsChanged() { cv.requestPaint(); } }
            }
            Rectangle {
                width: 12; height: 12; radius: 6; color: "white"
                border.color: Theme.bgPanel; border.width: 2
                anchors.verticalCenter: parent.verticalCenter
                x: (sl.value - sl.from) / (sl.to - sl.from) * (track.width - 12)
            }
            MouseArea {
                anchors.fill: parent
                function set(mx) { sl.moved(sl.from + CU.clamp((mx - 6) / (track.width - 12), 0, 1) * (sl.to - sl.from)); }
                onPressed: m => set(m.x)
                onPositionChanged: m => { if (pressed) set(m.x); }
            }
        }
        Text { id: vt; text: Math.round(sl.value); color: Theme.textDim; font.family: Theme.fontFamily; font.pixelSize: 10
               width: 26; horizontalAlignment: Text.AlignRight; anchors { right: parent.right; verticalCenter: parent.verticalCenter } }
    }

    SnapGrid {
        id: snapGrid
        active: headDrag.pressed && headDrag.moved
        color: Theme.text
    }

    Rectangle {
        id: card
        transformOrigin: Item.TopLeft
        scale: ctl.editorZoom
        // saved position, or centered until you first drag it
        x: ctl.editorX < 0 ? (win.width - width * scale) / 2
                           : Math.max(0, Math.min(ctl.editorX, win.width - width * scale))
        y: ctl.editorY < 0 ? (win.height - height * scale) / 2
                           : Math.max(0, Math.min(ctl.editorY, win.height - height * scale))
        width: 340

        readonly property int pad: 12      // same space on all four sides
        height: col.implicitHeight + 2 * pad
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.alpha(Theme.text, 0.12)
        focus: true
        Keys.onEscapePressed: ctl.stop()

        MouseArea {
            anchors.fill: parent
            onPressed: card.forceActiveFocus()
            onWheel: w => {
                if (w.modifiers & Qt.ShiftModifier)
                    ctl.zoomEditor(w.angleDelta.y || w.angleDelta.x)
            }
        }
        // invisible drag handle over the top part (padding + color preview)
        MouseArea {
            id: headDrag
            width: parent.width; height: card.pad + 72
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property bool moved: false
            property point start
            property real startX: 0
            property real startY: 0

            onPressed: m => {
                moved = false;
                card.forceActiveFocus();
                start = mapToItem(win.contentItem, m.x, m.y);
                startX = card.x;
                startY = card.y;
            }

            onPositionChanged: m => {
                if (!pressed) return;
                const p = mapToItem(win.contentItem, m.x, m.y);
                const dx = p.x - start.x, dy = p.y - start.y;
                // ignore tiny jitters so clicks and double clicks don't nudge the card
                if (!moved && Math.abs(dx) + Math.abs(dy) < 5) return;
                moved = true;

                const cw = card.width * card.scale, ch = card.height * card.scale;
                const midX = (win.width - cw) / 2, midY = (win.height - ch) / 2;
                const snapped = snapGrid.snap(startX + dx - midX, startY + dy - midY, cw, ch);
                card.x = Math.max(0, Math.min(win.width - cw, midX + snapped.x));
                card.y = Math.max(0, Math.min(win.height - ch, midY + snapped.y));
            }

            onReleased: if (moved) ctl.saveEditorPos(card.x, card.y)
            onCanceled: if (moved) ctl.saveEditorPos(card.x, card.y)

            // double click: forget the saved spot and go back to the center
            onDoubleClicked: {
                moved = false;
                ctl.saveEditorPos(-1, -1);
                // dragging broke the x / y bindings, so restore them
                card.x = Qt.binding(() => (win.width - card.width * card.scale) / 2);
                card.y = Qt.binding(() => (win.height - card.height * card.scale) / 2);
            }
        }

        Column {
            id: col
            x: card.pad; y: card.pad; width: parent.width - 2 * card.pad
            spacing: 14

            // ── Preview ──

            // ── Preview ──
            Rectangle {
                width: parent.width; height: 72; radius: 12
                color: Qt.rgba(win.rgb.r / 255, win.rgb.g / 255, win.rgb.b / 255, 1)
                border.width: 1; border.color: Theme.borderAccent
                Text { anchors.centerIn: parent; text: win.hexStr; font.family: Theme.fontFamily
                       font.pixelSize: 18; font.bold: true; font.letterSpacing: 2
                       color: CU.readable(win.rgb) }

                Text {
                    anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 14 }
                    text: "PICK AGAIN"
                    color: CU.readable(win.rgb)
                    opacity: againMa.containsMouse ? 1 : 0.65
                    font.family: Theme.fontFamily
                    font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.5
                    MouseArea {
                        id: againMa
                        anchors.fill: parent; anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ctl.again()
                    }
                }
            }

            // ── Values ──
            Column {
                width: parent.width
                spacing: 6
                Field { width: parent.width; ed: win; kind: "hex" }
                Field { width: parent.width; ed: win; kind: "rgb" }
                Field { width: parent.width; ed: win; kind: "hsl" }
            }

            // ── Sliders ──
            Column {
                width: parent.width
                spacing: 6
                HSlider {
                    width: parent.width; label: "H"; from: 0; to: 360; value: win.h
                    colors: ["#f00", "#ff0", "#0f0", "#0ff", "#00f", "#f0f", "#f00"]
                    onMoved: v => win.h = v
                }
                HSlider {
                    width: parent.width; label: "S"; from: 0; to: 100; value: win.s
                    colors: [CU.hex(CU.hslToRgb(win.h, 0, win.l)), CU.hex(CU.hslToRgb(win.h, 100, win.l))]
                    onMoved: v => win.s = v
                }
                HSlider {
                    width: parent.width; label: "L"; from: 0; to: 100; value: win.l
                    colors: ["#000000", CU.hex(CU.hslToRgb(win.h, win.s, 50)), "#ffffff"]
                    onMoved: v => win.l = v
                }
            }

            // ── History ──
            Item {
                width: parent.width; height: 22

                // click anywhere on the header to fold / unfold
                MouseArea {
                    id: histHead
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ctl.toggleHistoryHidden()
                }

                Text {
                    id: histTitle
                    anchors.verticalCenter: parent.verticalCenter
                    text: "HISTORY  " + ctl.history.length + "/" + ctl.historyLimit
                    color: Theme.textFaint; font.family: Theme.fontFamily
                    font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.5
                }

                // plain text button: no border, no background
                Text {
                    anchors { left: histTitle.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    text: "CLEAR"
                    color: clearMa.containsMouse ? Theme.accent : Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.5
                    MouseArea {
                        id: clearMa
                        anchors.fill: parent; anchors.margins: -5
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ctl.clearHistory()
                    }
                }

                Text {
                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    text: "\uf077"
                    font.family: "Symbols Nerd Font"; font.pixelSize: 11
                    color: histHead.containsMouse ? Theme.accent : Theme.textDim
                    rotation: ctl.historyHidden ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
                }
            }

            // slides open / closed
            Item {
                id: histDrawer
                property real open: ctl.historyHidden ? 0 : 1
                Behavior on open { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                width: parent.width
                height: histBody.implicitHeight * open
                visible: open > 0
                clip: open < 1
                opacity: open

                Column {
                    id: histBody
                    width: parent.width

                    Grid {
                        width: parent.width
                        columns: 10; spacing: 5
                        Repeater {
                            model: ctl.history
                            Rectangle {
                                required property string modelData
                                width: (col.width - 9 * 5) / 10; height: width; radius: 6
                                color: modelData
                                border.width: 1
                                border.color: hm.containsMouse ? Theme.text : Theme.borderAccent
                                scale: hm.containsMouse ? 1.12 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                MouseArea {
                                    id: hm; anchors.fill: parent; hoverEnabled: true
                                    onClicked: { var c = CU.parse(modelData); if (c) win.setRgb(c.r, c.g, c.b); }
                                }
                            }
                        }
                    }
                    Text {
                        visible: ctl.history.length === 0
                        text: "Sampled colors appear here."; color: Theme.textFaint
                        font.family: Theme.fontFamily; font.pixelSize: 10
                    }
                }
            }

            // ── Hairline divider with centered toggle ──
            Item {
                width: parent.width; height: 14
                Rectangle {
                    anchors { left: parent.left; right: tgl.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    height: 1; color: Theme.borderAccent; opacity: 0.6
                }
                Rectangle {
                    anchors { left: tgl.right; right: parent.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    height: 1; color: Theme.borderAccent; opacity: 0.6
                }
                Rectangle {
                    id: tgl
                    anchors.centerIn: parent
                    width: 30; height: 14; radius: 7
                    color: tm.containsMouse ? Theme.alpha(Theme.accent, 0.16) : "transparent"
                    border.width: 1
                    border.color: tm.containsMouse ? Theme.accent : Theme.borderAccent
                    Text {
                        anchors.centerIn: parent
                        text: "▾"
                        rotation: ctl.actionsHidden ? 180 : 0
                        Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        color: tm.containsMouse ? Theme.accent : Theme.textFaint
                        font.family: Theme.fontFamily; font.pixelSize: 9
                    }
                    MouseArea {
                        id: tm; anchors.fill: parent; hoverEnabled: true
                        onClicked: ctl.toggleActionsHidden()
                    }
                }
            }
            // ── Mouse actions (slides open / closed) ──
            Item {
                id: drawer
                property real open: ctl.actionsHidden ? 0 : 1
                Behavior on open { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                width: parent.width
                height: acts.implicitHeight * open
                visible: open > 0
                clip: true

                Column {
                    id: acts
                    width: parent.width
                    y: drawer.height - implicitHeight
                    opacity: drawer.open
                    spacing: 6
                    Repeater {
                        model: [
                            { label: "LMB", which: "left" },
                            { label: "MMB", which: "middle" },
                            { label: "RMB", which: "right" }
                        ]
                        Row {
                            id: ar
                            required property var modelData
                            readonly property string current:
                                modelData.which === "left" ? ctl.leftClick
                                : modelData.which === "middle" ? ctl.middleClick : ctl.rightClick
                            width: acts.width
                            spacing: 6
                            Text { text: ar.modelData.label; width: 30; height: 24
                                   verticalAlignment: Text.AlignVCenter
                                   color: Theme.textFaint; font.family: Theme.fontFamily
                                   font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.5 }
                            Repeater {
                                model: ctl.actions
                                Btn {
                                    required property var modelData
                                    width: (ar.width - 30 - 3 * ar.spacing) / 3
                                    text: modelData.label
                                    checked: ar.current === modelData.id
                                    onClicked: ctl.setAction(ar.modelData.which, modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}