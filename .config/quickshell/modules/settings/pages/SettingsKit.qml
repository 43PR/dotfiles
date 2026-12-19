import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

// Shared building blocks for the settings pages (BarPage, KeybindsPage, ...).
// Used as  SettingsKit.Card { ... }  or aliased once per page (see below).
// Components that fold take `host`: the page, which must provide
// isCollapsed(key) and toggleSection(key).

QtObject {

    // ---------------------------------------------------------------
    // Fold state, remembered between sessions in state/<file>
    // ---------------------------------------------------------------
    component FoldState: Item {
        id: fs
        property string file: ""
        property var collapsed: ({})
        visible: false
        width: 0; height: 0

        function isCollapsed(k) { return collapsed[k] === true }
        function toggle(k) {
            const o = Object.assign({}, collapsed)
            if (o[k]) delete o[k]; else o[k] = true
            collapsed = o
            saveTimer.restart()
        }

        FileView {
            id: ff
            path: Quickshell.env("HOME") + "/.config/quickshell/state/" + fs.file
            blockLoading: true
            printErrors: false
            onLoaded: {
                try {
                    const j = JSON.parse(ff.text())
                    fs.collapsed = (j && typeof j === "object") ? j : ({})
                } catch (error) {}
            }
        }
        Timer {
            id: saveTimer
            interval: 300
            onTriggered: { try { ff.setText(JSON.stringify(fs.collapsed)) } catch (error) {} }
        }
    }

    // ---------------------------------------------------------------
    // Page scaffold: Flickable + scrollbar + title row + content column
    //   title         : page title
    //   titleContent  : extra items on the right of the title (e.g. RESET ALL)
    //   showScrollBar : false hides the bar (KeybindsPage had it hidden)
    // ---------------------------------------------------------------
    component PageScroll: Flickable {
        id: ps
        property string title: ""
        property real sideMargin: 20
        property real marginLeft: 0
        property real marginTop: 0
        property real marginBottom: 0
        property bool showScrollBar: true
        default property alias contentData: content.data
        property alias titleContent: titleRow.data
        property alias contentSpacing: content.spacing

        anchors.fill: parent
        anchors.leftMargin: marginLeft
        anchors.rightMargin: 0
        anchors.topMargin: marginTop
        anchors.bottomMargin: marginBottom
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            visible: ps.showScrollBar
            implicitWidth: 10
            leftPadding: 2
            rightPadding: 4
            topPadding: 35
            bottomPadding: 8
            background: Rectangle { color: "transparent" }
            contentItem: Rectangle {
                implicitWidth: 4
                radius: width / 2
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            }
        }

        Column {
            id: content
            x: ps.sideMargin
            width: ps.width - ps.sideMargin * 2
            spacing: 8

            Item {
                id: titleRow
                width: parent.width; height: 26
                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: ps.title; color: Theme.text
                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeTitle; font.letterSpacing: 3
                }
            }
            Item { width: 1; height: 1 }
        }
    }

    // ---------------------------------------------------------------
    // Text pieces
    // ---------------------------------------------------------------
    component SectionTitle: Text {
        color: Theme.text
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSection; font.bold: true; font.letterSpacing: 2
    }
    component GroupLabel: Text {
        color: Theme.accent2
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeGroup; font.bold: true; font.letterSpacing: 1
    }
    component Note: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.textDim
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall
    }
    component Divider: Rectangle {
        width: parent.width; height: 1
        color: Theme.border
        opacity: 0.5
    }

    // ---------------------------------------------------------------
    // Folding
    // ---------------------------------------------------------------

    // Card. Slides shut / open when its SectionHeader folds it.
    component Card: Rectangle {
        id: card
        readonly property bool isCard: true
        property bool open: true            // set by SectionHeader
        property bool animated: false       // off at startup so folded cards don't animate on load
        property bool toggling: false       // height animates only while folding, not on content changes
        default property alias contentData: cardColumn.data
        width: parent.width
        height: open ? cardColumn.implicitHeight + 20 : 0
        visible: height > 0.5
        opacity: open ? 1 : 0
        clip: true
        radius: Theme.radius
        color: "#00000000"
        border.width: 1
        border.color: Theme.border

        onTogglingChanged: if (toggling) toggleTimer.restart()
        Timer { id: toggleTimer; interval: 250; onTriggered: card.toggling = false }

        Behavior on height  { enabled: card.animated && card.toggling; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: card.animated; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Component.onCompleted: Qt.callLater(function () { card.animated = true })

        Column {
            id: cardColumn
            x: 10; y: 10
            width: parent.width - 20
            spacing: 8
        }
    }

    // Slide-and-fade container for any group inside a Card (sub-folds).
    // Usage: FoldBody { open: !page.isCollapsed("key"); ...children... }
    component FoldBody: Item {
        id: fb
        property bool open: true
        property bool animated: false
        property real spacing: 8
        default property alias contentData: fbColumn.data
        width: parent.width
        height: open ? fbColumn.implicitHeight : 0
        visible: height > 0.5
        opacity: open ? 1 : 0
        clip: true
        Behavior on height  { enabled: fb.animated; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: fb.animated; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Component.onCompleted: Qt.callLater(function () { fb.animated = true })

        Column { id: fbColumn; width: parent.width; spacing: fb.spacing }
    }

    // Section title + chevron. Folds the Card(s) next to it.
    component SectionHeader: Item {
        id: sh
        property var host
        property string title: ""
        property string key: ""
        property string actionLabel: ""     // optional button (e.g. RESET) under the title while open
        property bool small: false          // smaller title row, for sub-sections
        readonly property int rowH: small ? 20 : 24
        readonly property bool folded: host.isCollapsed(key)
        readonly property bool showAction: actionLabel !== "" && !folded
        signal action()
        width: parent.width
        height: rowH + (showAction ? 28 : 0)

        function apply() {
            for (const c of parent.children)
                if (c !== sh && c.isCard === true) { c.toggling = false; c.toggling = true; c.open = !folded }
        }
        onFoldedChanged: apply()
        Component.onCompleted: apply()

        SectionTitle {
            x: 0
            y: (sh.rowH - height) / 2
            text: sh.title
            font.pixelSize: sh.small ? Theme.textSizeGroup : Theme.textSizeSection
        }
        // covers only the top row, so it never sits under the action button
        MouseArea {
            id: hdrMouse
            x: 0; y: 0
            width: parent.width; height: sh.rowH
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sh.host.toggleSection(sh.key)
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: (sh.rowH - implicitHeight) / 2
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody
            color: hdrMouse.containsMouse ? Theme.accent : Theme.textDim
            rotation: sh.folded ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        SmallButton {
            visible: sh.showAction
            x: 0; y: sh.rowH + 4
            width: 80; height: 22
            label: sh.actionLabel
            onClicked: sh.action()
        }
    }

    // Header + its cards with the standard spacing:
    //   Section { host: page; title: "MODULES"; key: "modules"; Card { ... } }
    component Section: Column {
        id: sec
        property var host
        property string title: ""
        property string key: ""
        property string actionLabel: ""
        property bool small: false
        signal action()
        width: parent.width
        spacing: 6
        topPadding: 2

        SectionHeader { host: sec.host; title: sec.title; key: sec.key; actionLabel: sec.actionLabel; small: sec.small; onAction: sec.action() }
    }

    // Foldable sub-header inside a Card (pair it with a FoldBody)
    component SubHeader: Item {
        id: sub
        property var host
        property string title: ""
        property string key: ""
        property string actionLabel: ""     // optional button left of the chevron while open
        readonly property bool folded: host.isCollapsed(key)
        signal action()
        width: parent.width
        height: 24

        GroupLabel {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: sub.title
        }
        Text {
            id: subChev
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody
            color: subMouse.containsMouse ? Theme.accent : Theme.textDim
            rotation: sub.folded ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        MouseArea {
            id: subMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sub.host.toggleSection(sub.key)
        }
        // after the MouseArea so it receives its own clicks
        SmallButton {
            visible: sub.actionLabel !== "" && !sub.folded
            anchors.right: subChev.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 70; height: 22
            label: sub.actionLabel
            onClicked: sub.action()
        }
    }

    // ---------------------------------------------------------------
    // Controls
    // ---------------------------------------------------------------

    // Grid of N equal columns. Controls inside take one cell.
    component Cols: Grid {
        property int cols: 2
        readonly property real cellWidth: Math.floor((width - (cols - 1) * columnSpacing) / cols)
        width: parent.width
        columns: cols
        columnSpacing: 12
        rowSpacing: 6
    }

    component SmallButton: Rectangle {
        id: sb
        property string label: ""
        property bool current: false
        property bool buttonEnabled: true
        property string labelFont: Theme.fontFamily
        signal clicked()
        height: 26; radius: Theme.radius
        opacity: buttonEnabled ? 1.0 : 0.35
        color: current ? Theme.alpha(Theme.accent, 0.10) : (sbMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: current || sbMouse.containsMouse ? Theme.accent : Theme.border

        Text {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, sb.width - 8)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: sb.label
            color: sb.current ? Theme.accent : Theme.text
            font.family: sb.labelFont; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
        }

        MouseArea {
            id: sbMouse
            anchors.fill: parent; hoverEnabled: true
            enabled: sb.buttonEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.clicked()
        }
    }

    // "● LABEL" on/off button. locked = dimmed and cannot be changed.
    component ToggleRow: Item {
        id: tg
        property string label: ""
        property bool checked: false
        property bool locked: false
        signal toggled(bool v)

        width: parent.cellWidth ?? parent.width
        height: 26
        opacity: enabled ? 1.0 : 0.4

        SmallButton {
            width: tg.width; height: 26
            label: (tg.checked ? "● " : "○ ") + tg.label
            current: tg.checked
            buttonEnabled: !tg.locked
            onClicked: tg.toggled(!tg.checked)
        }
    }

    // Label on top, one button per option side by side
    component BarChoice: Item {
        id: ch
        property string label: ""
        property var options: []
        property string current: ""
        property int maxCols: 4
        property var labels: ({})
        property var disabledOptions: []    // ids shown dimmed and not clickable
        signal picked(string v)

        readonly property int cols: Math.max(1, Math.min(options.length, maxCols))

        width: parent.cellWidth ?? parent.width
        height: lbl.implicitHeight + 3 + flow.implicitHeight
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: lbl
            text: ch.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        Flow {
            id: flow
            y: lbl.implicitHeight + 3
            width: parent.width
            spacing: 6

            Repeater {
                model: ch.options
                delegate: SmallButton {
                    required property string modelData
                    width: Math.floor((ch.width - (ch.cols - 1) * 6) / ch.cols)
                    label: ch.labels[modelData] ?? modelData.toUpperCase()
                    current: modelData === ch.current
                    buttonEnabled: ch.enabled && ch.disabledOptions.indexOf(modelData) < 0
                    onClicked: ch.picked(modelData)
                }
            }
        }
    }

    // Label on top, one button that shows the current option; click = next
    component CycleChoice: Item {
        id: cy
        property string label: ""
        property var options: []
        property string current: ""
        property var labels: ({})
        property string valueFont: Theme.fontFamily
        signal picked(string v)

        width: parent.cellWidth ?? parent.width
        height: cyLabel.implicitHeight + 3 + 26
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: cyLabel
            text: cy.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        SmallButton {
            y: cyLabel.implicitHeight + 3
            width: cy.width
            labelFont: cy.valueFont
            label: (cy.labels[cy.current] ?? cy.current.toUpperCase()) + "  ›"
            buttonEnabled: cy.enabled
            onClicked: {
                const i = cy.options.indexOf(cy.current)
                cy.picked(cy.options[(i + 1) % cy.options.length])
            }
        }
    }

    component InputField: TextField {
        id: fld
        height: 28
        placeholderTextColor: Theme.textDim
        color: Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.textSizeGroup
        font.bold: true
        font.letterSpacing: 1
        selectByMouse: true
        background: Rectangle {
            radius: Theme.radius
            color: "#00000000"
            border.width: 1
            border.color: fld.activeFocus ? Theme.accent : Theme.border
        }
    }
}