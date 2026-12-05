pragma Singleton
import QtQuick
import Quickshell

// Shared state between the per-edge Bar instances (see Bar.qml).
Singleton {
    id: bus
    property bool visible: true
    property bool dragging: false
    property string hoverEdge: ""
    property var bars: ({})            // "edge:screenName" -> bar window
    property bool batTest: false
    property int batTestPct: 60
    property bool batTestCharging: false
    function startDrag() { endTimer.stop(); hoverEdge = ""; dragging = true; }
    function endDrag() { hoverEdge = ""; endTimer.restart(); }
    // keep empty edges alive briefly after a drop so no window is destroyed mid-event
    Timer { id: endTimer; interval: 600; onTriggered: bus.dragging = false }
    Timer { interval: 15000; running: bus.dragging; onTriggered: bus.dragging = false }   // safety net
}
