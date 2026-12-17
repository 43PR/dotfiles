import QtQuick
import QtQuick.Effects

// Text with a colour effect. For now one effect: "gradientV"
// (colorA at the top fading to colorB at the bottom).
//
//   GradientText {
//       text: "moon Knight"
//       colorA: "#ffffff"
//       colorB: "#4a4a4a"
//       font.pixelSize: 48
//   }
Item {
    id: root

    // ---- content ----
    property string text: ""
    property alias font: label.font
    property alias horizontalAlignment: label.horizontalAlignment
    property alias lineHeight: label.lineHeight
    property alias elide: label.elide
    property alias wrapMode: label.wrapMode
    property alias maximumLineCount: label.maximumLineCount

    // ---- effect ----
    property string effect: "gradientV"      // only one for now
    property color colorA: "#ffffff"         // top
    property color colorB: "#4a4a4a"         // bottom

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    // The text acts as a mask only: it is never drawn directly.
    Item {
        id: maskItem
        anchors.fill: parent
        layer.enabled: true
        visible: false

        Text {
            id: label
            anchors.fill: parent
            text: root.text
            color: "white"                   // mask only needs the alpha
            renderType: Text.QtRendering
        }
    }

    // The colour that shows through the text. Hidden, used as the effect source.
    Rectangle {
        id: fill
        anchors.fill: parent
        visible: false
        layer.enabled: true

        // To add another effect later, switch on root.effect here
        // (e.g. "gradientH" -> orientation: Gradient.Horizontal).
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.colorA }
            GradientStop { position: 1.0; color: root.colorB }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: fill
        maskEnabled: true
        maskSource: maskItem
        autoPaddingEnabled: false
    }
}