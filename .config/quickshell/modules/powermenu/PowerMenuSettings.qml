pragma ComponentBehavior: Bound
import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.settings

// ---- power menu settings window ---------------------------------------------
// Used from PowerMenu.qml as:   PowerMenuSettings { host: root }
// `host` is the PowerMenu Scope: all state, helpers and numSpec live there.
LazyLoader {
    id: sw

    required property var host
    active: host.settingsOpen

    // ---- reusable pieces ------------------------------------------------------
    // Clickable section header with a fold chevron. `section` is the key in collapsedSections.
    component FoldHeader: Item {
        id: fh
        property string section: ""
        property string title: ""
        property bool sub: false
        width: parent.width
        height: hdr.height

        CustomizationSettings.SectionHeader {
            id: hdr
            host: sw.host
            text: fh.title
            x: fh.sub ? 12 * sw.host.menuUi : 0
            opacity: fh.sub ? 0.85 : 1
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.host.toggleSection(fh.section)
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 4 * sw.host.menuUi
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf077"; font.family: Theme.iconFont
            font.pixelSize: sw.host.th.textSizeBody * sw.host.menuUi
            color: Theme.textDim
            rotation: sw.host.isCollapsed(fh.section) ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
    }

    // Two-column grid for a foldable section's controls.
    component SectionGrid: Grid {
        property string section: ""
        visible: !sw.host.isCollapsed(section)
        width: parent.width
        columns: 2
        columnSpacing: 18 * sw.host.menuUi
    }

    // ---- the window -----------------------------------------------------------
    PanelWindow {
        id: settingsWin
        screen: sw.host.targetScreen

        readonly property real u: sw.host.menuUi

        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: sw.host.settingsNamespace
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        // only the card takes input; everything else falls through to the menu
        mask: Region { item: card }

        Item {
            id: card
            x: sw.host.settingsEffX
            y: sw.host.settingsEffY
            width: sw.host.settingsWinW
            height: sw.host.settingsWinH

            Rectangle {
                anchors.fill: parent
                radius: sw.host.th.radius * settingsWin.u
                color: Theme.bg
                border.width: 1
                border.color: Theme.alpha(Theme.text, 0.12)
            }

            FocusScope {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: sw.host.closeSettings()

                // Fallback keys, only reached when the focused control did not
                // handle the key (or nothing is focused yet): scrolling and C.
                // Tab / Shift+Tab are deliberately NOT handled here so Qt's focus
                // chain moves between controls.
                Keys.onPressed: function (event) {
                    var maxY = Math.max(0, flick.contentHeight - flick.height)
                    var step = 48 * settingsWin.u
                    var page = flick.height * 0.9
                    var dy = 0

                    switch (event.key) {
                    case Qt.Key_Down:     dy = step;  break
                    case Qt.Key_Up:       dy = -step; break
                    case Qt.Key_PageDown: dy = page;  break
                    case Qt.Key_PageUp:   dy = -page; break
                    case Qt.Key_Home:     flick.contentY = 0;    event.accepted = true; return
                    case Qt.Key_End:      flick.contentY = maxY; event.accepted = true; return
                    case Qt.Key_C:        sw.host.closeSettings();  event.accepted = true; return
                    default: return   // Tab, Escape etc. are handled elsewhere
                    }
                    flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + dy))
                    event.accepted = true
                }

                // header (also the drag handle for the whole window)
                Item {
                    id: head
                    anchors.top: parent.top
                    width: parent.width
                    height: 52 * settingsWin.u

                    // Drag area. Coordinates are taken in the (static) window
                    // frame, so moving the card does not feed back into the drag.
                    MouseArea {
                        id: headDrag
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real pressX: 0
                        property real pressY: 0
                        property real startX: 0
                        property real startY: 0

                        onPressed: mouse => {
                            var p = headDrag.mapToItem(null, mouse.x, mouse.y)
                            pressX = p.x
                            pressY = p.y
                            startX = sw.host.settingsEffX
                            startY = sw.host.settingsEffY
                            sw.host.settingsDragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!sw.host.settingsDragging) return
                            var p = headDrag.mapToItem(null, mouse.x, mouse.y)
                            sw.host.setSettingsPos(startX + (p.x - pressX), startY + (p.y - pressY))
                        }
                        onReleased: {
                            if (!sw.host.settingsDragging) return
                            sw.host.settingsDragging = false
                            sw.host.saveState()
                        }
                        onCanceled: {
                            if (!sw.host.settingsDragging) return
                            sw.host.settingsDragging = false
                            sw.host.saveState()
                        }
                        onDoubleClicked: sw.host.resetSettingsWindow()
                    }

                    Text {
                        x: 20 * settingsWin.u; y: 8 * settingsWin.u
                        text: "Power menu settings"
                        font.family: sw.host.th.fontFamily
                        font.pixelSize: sw.host.th.textSizeSection * settingsWin.u
                        font.bold: true
                        color: Theme.text
                    }
                    Text {
                        x: 20 * settingsWin.u; y: 30 * settingsWin.u
                        text: "Drag · Tab · Shift+scroll"
                        font.family: sw.host.th.fontFamily
                        font.pixelSize: sw.host.th.textSizeSmall * settingsWin.u
                        color: Theme.textDim
                    }
                    Text {
                        id: closeX
                        anchors.right: parent.right
                        anchors.rightMargin: 16 * settingsWin.u
                        y: 8 * settingsWin.u
                        width: 26 * settingsWin.u; height: 26 * settingsWin.u
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "×"
                        font.family: sw.host.th.fontFamily
                        font.pixelSize: 22 * settingsWin.u
                        color: closeArea.containsMouse ? Theme.text : Theme.textDim
                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: sw.host.closeSettings()
                        }
                    }
                }

                // Everything below the header scrolls (mouse wheel, drag,
                // or the scrollbar on the right edge).
                Flickable {
                    id: flick
                    anchors.top: head.bottom
                    anchors.topMargin: 2 * settingsWin.u
                    anchors.bottom: foot.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    contentWidth: width
                    contentHeight: contentCol.height + 12 * settingsWin.u
                    clip: true
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: contentCol
                        x: 20 * settingsWin.u
                        width: flick.width - 48 * settingsWin.u

                        // ---------------- GENERAL ----------------
                        FoldHeader { section: "general"; title: "General" }
                        SectionGrid {
                            section: "general"
                            CustomizationSettings.SliderRow { host: sw.host; key: "menuSize"; label: "Scale" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "animMs"; label: "Animation" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "tooltipScale"; label: "Tooltip size"; enabled: sw.host.showTooltips }
                            CustomizationSettings.ToggleRow {
                                host: sw.host
                                key: "showTooltips"
                                label: "Tooltips"
                                checked: sw.host.showTooltips
                            }
                        }

                        // ---------------- LAYOUT & CONTENT ----------------
                        FoldHeader { section: "layout"; title: "Layout & content" }
                        SectionGrid {
                            section: "layout"
                            CustomizationSettings.ToggleRow { host: sw.host; key: "horizontal"; label: "Horizontal"; checked: sw.host.horizontal }
                            CustomizationSettings.ToggleRow { host: sw.host; key: "showIcons"; label: "Icons"; checked: sw.host.showIcons }
                            CustomizationSettings.ToggleRow { host: sw.host; key: "showLabels"; label: "Labels"; checked: sw.host.showLabels }
                            CustomizationSettings.ToggleRow {
                                host: sw.host
                                key: "showKeyHints"
                                label: "Key hints"
                                checked: sw.host.showKeyHints
                                enabled: !sw.host.horizontal
                            }
                            CustomizationSettings.ToggleRow { host: sw.host; key: "autoFit"; label: "Auto fit"; checked: sw.host.autoFit }
                            CustomizationSettings.SliderRow { host: sw.host; key: "gridColumns"; label: "Columns"; enabled: sw.host.horizontal }
                            CustomizationSettings.SliderRow { host: sw.host; key: "itemWidth"; label: "Item width"; enabled: sw.host.autoFit && sw.host.horizontal }
                            CustomizationSettings.SliderRow { host: sw.host; key: "cardWidth"; label: "Width"; enabled: !(sw.host.autoFit && sw.host.horizontal) }
                            CustomizationSettings.SliderRow { host: sw.host; key: "itemHeight"; label: "Item height" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "itemSpacing"; label: "Item spacing" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "panelPadding"; label: "Panel padding" }
                        }

                        // ---------------- VISIBLE ACTIONS ----------------
                        FoldHeader { section: "actions"; title: "Visible actions" }
                        SectionGrid {
                            section: "actions"
                            Repeater {
                                model: sw.host.actions
                                delegate: CustomizationSettings.ToggleRow {
                                    required property var modelData
                                    host: sw.host
                                    label: modelData.label + " (" + modelData.key.toUpperCase() + ")"
                                    checked: sw.host.hiddenNames.indexOf(modelData.name) < 0
                                    onToggled: sw.host.toggleAction(modelData.name)
                                }
                            }
                        }

                        // ---------------- APPEARANCE ----------------
                        FoldHeader { section: "appearance"; title: "Appearance" }
                        SectionGrid {
                            section: "appearance"
                            CustomizationSettings.SliderRow { host: sw.host; key: "panelRadius"; label: "Panel roundness" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "itemRadius"; label: "Item roundness" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "iconSize"; label: "Icon size"; enabled: sw.host.showIcons }
                            CustomizationSettings.SliderRow { host: sw.host; key: "labelSize"; label: "Label size"; enabled: sw.host.showLabels }
                            CustomizationSettings.SliderRow { host: sw.host; key: "borderWidth"; label: "Active border" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "inactiveBorderWidth"; label: "Inactive border" }
                            CustomizationSettings.SliderRow { host: sw.host; key: "dimOpacity"; label: "Screen dim" }
                        }

                        // ---------------- BEHAVIOR ----------------
                        FoldHeader { section: "behavior"; title: "Behavior" }
                        SectionGrid {
                            section: "behavior"
                            CustomizationSettings.ToggleRow { host: sw.host; key: "hoverSelect"; label: "Hover selects"; checked: sw.host.hoverSelect }
                            CustomizationSettings.ToggleRow { host: sw.host; key: "closeOnOutside"; label: "Click outside"; checked: sw.host.closeOnOutside }
                            CustomizationSettings.ToggleRow { host: sw.host; key: "hoverGrow"; label: "Hover grow"; checked: sw.host.hoverGrow }
                        }

                        // ---------------- COLORS ----------------
                        FoldHeader { section: "colors"; title: "Colors" }
                        Item {
                            id: acRow
                            visible: !sw.host.isCollapsed("colors")
                            width: contentCol.width
                            height: visible ? 50 * settingsWin.u : 0
                            activeFocusOnTab: true

                            onActiveFocusChanged: if (activeFocus) sw.host.ensureVisible(acRow, 32 * settingsWin.u)

                            Keys.onPressed: function (event) {
                                if (event.key === Qt.Key_Left) {
                                    sw.host.cycleAccent(-1)
                                } else if (event.key === Qt.Key_Right
                                        || event.key === Qt.Key_Space
                                        || event.key === Qt.Key_Return
                                        || event.key === Qt.Key_Enter) {
                                    sw.host.cycleAccent(1)
                                } else if (event.key === Qt.Key_Down) {
                                    sw.host.focusStep(acRow, true)
                                } else if (event.key === Qt.Key_Up) {
                                    sw.host.focusStep(acRow, false)
                                } else {
                                    return
                                }
                                event.accepted = true
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3 * settingsWin.u
                                radius: Math.min(8 * settingsWin.u, sw.host.th.radius * settingsWin.u)
                                color: "transparent"
                                visible: acRow.activeFocus
                                border.width: Math.max(1, Math.round(settingsWin.u))
                                border.color: sw.host.cAccent
                            }

                            Text {
                                y: 4 * settingsWin.u
                                text: "Highlight color"
                                font.family: sw.host.th.fontFamily
                                font.pixelSize: sw.host.th.textSizeGroup * settingsWin.u
                                font.bold: true
                                color: Theme.text
                            }

                            Row {
                                id: acSegs
                                y: 22 * settingsWin.u
                                width: parent.width
                                spacing: 6 * settingsWin.u

                                Repeater {
                                    model: sw.host.accentChoices
                                    delegate: Rectangle {
                                        id: seg
                                        required property var modelData
                                        readonly property bool picked: sw.host.accentSource === modelData.id
                                        width: (acSegs.width - 2 * acSegs.spacing) / 3
                                        height: 24 * settingsWin.u
                                        radius: Math.min(8 * settingsWin.u, sw.host.th.radius * settingsWin.u)
                                        color: seg.picked
                                            ? Theme.alpha(sw.host.accentColorOf(modelData.id), 0.18)
                                            : (segArea.containsMouse ? Theme.alpha(Theme.text, 0.08) : "transparent")
                                        border.width: 1
                                        border.color: seg.picked
                                            ? sw.host.accentColorOf(modelData.id)
                                            : Theme.alpha(Theme.text, 0.2)

                                        // swatch of the Theme colour this choice maps to
                                        Rectangle {
                                            id: dot
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8 * settingsWin.u
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 10 * settingsWin.u
                                            height: 10 * settingsWin.u
                                            radius: width / 2
                                            color: sw.host.accentColorOf(seg.modelData.id)
                                        }
                                        Text {
                                            anchors.left: dot.right
                                            anchors.leftMargin: 6 * settingsWin.u
                                            anchors.right: parent.right
                                            anchors.rightMargin: 4 * settingsWin.u
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: seg.modelData.label
                                            font.family: sw.host.th.fontFamily
                                            font.pixelSize: sw.host.th.textSizeBody * settingsWin.u
                                            font.bold: seg.picked
                                            color: seg.picked ? Theme.text : Theme.textDim
                                        }
                                        MouseArea {
                                            id: segArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                acRow.forceActiveFocus()
                                                sw.host.accentSource = seg.modelData.id
                                                sw.host.saveState()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        SectionGrid {
                            section: "colors"
                            CustomizationSettings.ToggleRow { host: sw.host; colorKey: "panelBgColor"; label: "Panel background" }
                        }
                        // ---------------- OPACITY (parent of inactive/active) ----------------
                        FoldHeader { section: "opacity"; title: "Opacity" }
                        Column {
                            id: opacityGroup
                            visible: !sw.host.isCollapsed("opacity")
                            width: contentCol.width

                            // ---- panel ----
                            SectionGrid {
                                section: "opacity"
                                CustomizationSettings.SliderRow { host: sw.host; key: "panelOpacity"; label: "Panel opacity" }
                            }

                            // ---- inactive items ----
                            FoldHeader { section: "inactive"; title: "Inactive items"; sub: true }
                            SectionGrid {
                                section: "inactive"
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "itemBgColor"; label: "Background" }
                                CustomizationSettings.SliderRow { host: sw.host; key: "itemOpacity"; label: "Background opacity" }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "labelColor"; label: "Label color"; enabled: sw.host.showLabels }
                                CustomizationSettings.SliderRow { host: sw.host; key: "labelOpacity"; label: "Label opacity"; enabled: sw.host.showLabels }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "iconColor"; label: "Icon color"; enabled: sw.host.showIcons }
                                CustomizationSettings.SliderRow { host: sw.host; key: "iconOpacity"; label: "Icon opacity"; enabled: sw.host.showIcons }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "inactiveBorderColor"; label: "Border color" }
                                CustomizationSettings.SliderRow { host: sw.host; key: "inactiveBorderOpacity"; label: "Border opacity" }
                            }

                            // ---- active items ----
                            FoldHeader { section: "active"; title: "Active items"; sub: true }
                            SectionGrid {
                                section: "active"
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "itemBgActiveColor"; label: "Background" }
                                CustomizationSettings.SliderRow { host: sw.host; key: "hoverBoost"; label: "Background boost" }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "labelActiveColor"; label: "Label color"; enabled: sw.host.showLabels }
                                CustomizationSettings.SliderRow { host: sw.host; key: "labelActiveOpacity"; label: "Label opacity"; enabled: sw.host.showLabels }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "iconActiveColor"; label: "Icon color"; enabled: sw.host.showIcons }
                                CustomizationSettings.SliderRow { host: sw.host; key: "iconActiveOpacity"; label: "Icon opacity"; enabled: sw.host.showIcons }
                                CustomizationSettings.ToggleRow { host: sw.host; colorKey: "borderColor"; label: "Border color" }
                                CustomizationSettings.SliderRow { host: sw.host; key: "borderOpacity"; label: "Border opacity" }
                            }
                        }
                        // ---------------- KEY HINTS & CONFIRM (folded by default) ----------------
                        FoldHeader { section: "hints"; title: "Key hints" }
                        SectionGrid {
                            section: "hints"
                            CustomizationSettings.ToggleRow { host: sw.host; colorKey: "keyHintColor"; label: "Hint text color"; enabled: !sw.host.horizontal && sw.host.showKeyHints }
                            CustomizationSettings.SliderRow { host: sw.host; key: "keyHintOpacity"; label: "Hint text opacity"; enabled: !sw.host.horizontal && sw.host.showKeyHints }
                            CustomizationSettings.ToggleRow { host: sw.host; colorKey: "keyHintBgColor"; label: "Hint badge color"; enabled: !sw.host.horizontal && sw.host.showKeyHints }
                            CustomizationSettings.SliderRow { host: sw.host; key: "keyHintBgOpacity"; label: "Hint badge opacity"; enabled: !sw.host.horizontal && sw.host.showKeyHints }
                        }
                    }
                }

                // The scrollbar sits outside the Flickable's content so it
                // doesn't scroll away with it.
                Rectangle {
                    id: sbTrack
                    visible: flick.contentHeight > flick.height
                    x: flick.x + flick.width - 14 * settingsWin.u
                    y: flick.y
                    width: 4 * settingsWin.u
                    height: flick.height
                    radius: width / 2
                    color: Theme.alpha(Theme.text, 0.08)
                }

                Rectangle {
                    id: sbHandle
                    visible: flick.contentHeight > flick.height
                    x: flick.x + flick.width - 14 * settingsWin.u
                    width: 4 * settingsWin.u
                    radius: width / 2
                    height: Math.max(24 * settingsWin.u, flick.height * flick.visibleArea.heightRatio)
                    y: flick.y + flick.visibleArea.yPosition * flick.height
                    color: Theme.text
                    opacity: (sbArea.containsMouse || sbArea.pressed || flick.moving) ? 0.7 : 0.3
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    MouseArea {
                        id: sbArea
                        anchors.fill: parent
                        anchors.margins: -5 * settingsWin.u
                        hoverEnabled: true

                        // Not using drag.target: dragging would overwrite the
                        // handle's y binding and it would stop following the
                        // wheel afterwards. Drive contentY instead.
                        property real grabY: 0

                        onPressed: mouse => {
                            grabY = mapToItem(flick, mouse.x, mouse.y).y
                                - flick.visibleArea.yPosition * flick.height
                        }
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return
                            var span = flick.height - sbHandle.height
                            if (span <= 0)
                                return
                            var ny = mapToItem(flick, mouse.x, mouse.y).y - grabY
                            var r = Math.max(0, Math.min(1, ny / span))
                            flick.contentY = r * (flick.contentHeight - flick.height)
                        }
                    }
                }

                // footer
                Item {
                    id: foot
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 50 * settingsWin.u

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.alpha(Theme.text, 0.08)
                    }

                    Row {
                        x: 20 * settingsWin.u
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8 * settingsWin.u

                        CustomizationSettings.ActionButton {
                            host: sw.host
                            label: "Reset all"
                            enabled: sw.host.modified
                            onClicked: sw.host.resetAll()
                        }
                        CustomizationSettings.ActionButton {
                            host: sw.host
                            label: "Reset position"
                            enabled: sw.host.movedFromDefault
                            onClicked: sw.host.resetPosition()
                        }
                    }

                    CustomizationSettings.ActionButton {
                        host: sw.host
                        anchors.right: parent.right
                        anchors.rightMargin: 20 * settingsWin.u
                        anchors.verticalCenter: parent.verticalCenter
                        label: "Done"
                        primary: true
                        onClicked: sw.host.closeSettings()
                    }
                }
            }

            // Shift + scroll = zoom the whole settings window. Sits below
            // everything else in the card (z: -1) and only takes wheel events
            // that carry Shift; plain scrolling is passed on to the Flickable,
            // and clicks are never touched (no buttons accepted).
            MouseArea {
                id: zoomArea
                anchors.fill: parent
                z: -1
                acceptedButtons: Qt.NoButton
                onWheel: wheel => {
                    if (!(wheel.modifiers & Qt.ShiftModifier)) {
                        wheel.accepted = false
                        return
                    }
                    // some stacks turn Shift+wheel into a horizontal scroll
                    var d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                    if (d !== 0)
                        sw.host.setSettingsZoom(sw.host.settingsZoom + (d / 120) * sw.host.zoomStep)
                    wheel.accepted = true
                }
            }
        }
    }
}
