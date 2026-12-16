import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    property bool fullscreenActive: false
    readonly property bool active: Theme.trailEnabled
                                   && !(Theme.trailHideFullscreen && fullscreenActive)
    property var points: []          // { x, y, t } in global layout coordinates
    signal repaint()

    // ---- tuning ----
    readonly property int frameMs: 33          // 33 = 30 fps, 16 = 60 fps
    readonly property real movingSleep: 0.03   // poll interval while the cursor moves (s)
    readonly property real idleSleep: 0.12     // poll interval once it has stopped (s)

    function css(a, t) {
        let c
        if (Theme.trailColorMode === "rainbow") c = Qt.hsla(((t / 8) % 360) / 360, 1, 0.6, 1)
        else if (Theme.trailColorMode === "accent2") c = Theme.accent2
        else if (Theme.trailColorMode === "custom") c = Qt.color(Theme.trailColorHex)
        else c = Theme.accentSolid
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + ","
                       + Math.round(c.b * 255) + "," + (a * Theme.trailOpacity) + ")"
    }

    function onCursor(line) {
        const m = line.match(/(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)/)
        if (!m) return
        points.push({ x: Number(m[1]), y: Number(m[2]), t: Date.now() })
        if (!frame.running) frame.start()
    }

    onActiveChanged: if (!active) { points = []; frame.stop() }

    // ---- fullscreen detection (active workspace has a fullscreen window) ----
    Process {
        id: fsCheck
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.fullscreenActive = JSON.parse(text).hasfullscreen === true }
                catch (error) {}
            }
        }
    }
    Timer {
        id: fsDebounce
        interval: 50
        onTriggered: if (!fsCheck.running) fsCheck.running = true
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name
            if (n === "fullscreen" || n === "workspace" || n === "workspacev2"
                    || n === "activewindow" || n === "closewindow" || n === "focusedmon")
                fsDebounce.restart()
        }
    }
    Component.onCompleted: fsDebounce.restart()

    // Only prints when the position changed, and polls slowly while the cursor is still.
    Process {
        running: root.active
        command: ["sh", "-c",
            "prev=; n=0; while :; do "
            + "p=$(hyprctl cursorpos 2>/dev/null); "
            + "if [ \"$p\" != \"$prev\" ]; then prev=$p; n=0; echo \"$p\"; else n=$((n+1)); fi; "
            + "if [ $n -gt 5 ]; then sleep " + root.idleSleep + "; else sleep " + root.movingSleep + "; fi; "
            + "done"]
        stdout: SplitParser {
            onRead: data => root.onCursor(data)
        }
    }

    Timer {
        id: frame
        interval: root.frameMs
        repeat: true
        onTriggered: {
            const life = Theme.trailLength * 1000
            const now = Date.now()
            while (root.points.length > 0 && now - root.points[0].t > life)
                root.points.shift()
            root.repaint()
            if (root.points.length === 0) stop()
        }
    }

    Variants {
        model: root.active ? Quickshell.screens : []

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "cursortrail"
            color: "transparent"
            mask: Region {}          // empty input region = clicks pass through

            Canvas {
                id: cv
                anchors.fill: parent
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Threaded      // paint off the main thread
                property bool drawn: false           // true while this screen shows trail pixels

                Connections {
                    target: root
                    function onRepaint() { cv.requestPaint() }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    const pts = root.points
                    const n = pts.length
                    const ox = win.screen.x, oy = win.screen.y

                    // Skip screens the trail isn't on (clear once when it leaves).
                    let here = false
                    for (let i = 0; i < n; i++) {
                        const p = pts[i]
                        if (p.x >= ox && p.x < ox + width && p.y >= oy && p.y < oy + height) { here = true; break }
                    }
                    if (!here && !cv.drawn) return

                    ctx.clearRect(0, 0, width, height)
                    cv.drawn = here
                    if (!here || n < 2) return

                    const now = Date.now()
                    const life = Theme.trailLength * 1000
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"

                    for (let i = 1; i < n; i++) {
                        const a = pts[i - 1], b = pts[i]
                        const k = 1 - (now - b.t) / life          // 1 = new, 0 = faded
                        if (k <= 0) continue
                        if (Math.abs(b.x - a.x) + Math.abs(b.y - a.y) > 400) continue  // monitor jump
                        ctx.strokeStyle = root.css(k * 0.9, b.t)
                        ctx.lineWidth = Math.max(0.5, Theme.trailWidth * k)
                        ctx.beginPath()
                        ctx.moveTo(a.x - ox, a.y - oy)
                        ctx.lineTo(b.x - ox, b.y - oy)
                        ctx.stroke()
                    }

                    // bright head
                    const h = pts[n - 1]
                    ctx.fillStyle = root.css(1, h.t)
                    ctx.beginPath()
                    ctx.arc(h.x - ox, h.y - oy, Theme.trailWidth * 0.6, 0, Math.PI * 2)
                    ctx.fill()
                }
            }
        }
    }
}