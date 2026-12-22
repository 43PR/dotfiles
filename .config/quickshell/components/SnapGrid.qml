import QtQuick

// Guide lines shown while dragging, plus snapping.
// Put it inside the full-screen item, before the draggable card.
// Positions are offsets of the card's centre from the area's centre.
Item {
    id: grid
    anchors.fill: parent

    property bool active: false       // bind to your "dragging" flag
    property int columns: 2           // 2 x 2 = a single centre cross
    property int rows: 2
    property real threshold: 12       // snap distance in px
    property bool snapEdges: true     // false = only the card's centre snaps
    property color color: "white"
    property real lineOpacity: 0.4

    visible: active

    function snapAxis(offset, size, span, divisions) {
        // centre first, so it wins a tie against the edges
        var points = snapEdges ? [0, -size / 2, size / 2] : [0]
        var best = offset, bestDist = Infinity
        for (var i = 1; i < divisions; i++) {
            var line = span * i / divisions - span / 2
            for (var j = 0; j < points.length; j++) {
                var d = Math.abs(offset + points[j] - line)
                if (d <= threshold && d < bestDist) {
                    best = line - points[j]
                    bestDist = d
                }
            }
        }
        return best
    }

    function snap(x, y, w, h) {
        return Qt.point(snapAxis(x, w, width, columns),
                        snapAxis(y, h, height, rows))
    }

    // vertical lines
    Repeater {
        model: Math.max(0, grid.columns - 1)
        Rectangle {
            required property int index
            x: Math.round(grid.width * (index + 1) / grid.columns)
            width: 1
            height: grid.height
            color: grid.color
            opacity: grid.lineOpacity
        }
    }

    // horizontal lines
    Repeater {
        model: Math.max(0, grid.rows - 1)
        Rectangle {
            required property int index
            y: Math.round(grid.height * (index + 1) / grid.rows)
            width: grid.width
            height: 1
            color: grid.color
            opacity: grid.lineOpacity
        }
    }
}