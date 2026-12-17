import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

ShellRoot {
    id: root

    // ---- Settings (read from the picker's settings.json) ------------------
    readonly property var defs: ({
        reactSensitivity: 1.0, reactSmoothing: 0.8,
        glowAmount: 0.2, shakeAmount: 0, bloomAmount: 0, pulseAmount: 0.4, dimAmount: 0.05,
        transitionDuration: 1
    })
    property var cfg: ({})
    function val(k) { return typeof cfg[k] === "number" ? cfg[k] : defs[k] }

    readonly property real sens: val("reactSensitivity")
    readonly property real smoothing: val("reactSmoothing")
    readonly property real glowAmt: val("glowAmount")
    readonly property real shakeAmt: val("shakeAmount")
    readonly property real bloomAmt: val("bloomAmount")
    readonly property real pulseAmt: val("pulseAmount")
    readonly property real dimAmt: val("dimAmount")

    readonly property int fill: {
        switch (cfg.resize) {
        case "fit":     return Image.PreserveAspectFit
        case "stretch": return Image.Stretch
        case "center":  return Image.Pad
        default:        return Image.PreserveAspectCrop
        }
    }

    FileView {
        path: Quickshell.shellPath("settings.json")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.cfg = JSON.parse(text()) } catch (e) {} }
    }

    // ---- Which wallpaper is shown -----------------------------------------
    property string wallpaper: ""
    property string pending: ""
    property real overlay: 0          // 0 = hidden (awww / mpvpaper visible), 1 = our layer
    function isVideo(p) { return /\.(mp4|mkv|webm|mov)$/i.test(p) }

    function requestWallpaper(p) {
        if (p === "" || p === pending) return
        pending = p
        if (wallpaper === "") {            // first load: show immediately
            wallpaper = p
            overlay = isVideo(p) ? 0 : 1
            return
        }
        overlay = 0                        // reveal awww's transition underneath
        swapTimer.interval = val("transitionDuration") * 1000 + 150
        swapTimer.restart()
    }
    Timer {
        id: swapTimer
        onTriggered: {
            root.wallpaper = root.pending
            root.overlay = root.isVideo(root.pending) ? 0 : 1
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/43pr/last-wallpaper"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.requestWallpaper(text().trim())
    }

    // ---- Audio (cava) -------------------------------------------------------
    property real bass: 0
    property real mid: 0
    property real treble: 0
    property real level: 0
    property real jx: 0               // random shake direction, refreshed every frame
    property real jy: 0

    function follow(cur, target) {
        // fast attack, slow release
        return target > cur ? cur + (target - cur) * 0.7
                            : cur * (0.75 + 0.22 * smoothing)
    }
    function feed(line) {
        var p = line.split(";").filter(s => s !== "").map(Number)
        if (p.length < 4) return
        function avg(a, b) {
            var s = 0
            for (var i = a; i < b; i++) s += p[i]
            return s / Math.max(1, b - a) / 1000
        }
        var n = p.length
        var c1 = Math.max(1, Math.round(n * 0.2)), c2 = Math.round(n * 0.6)
        var b = Math.min(1, avg(0, c1) * sens)
        var m = Math.min(1, avg(c1, c2) * sens)
        var t = Math.min(1, avg(c2, n) * sens)
        bass = follow(bass, b)
        mid = follow(mid, m)
        treble = follow(treble, t)
        level = follow(level, Math.min(1, (b + m + t) / 3 * 1.6))
    }

    Process {
        id: cava
        running: true
        command: ["bash", "-c", 'printf "%s\\n" "$1" > "$2"; exec cava -p "$2"', "_",
            ["[general]", "bars = 16", "framerate = 60",
             "[input]", "method = pipewire", "source = auto",
             "[output]", "method = raw", "raw_target = /dev/stdout",
             "data_format = ascii", "ascii_max_range = 1000",
             "bar_delimiter = 59", "frame_delimiter = 10"].join("\n"),
            "/tmp/quickshell-reactive-cava.conf"]
        stdout: SplitParser { onRead: data => root.feed(data) }
        onExited: restartTimer.start()
    }
    Timer { id: restartTimer; interval: 2000; onTriggered: cava.running = true }

    FrameAnimation {
        running: root.shakeAmt > 0 && root.overlay > 0
        onTriggered: { root.jx = Math.random() * 2 - 1; root.jy = Math.random() * 2 - 1 }
    }

    // ---- One layer window per screen ----------------------------------------
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background      // above awww (mapped later), below all widgets
            WlrLayershell.namespace: "wallpaper-reactive"
            color: "transparent"
            mask: Region {}                                // clicks pass through
            visible: root.overlay > 0.001 || stage.opacity > 0.001

            Item {
                id: stage
                anchors.fill: parent
                opacity: root.overlay
                Behavior on opacity { NumberAnimation { duration: 300 } }

                readonly property real k: win.height / 1080
                readonly property real kick: Math.pow(root.bass, 1.6)   // only strong hits shake

                transformOrigin: Item.Center
                // PULSE (+ a small constant zoom so SHAKE never reveals the edges)
                scale: (1 + root.shakeAmt * 0.03) + root.pulseAmt * root.bass * 0.06
                // SHAKE
                transform: Translate {
                    x: root.jx * root.shakeAmt * stage.kick * 20 * stage.k
                    y: root.jy * root.shakeAmt * stage.kick * 20 * stage.k
                }

                AnimatedImage {
                    id: src
                    anchors.fill: parent
                    visible: false
                    asynchronous: true
                    cache: false
                    playing: true
                    fillMode: root.fill
                    source: root.wallpaper !== "" && !root.isVideo(root.wallpaper)
                            ? "file://" + root.wallpaper : ""
                }

                // Base image + GLOW (brightness / saturation / contrast breathing with the music)
                MultiEffect {
                    anchors.fill: src
                    source: src
                    brightness: root.glowAmt * root.mid * 0.35 - root.dimAmt * root.bass * 0.45
                    saturation: root.glowAmt * root.level * 0.6
                    contrast: root.glowAmt * root.level * 0.15 + root.dimAmt * root.bass * 0.3
                }

                // BLOOM (soft blurred bright copy faded in on bass / treble hits).
                // Static brightness + layer.enabled so the blur is cached and only opacity changes.
                MultiEffect {
                    anchors.fill: src
                    source: src
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: 1.0
                    brightness: 0.3
                    saturation: 0.2
                    layer.enabled: true
                    opacity: root.bloomAmt * Math.min(1, Math.max(root.bass, root.treble) * 1.3) * 0.9
                }
            }
        }
    }
}