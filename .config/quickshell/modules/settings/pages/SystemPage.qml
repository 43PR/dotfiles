import qs.modules.osd
import qs.components
import qs.services
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io

Item {
    id: page

    // ── Config ────────────────────────────────────────────────
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property int hardwareLabelSize: Theme.textSizeGroup
    readonly property int hardwareTextSize: Theme.textSizeGroup
    readonly property int sideMargin: 20
    property real marginLeft: 0
    property real marginRight: 10
    property real marginTop: 0
    property real marginBottom: 0
    signal searchFocusReleased()
    signal closeRequested()

    // ── Paths ─────────────────────────────────────────────────
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string imgDir: homeDir + "/.config/quickshell/assets/imgs"
    readonly property string defaultAvatar: imgDir + "/pfp3.png"
    readonly property string customAvatar: imgDir + "/pfp_custom"
    readonly property string secondaryAvatar: imgDir + "/pfp.gif"

    // ── Avatar opacity (scroll over the picture to change, saved to disk) ──
    readonly property string stateDir: homeDir + "/.config/quickshell/state"
    property real avatarOpacity: 0.7

    function setAvatarOpacity(v) {
        const n = Math.round(Math.max(0.1, Math.min(1, v)) * 100) / 100
        if (n === avatarOpacity) return
        avatarOpacity = n
        pfpSaveTimer.restart()
    }

    FileView {
        id: pfpState
        path: page.stateDir + "/pfp.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (typeof j.opacity === "number")
                    page.avatarOpacity = Math.max(0.1, Math.min(1, j.opacity))
            } catch (e) {}
        }
    }
    Timer {
        id: pfpSaveTimer
        interval: 400
        onTriggered: pfpState.setText(JSON.stringify({ opacity: page.avatarOpacity }))
    } 

    // ── State ─────────────────────────────────────────────────
    // CPU / GPU / memory / network / temperatures come from the shared
    // SystemStats singleton. The bar reads the same one, so both always agree.
    property string os: "..."
    property string wm: "Hyprland"
    property string uptime: "..."

    readonly property string memoryText: SystemStats.memTotalKb > 0
        ? formatMemory(SystemStats.memUsedKb) + " / " + formatMemory(SystemStats.memTotalKb)
        : "Loading..."

    // Network graph scale: peak of the visible history (at least 100 KB/s)
    function netScaleOf(down, up) {
        var peak = 0
        for (var i = 0; i < down.length; i++) if (down[i] > peak) peak = down[i]
        for (var j = 0; j < up.length; j++) if (up[j] > peak) peak = up[j]
        return Math.max(100 * 1024, peak * 1.15)
    }
    readonly property real netScale: netScaleOf(SystemStats.netDownHistory, SystemStats.netUpHistory)

    // ── Helpers ───────────────────────────────────────────────
    function formatMemory(kb) {
        var gb = kb / 1024 / 1024
        return gb >= 1 ? gb.toFixed(1) + " GiB" : Math.round(kb / 1024) + " MiB"
    }

    function formatRate(b) {
        if (b >= 1073741824) return (b / 1073741824).toFixed(2) + " GB/s"
        if (b >= 1048576)    return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024)       return Math.round(b / 1024) + " KB/s"
        return Math.round(b) + " B/s"
    }

    function formatBytes(b) {
        if (b >= 1099511627776) return (b / 1099511627776).toFixed(2) + " TiB"
        if (b >= 1073741824)    return (b / 1073741824).toFixed(1) + " GiB"
        if (b >= 1048576)       return (b / 1048576).toFixed(0) + " MiB"
        return Math.round(b / 1024) + " KiB"
    }

    function formatUptime(text) {
        var s = Math.floor(parseFloat(text))
        if (isNaN(s)) return "—"
        var d = Math.floor(s / 86400)
        var h = Math.floor(s % 86400 / 3600)
        var m = Math.floor(s % 3600 / 60)
        return (d ? d + "d " : "") + (h || d ? h + "h " : "") + m + "m"
    }

    function tempText(t) { return t >= 0 ? t + "°C" : "—" }

    // Thin line with a soft fade toward the baseline and a live point.
    // The graph scrolls in from the right edge.
    function drawGraph(ctx, hist) {
        var w = ctx.canvas.width
        var h = ctx.canvas.height
        ctx.clearRect(0, 0, w, h)

        // baseline hairline
        ctx.globalAlpha = 0.5
        ctx.strokeStyle = Theme.border
        ctx.lineWidth = 1
        ctx.beginPath()
        ctx.moveTo(0, h - 0.5)
        ctx.lineTo(w, h - 0.5)
        ctx.stroke()
        ctx.globalAlpha = 1

        // No samples yet -> flat line at 0, so the graph is never empty
        var n = hist.length
        if (n === 0) { hist = [0]; n = 1 }

        var a = Theme.accent
        var baseY = h - 1
        var span = h - 6
        // Horizontal zoom: the samples always stretch across the full width,
        // so the graph is complete from the first seconds instead of
        // slowly scrolling in from the right.
        var step = n > 1 ? w / (n - 1) : 0

        // Zoom: fit the vertical range to the visible data (min..max) instead
        // of a fixed 0..100, with a minimum window of 10 points and 15% padding
        var lo = hist[0], hi = hist[0]
        for (var q = 1; q < n; q++) {
            if (hist[q] < lo) lo = hist[q]
            if (hist[q] > hi) hi = hist[q]
        }
        if (hi - lo < 10) {
            var mid = (hi + lo) / 2
            lo = mid - 5
            hi = mid + 5
        }
        var pad = (hi - lo) * 0.15
        lo = Math.max(0, lo - pad)
        hi = Math.min(100, hi + pad)
        var range = Math.max(1, hi - lo)

        var xs = [], ys = []
        for (var i = 0; i < n; i++) {
            xs.push(i * step)
            ys.push(baseY - Math.max(0, Math.min(1, (hist[i] - lo) / range)) * span)
        }

        // Single sample -> flat line across the full width
        if (n === 1) {
            xs = [0, w]
            ys = [ys[0], ys[0]]
            n = 2
        }

        // soft fill
        var g = ctx.createLinearGradient(0, baseY, 0, baseY - span)
        g.addColorStop(0, Qt.rgba(a.r, a.g, a.b, 0.0))
        g.addColorStop(1, Qt.rgba(a.r, a.g, a.b, 0.20))
        ctx.beginPath()
        ctx.moveTo(xs[0], baseY)
        for (var j = 0; j < n; j++) ctx.lineTo(xs[j], ys[j])
        ctx.lineTo(xs[n - 1], baseY)
        ctx.closePath()
        ctx.fillStyle = g
        ctx.fill()

        // line
        ctx.beginPath()
        for (var k = 0; k < n; k++) {
            if (k) ctx.lineTo(xs[k], ys[k])
            else ctx.moveTo(xs[k], ys[k])
        }
        ctx.strokeStyle = a
        ctx.lineWidth = 1.5
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.stroke()

        // live point
        ctx.beginPath()
        ctx.arc(xs[n - 1], ys[n - 1], 2.5, 0, Math.PI * 2)
        ctx.fillStyle = a
        ctx.fill()
    }

    // One series for the mirrored network graph.
    // dir = -1 grows upward from baseY, +1 grows downward.
    function drawSeries(ctx, hist, maxV, baseY, span, dir, alpha) {
        var w = ctx.canvas.width
        var n = hist.length
        if (n === 0) { hist = [0]; n = 1 }

        var a = Theme.accent
        var step = n > 1 ? w / (n - 1) : 0
        var xs = [], ys = []
        for (var i = 0; i < n; i++) {
            xs.push(i * step)
            ys.push(baseY + dir * Math.min(1, hist[i] / maxV) * span)
        }
        if (n === 1) {
            xs = [0, w]
            ys = [ys[0], ys[0]]
            n = 2
        }

        var g = ctx.createLinearGradient(0, baseY, 0, baseY + dir * span)
        g.addColorStop(0, Qt.rgba(a.r, a.g, a.b, 0.0))
        g.addColorStop(1, Qt.rgba(a.r, a.g, a.b, 0.20 * alpha))
        ctx.beginPath()
        ctx.moveTo(xs[0], baseY)
        for (var j = 0; j < n; j++) ctx.lineTo(xs[j], ys[j])
        ctx.lineTo(xs[n - 1], baseY)
        ctx.closePath()
        ctx.fillStyle = g
        ctx.fill()

        ctx.beginPath()
        for (var k = 0; k < n; k++) {
            if (k) ctx.lineTo(xs[k], ys[k])
            else ctx.moveTo(xs[k], ys[k])
        }
        // same color handling as drawGraph (accent used as-is, alpha via globalAlpha)
        ctx.globalAlpha = alpha
        ctx.strokeStyle = a
        ctx.lineWidth = 1.5
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.stroke()

        ctx.beginPath()
        ctx.arc(xs[n - 1], ys[n - 1], 2.5, 0, Math.PI * 2)
        ctx.fillStyle = a
        ctx.fill()
        ctx.globalAlpha = 1
    }

    // Mirrored graph: download above the center line, upload below it.
    function drawMirror(ctx, down, up, maxV) {
        var w = ctx.canvas.width
        var h = ctx.canvas.height
        ctx.clearRect(0, 0, w, h)

        var mid = Math.round(h / 2)
        ctx.globalAlpha = 0.5
        ctx.strokeStyle = Theme.border
        ctx.lineWidth = 1
        ctx.beginPath()
        ctx.moveTo(0, mid + 0.5)
        ctx.lineTo(w, mid + 0.5)
        ctx.stroke()
        ctx.globalAlpha = 1

        var span = h / 2 - 4
        drawSeries(ctx, down, maxV, mid, span, -1, 1.0)
        drawSeries(ctx, up, maxV, mid, span, 1, 1.0)
    }

    // Hairline frame with accent corner brackets
    function drawFrame(ctx) {
        var w = ctx.canvas.width
        var h = ctx.canvas.height
        var L = 12
        ctx.clearRect(0, 0, w, h)

        ctx.globalAlpha = 0.35
        ctx.strokeStyle = Theme.border
        ctx.lineWidth = 1
        ctx.strokeRect(0.5, 0.5, w - 1, h - 1)

        ctx.globalAlpha = 0.9
        ctx.strokeStyle = Theme.accent
        ctx.lineWidth = 1.5
        ctx.beginPath()
        ctx.moveTo(0.75, L); ctx.lineTo(0.75, 0.75); ctx.lineTo(L, 0.75)
        ctx.moveTo(w - L, 0.75); ctx.lineTo(w - 0.75, 0.75); ctx.lineTo(w - 0.75, L)
        ctx.moveTo(w - 0.75, h - L); ctx.lineTo(w - 0.75, h - 0.75); ctx.lineTo(w - L, h - 0.75)
        ctx.moveTo(L, h - 0.75); ctx.lineTo(0.75, h - 0.75); ctx.lineTo(0.75, h - L)
        ctx.stroke()
        ctx.globalAlpha = 1
    }

    // ── Avatar handling ───────────────────────────────────────
    function hideAvatarTip() {
        tipDelay.stop()
        tipHide.stop()
        avatarTip.shown = false
    }
    function reloadAvatar() {
        // blank first so Qt re-reads the file even if the path is unchanged
        avatar.source = ""
        Qt.callLater(function() { avatar.source = "file://" + customAvatar })
    }

    function pickAvatar() {
        if (!pPicker.running) pPicker.running = true
    }

    function setAvatar(src) {
        if (!src || pCopy.running) return
        pCopy.command = ["sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && cp -f -- \"$1\" \"$2\"",
            "sh", src, page.customAvatar]
        pCopy.running = true
    }

    // first local image in a drag, or "" if there is none
    function imagePathFrom(urls) {
        for (var i = 0; i < urls.length; i++) {
            var u = urls[i].toString()
            if (!u.startsWith("file://")) continue
            var path = u.substring(7)
            try { path = decodeURIComponent(path) } catch (e) {}
            if (/\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(path)) return path
        }
        return ""
    }

    function resetAvatar() {
        pReset.running = true
    }
    // ── Components ────────────────────────────────────────────
    component InfoRow: Column {
        property string icon: ""
        property string label: ""
        property string value: ""
        spacing: 3

        Text {
            text: icon + "  " + label
            color: Theme.textDim
            font.family: page.mono
            font.pixelSize: Theme.textSizeSmall
            font.letterSpacing: 2
        }
        Text {
            text: value
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeGroup
            elide: Text.ElideRight
            width: 500
        }
    }

    // Header layout:  LABEL (left)  ·  info (next to it)  ·  temp / usage (right)
    component HardwareGraph: Column {
        id: block
        property string label: ""
        property string valueText: ""
        property var badges: []
        property var history: []
        property var history2: []        // second series (network upload)
        property real maxValue: 100      // scale for the mirrored graph
        property bool dual: false        // true = mirrored down/up graph
        width: parent.width
        spacing: 10
        onHistoryChanged: graphCanvas.requestPaint()
        onHistory2Changed: graphCanvas.requestPaint()

        Item {
            id: header
            width: parent.width
            height: 24

            Text {
                id: labelText
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: block.label
                color: Theme.textDim
                font.family: page.mono
                font.pixelSize: page.hardwareLabelSize
                font.letterSpacing: 2
            }

            Text {
                id: infoText
                anchors.left: labelText.right
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                // never overlap the usage on the right
                width: Math.max(0, Math.min(implicitWidth,
                    header.width - labelText.implicitWidth - badgeRow.implicitWidth - 40))
                horizontalAlignment: Text.AlignLeft
                text: block.valueText
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: page.hardwareTextSize
                elide: Text.ElideRight
            }

            Row {
                id: badgeRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 20

                Repeater {
                    model: block.badges
                    Text {
                        text: modelData
                        color: Theme.text
                        font.family: page.mono
                        font.pixelSize: Theme.textSizeGroup
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: 60

            // hairline frame + accent corner brackets
            Canvas {
                anchors.fill: parent
                onPaint: page.drawFrame(getContext("2d"))
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }
            Canvas {
                id: graphCanvas
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                onPaint: {
                    if (block.dual) page.drawMirror(getContext("2d"), block.history, block.history2, block.maxValue)
                    else page.drawGraph(getContext("2d"), block.history)
                }
                onWidthChanged: requestPaint()
            }
        }
    }

    // ── Data sources ──────────────────────────────────────────
    // What this page shows is polled by SystemStats, only while the page is visible.
    StatsSubscription {
        active: page.visible
        fast: true      // live graphs: CPU / network every second
        keys: ["cpu", "mem", "gpu", "temp", "net", "info"]
    }

    FileView {
        path: "/etc/os-release"
        onLoaded: {
            var m = text().match(/^PRETTY_NAME="?([^"\n]*)"?/m)
            page.os = m ? m[1] : "Linux"
        }
    }
    FileView {
        id: upInfo
        path: "/proc/uptime"
        onLoaded: page.uptime = page.formatUptime(text())
    }

    // ── Avatar processes ──────────────────────────────────────
    Process {
        id: pPicker
        command: ["sh", "-c",
            "if command -v zenity >/dev/null; then " +
            "  zenity --file-selection --title='Choose a picture' " +
            "    --file-filter='Images | *.png *.jpg *.jpeg *.webp *.gif *.bmp *.svg' 2>/dev/null; " +
            "elif command -v kdialog >/dev/null; then " +
            "  kdialog --getopenfilename \"$HOME\" 'image/*' 2>/dev/null; " +
            "elif command -v yad >/dev/null; then " +
            "  yad --file --title='Choose a picture' 2>/dev/null; " +
            "fi"]
        stdout: StdioCollector {
            onStreamFinished: page.setAvatar(text.trim())
        }
    }
    Process {
        id: pCopy
        onExited: page.reloadAvatar()
    }
    Process {
        id: pReset
        // picture set -> remove it (pfp3); showing pfp3 -> use pfp.gif
        command: ["sh", "-c",
            "if [ -e \"$1\" ]; then rm -f -- \"$1\"; else cp -f -- \"$2\" \"$1\"; fi",
            "sh", page.customAvatar, page.secondaryAvatar]
        onExited: page.reloadAvatar()
    }
    Component.onCompleted: reloadAvatar()

    Timer {
        interval: 10000
        running: page.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: upInfo.reload()
    }
    // ---- shared kit (SettingsKit.qml) ----
    // This page has no foldable sections, so these only answer the calls from Settings.qml.
    function isCollapsed(k) { return false }
    function toggleSection(k) {}

    component PageScroll: SettingsKit.PageScroll {
        marginLeft: page.marginLeft; marginTop: page.marginTop
        marginBottom: page.marginBottom; sideMargin: page.sideMargin
    }
    // ── UI ────────────────────────────────────────────────────
    PageScroll {
        id: flick
        title: "SYSTEM"
        showScrollBar: false
        contentSpacing: 14

        Column {
            width: parent.width
            spacing: 14

            WheelHandler {
                enabled: !avatarHover.hovered
                onWheel: function(event) {
                    var maxY = Math.max(0, flick.contentHeight - flick.height)
                    flick.contentY = Math.max(0, Math.min(maxY, flick.contentY - event.angleDelta.y))
                    event.accepted = true
                }
            }

            Row {
                width: parent.width
                height: 150
                spacing: 24

                Item {
                    id: avatarBox
                    z: 1                 // keeps the tooltip above the info column
                    width: 150
                    height: 150

                    AnimatedImage {
                        id: avatar
                        playing: page.visible                // pause animation while the page is hidden
                        anchors.centerIn: parent
                        width: 140
                        height: 140
                        sourceSize: Qt.size(280, 280)
                        fillMode: Image.PreserveAspectCrop   // fills the circle, any aspect ratio
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        cache: false
                        visible: false                        // drawn through the circular mask below

                        // no custom picture (or unreadable) -> default one
                        onStatusChanged: {
                            var def = "file://" + page.defaultAvatar
                            if (status === Image.Error && source.toString() !== def) {
                                source = def
                            } else if (status === Image.Ready) {
                                // restart the animation after every reload
                                playing = false
                                playing = Qt.binding(() => page.visible)
                            }
                        }
                    }

                    // circle mask
                    Item {
                        id: avatarMask
                        anchors.fill: avatar
                        layer.enabled: true
                        visible: false
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                        }
                    }

                    MultiEffect {
                        anchors.fill: avatar
                        source: avatar
                        maskEnabled: true
                        maskSource: avatarMask
                        opacity: page.avatarOpacity
                    }

                    // The picture is the button: left click = pick, right click = reset
                    MouseArea {
                        id: btnArea
                        anchors.fill: avatar
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton

                        // only the circle is clickable, not the square corners
                        containmentMask: QtObject {
                            function contains(p: point): bool {
                                const r = btnArea.width / 2
                                return Math.hypot(p.x - r, p.y - r) <= r
                            }
                        }

                        onEntered: tipDelay.restart()
                        onExited: page.hideAvatarTip()
                        onClicked: function(mouse) {
                            page.hideAvatarTip()
                            if (mouse.button === Qt.RightButton) page.resetAvatar()
                            else page.pickAvatar()
                        }
                    }

                    // small delay so the tooltip doesn't flash when the mouse just passes by
                    Timer {
                        id: tipDelay
                        interval: 500
                        onTriggered: {
                            avatarTip.anchorPos = avatar.mapToItem(page, avatar.width / 2, 0)
                            avatarTip.shown = true
                            tipHide.restart()
                        }
                    }

                    // autohide after 2 seconds
                    Timer {
                        id: tipHide
                        interval: 2000
                        onTriggered: avatarTip.shown = false
                    }

                    Rectangle {
                        id: avatarTip
                        property bool shown: false
                        property point anchorPos: Qt.point(0, 0)   // top center of the picture
                        parent: page             // outside the scroll area, so it isn't clipped
                        z: 100
                        x: Math.max(0, anchorPos.x - width / 2)
                        y: anchorPos.y + 2       
                        width: tipText.implicitWidth + 20
                        height: tipText.implicitHeight + 14
                        radius: 4
                        color: Theme.bg          // swap for your Theme background color
                        border.width: 0
                        opacity: shown ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        Text {
                            id: tipText
                            anchors.centerIn: parent
                            text: "LMB / Drop: Change pfp\nRMB: Reset / Alt pfp\nScroll: Opacity "
                                + Math.round(page.avatarOpacity * 100) + "%"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.textSizeSmall
                        }
                    }
                    // drag an image from a file manager onto the picture
                    DropArea {
                        id: avatarDrop
                        anchors.fill: parent
                        onEntered: function(drag) {
                            page.hideAvatarTip()
                            console.log("PFP drag entered:", drag.formats, drag.urls)
                        }
                        onDropped: function(drop) {
                            var path = page.imagePathFrom(drop.urls)
                            console.log("PFP dropped:", drop.urls, "->", path)
                            if (!path) return
                            drop.accept(Qt.CopyAction)   // copy, never move the original
                            page.setAvatar(path)
                        }
                    }

                    // ring shown while a valid image is over the picture
                    Rectangle {
                        anchors.fill: avatar
                        radius: width / 2
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accent
                        visible: avatarDrop.containsDrag
                    }

                    // hover state for the picture
                    HoverHandler { id: avatarHover }
                    // scroll over the picture = change its opacity (5% per wheel notch)
                    WheelHandler {
                        enabled: avatarHover.hovered
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(event) {
                            page.hideAvatarTip()
                            page.setAvatarOpacity(page.avatarOpacity + event.angleDelta.y / 120 * 0.05)
                            event.accepted = true
                        }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    InfoRow { icon: "󰣇"; label: "OS"; value: page.os }
                    InfoRow { icon: "󱂬"; label: "WM"; value: page.wm }
                    InfoRow { icon: "󰔛"; label: "UPTIME"; value: page.uptime }
                }
            }
            HardwareGraph {
                label: "CPU"
                valueText: SystemStats.cpuName
                badges: [page.tempText(SystemStats.cpuTemp), Math.round(SystemStats.cpuUsage) + "%"]
                history: SystemStats.cpuHistory
            }
            HardwareGraph {
                label: "GPU"
                valueText: SystemStats.gpuName
                badges: [page.tempText(SystemStats.gpuTemp), SystemStats.gpuHasUsage ? Math.round(SystemStats.gpuUsage) + "%" : "N/A"]
                history: SystemStats.gpuHistory
            }
            HardwareGraph {
                label: "MEMORY"
                valueText: page.memoryText
                badges: [SystemStats.ramSpeed, Math.round(SystemStats.memPercent) + "%"]
                history: SystemStats.memHistory
            }
            HardwareGraph {
                label: "NETWORK"
                valueText: "↓ " + page.formatBytes(SystemStats.netTotalDown) + "   ↑ " + page.formatBytes(SystemStats.netTotalUp)
                badges: ["↓ " + page.formatRate(SystemStats.netDown), "↑ " + page.formatRate(SystemStats.netUp)]
                dual: true
                history: SystemStats.netDownHistory
                history2: SystemStats.netUpHistory
                maxValue: page.netScale
            }
        }
    }
}