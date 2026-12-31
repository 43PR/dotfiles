import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Synced lyrics card. The playing track comes from playerctl (Spotify desktop, browsers,
// any MPRIS player); the lyrics come from lrclib.net (needs `curl` and network).
// The line shown follows the playing position.
//
//   qs ipc call lyrics toggle      (also: show / hide / pin)
//
// Card:  drag to move, click to hide, right-click opens the Widgets page.
//        Pin button (top right, shown on hover):
//          - "Pin to workspace" off: pinned = click no longer hides the card
//          - "Pin to workspace" on : the card becomes a real window that stays on
//            the workspace it was pinned on (title "lyricsosd")
//
// Look is customised from the Widgets page of the settings window, which edits
//   ~/.config/quickshell/state/lyricsosd-state.json
// (this file watches it, so changes apply live).
//
// Hook-up: add `LyricsOsd {}` to shell.qml next to `VolumeOsd {}`.
Scope {
    id: root

    // ---- look (defaults match the media card; all editable from the Widgets page) ----
    property int cardWidth: 600
    property int cardRadius: 24
    property int bgOpacity: 0
    property int borderOpacity: 0
    property int textSize: 16
    property int bottomGap: 80           // distance from the screen bottom
    property int dimOpacity: 35          // previous / next line brightness

    property int borderWidth: 1
    property bool showTrackInfo: false
    property bool showContext: true      // context lines (previous / next)
    property int nextRows: 1             // following lines shown under the current one
    property int prevRows: 0             // previous lines shown above the current one
    property bool wordSync: true        // estimated word-by-word highlight on the current line
    property bool clickToHide: true
    property bool onTop: false           // false = below windows (desktop style)
    property bool pinToWorkspace: false  // pin button turns the card into a real window

    property string bgColor: "bg"
    property string borderColor: "accent2"
    property string textColor: "text"
    property string dimColor: "textDim"  // track info line
    property bool textCustom: false      // use textHex instead of textColor
    property string textHex: "#ffffff"

    // lyrics font (separate from the global Theme.fontFamily; "" = use the global font)
    property string fontFamily: ""
    readonly property string effectiveFont: fontFamily !== "" ? fontFamily : Theme.fontFamily

    property int animMs: 400             // fade-in length when the line changes (0 = off)
    property int wobble: 40              // letter bounce strength (0 = off)
    property real letterRaise: 0.18      // how far sung letters stay lifted (fraction of text size, 0 = flat)

    // ---- position (drag offset from the default spot: bottom centre) ------------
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

    // ---- pinning ----------------------------------------------------------------
    property bool pinned: false          // card ignores click-to-hide
    property bool previewing: false      // opened by the Widgets page preview
    property bool windowPinned: false    // card lives in a real (floating) window
    property real cardH: 100             // card height, reported by the card (sizes the window)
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
        var x = Math.round(scr.x + scr.width / 2 + offsetX - cardWidth / 2)
        var y = Math.round(scr.y + scr.height - bottomGap - Math.ceil(cardH) + offsetY)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^lyricsosd$" })')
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
        var x = cx - grabX + cardWidth / 2 - (scr.x + scr.width / 2)
        var y = cy - grabY + cardH / 2 - (scr.y + scr.height / 2)
        // card centre relative to screen centre, when offsetY is 0
        var base = scr.height / 2 - bottomGap - cardH / 2
        var s = gridRef.snap(x, y, cardWidth, cardH)
        setPosition(s.x, s.y - base, cardH)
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
            if (previewing) shown = false
        } else if (pinToWorkspace) {
            windowPinned = true
        } else {
            pinned = !pinned
            if (!pinned && previewing) shown = false
        }
    }

    readonly property var colorChoices: ["text", "textDim", "accent", "accent2", "bg", "black", "white"]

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

    // ---- saved settings (written by the Widgets page) ---------------------------
    readonly property var numSpec: ({
        cardWidth:     { min: 200, max: 1400, def: 600 },
        cardRadius:    { min: 0,   max: 80,   def: 24 },
        bgOpacity:     { min: 0,   max: 100,  def: 0 },
        borderOpacity: { min: 0,   max: 100,  def: 0 },
        borderWidth:   { min: 0,   max: 4,    def: 1 },
        textSize:      { min: 8,   max: 48,   def: 16 },
        bottomGap:     { min: 0,   max: 1000, def: 80 },
        dimOpacity:    { min: 0,   max: 100,  def: 35 },
        animMs:        { min: 0,   max: 1000, def: 400 },
        wobble:        { min: 0,   max: 100,  def: 0 },
        nextRows:      { min: 0,   max: 10,   def: 1 },
        prevRows:      { min: 0,   max: 10,   def: 0 },
        tiltStrength:  { min: 0,   max: 70,   def: 0 }
    })
    readonly property var boolKeys: ["showTrackInfo", "showContext", "clickToHide", "pinToWorkspace", "wordSync", "onTop", "textCustom", "tiltFrozen"]
    readonly property var colorKeys: ["bgColor", "borderColor", "textColor", "dimColor"]

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/lyricsosd-state.json"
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
                if (typeof s.fontFamily === "string") root.fontFamily = s.fontFamily
                if (typeof s.textHex === "string" && /^#[0-9a-fA-F]{6}$/.test(s.textHex)) root.textHex = s.textHex
            } catch (e) {
                console.warn("lyricsosd: could not read saved state:", e)
            }
        }
    }

    // ---- dragging -------------------------------------------------------------
    // Keeps at least `keepVisible` px of the card on screen.
    function setPosition(x, y, h) {
        var nx = x, ny = y
        if (winW > 0 && winH > 0) {
            nx = Math.max(keepVisible - winW / 2 - cardWidth / 2,
                          Math.min(winW / 2 - keepVisible + cardWidth / 2, x))
            ny = Math.max(keepVisible - winH + bottomGap,
                          Math.min(bottomGap + h - keepVisible, y))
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

    function resetPos() {
        offsetX = 0; offsetY = 0
        savePosition()
    }

    // Right-click: open the Widgets page of the settings window.
    function openSettings() {
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }

    // ---- player state --------------------------------------------------------
    property bool shown: false
    property string status: "Stopped"
    property string artist: ""
    property string title: ""
    property real length: 0                      // seconds (0 = unknown)
    property real position: 0                    // seconds, interpolated between polls
    property real polledPos: 0
    property real polledAt: 0
    readonly property bool playing: status === "Playing"
    readonly property bool noLyrics: lyricsState === "none" || lyricsState === "error"  // hides the card

    onShownChanged: {
        if (!shown) { pinned = false; windowPinned = false; dragging = false; previewing = false }
        else if (lyricsState === "error") lyricsKey = ""     // retry on the next poll
    }

    // ---- lyrics (synced, from lrclib.net) ----------------------------------------
    // Needs `curl` and a network connection. Looked up by title + artist; results are
    // cached in memory until the shell restarts.
    property var lines: []                       // [{ t: seconds, text }]
    property string lyricsKey: ""                // track the lines / state below belong to
    property string lyricsState: "idle"          // idle | loading | found | none | error
    property var cache: ({})
    property bool needStart: false               // a search is waiting for the previous one to end
    property int nextStep: 0                     // 0 = title + artist, 1 = free-text query

    readonly property string currentText:
        lyricsState === "found"   ? (idx >= 0 ? lineAt(idx) : "♪")
      : lyricsState === "loading" ? "Loading lyrics…"
      : lyricsState === "none"    ? "No synced lyrics found"
      : lyricsState === "error"   ? "Couldn't reach lrclib.net"
      : "♪"

    // "[mm:ss.xx] text" rows -> sorted [{ t, text }]; handles several stamps per row.
    function parseLrc(text) {
        var out = []
        text.split("\n").forEach(function (l) {
            var re = /\[(\d+):(\d+(?:\.\d+)?)\]/g, m, ts = []
            while ((m = re.exec(l)) !== null) ts.push(parseInt(m[1]) * 60 + parseFloat(m[2]))
            if (ts.length === 0) return
            var t = l.replace(/\[\d+:\d+(?:\.\d+)?\]/g, "").trim()
            ts.forEach(function (x) { out.push({ t: x, text: t === "" ? "♪" : t }) })
        })
        out.sort(function (p, q) { return p.t - q.t })
        return out
    }

    // index of the last line whose time has passed (-1 = before the first line)
    readonly property int idx: {
        var r = -1
        for (var i = 0; i < lines.length; i++) {
            if (lines[i].t <= position) r = i
            else break
        }
        return r
    }

    function lineAt(i) { return i >= 0 && i < lines.length ? lines[i].text : "" }

    // ---- word-by-word (estimated: lrclib has no per-word timestamps) ----------------
    // The line's sung time is its gap to the next line, capped by its length so long
    // instrumental gaps don't stretch the words. Words share that time by length.
    readonly property real lineStart: idx >= 0 ? lines[idx].t : 0
    readonly property real lineSpan: {
        if (idx < 0) return 0
        var chars = lines[idx].text.length
        var gap = idx + 1 < lines.length ? lines[idx + 1].t - lines[idx].t : 5
        return Math.max(0.3, Math.min(gap, 0.5 + chars * 0.08))
    }

    function mixColor(a, b, f) {
        return Qt.rgba(a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f, a.a + (b.a - a.a) * f)
    }

    readonly property color wordOn: textCustom ? textHex : themeColor(textColor)
    readonly property color wordOff: Qt.rgba(wordOn.r, wordOn.g, wordOn.b, wordOn.a * dimOpacity / 100)
    // Words are kept for wrapping; each carries its first letter's index in the line
    // (start), its length (n) and the line's total letter count.
    readonly property var wordSpans: {
        if (idx < 0 || lyricsState !== "found") return []
        var words = lines[idx].text.split(/\s+/).filter(function (w) { return w !== "" })
        var total = 0
        words.forEach(function (w) { total += w.length + 1 })
        var acc = 0
        return words.map(function (w, i) {
            var s = acc
            acc += w.length + 1
            return { w: w, i: i, start: s, n: w.length, total: total }
        })
    }
    readonly property bool wordMode: wordSync && lyricsState === "found" && wordSpans.length > 0

    // "Song (Remastered 2011)" -> "Song", "Song - Live" -> "Song", "Song feat. X" -> "Song"
    function cleanTitle(t) {
        var c = t.replace(/\s*[\(\[][^\)\]]*[\)\]]/g, "")
                 .replace(/\s+-\s+(\d{4}\s+)?(remaster|remastered|live|mono|stereo|single|radio|version|edit|remix).*$/i, "")
                 .replace(/\s*(feat\.?|ft\.?)\s.*$/i, "")
                 .trim()
        return c !== "" ? c : t
    }
    function firstArtist(a) { return a.split(/[;,]/)[0].trim() }

    function fetchLyrics(k) {
        lyricsKey = k
        lines = []
        if (cache[k] !== undefined) {
            lines = cache[k]
            lyricsState = lines.length > 0 ? "found" : "none"
            return
        }
        lyricsState = "loading"
        nextStep = 0
        needStart = true
    }

    function startSearch(step) {
        var args = ["sh", "-c",
                    "printf '%s\\n%s\\n%s\\n' \"$1\" \"$2\" \"$3\"; shift 3; exec curl \"$@\"",
                    "sh", lyricsKey, String(step), String(length),
                    "-sG", "--max-time", "8", "-A", "quickshell-lyrics/1.0",
                    "https://lrclib.net/api/search"]
        if (step === 0)
            args.push("--data-urlencode", "track_name=" + cleanTitle(title),
                      "--data-urlencode", "artist_name=" + firstArtist(artist))
        else
            args.push("--data-urlencode", "q=" + cleanTitle(title) + " " + artist)
        search.command = args
        search.running = true
    }

    // Best synced match from a search result list. Returns the parsed lines, [] for
    // "no match", or undefined when the answer isn't a result list (network error).
    function pickLyrics(body, len) {
        var arr
        try { arr = JSON.parse(body) } catch (e) { return undefined }
        if (!Array.isArray(arr)) return undefined
        var best = null, bestD = 1e9
        arr.forEach(function (r) {
            if (!r || !r.syncedLyrics) return
            var d = (len > 0 && r.duration > 0) ? Math.abs(r.duration - len) : 0
            if (d < bestD) { best = r; bestD = d }
        })
        if (!best || (len > 0 && bestD > 8)) return []
        return parseLrc(best.syncedLyrics)
    }

    // Output is "key \n step \n length \n <json>" (see startSearch), so a late answer
    // for an earlier track can never be mistaken for the current one.
    function onSearchDone(text) {
        var n1 = text.indexOf("\n"), n2 = text.indexOf("\n", n1 + 1), n3 = text.indexOf("\n", n2 + 1)
        if (n1 < 0 || n2 < 0 || n3 < 0) return
        var key = text.substring(0, n1)
        var step = parseInt(text.substring(n1 + 1, n2))
        var len = parseFloat(text.substring(n2 + 1, n3)) || 0
        if (key !== lyricsKey) return

        var res = pickLyrics(text.substring(n3 + 1), len)
        if (res === undefined) { lyricsState = "error"; return }
        if (res.length === 0 && step === 0) { nextStep = 1; needStart = true; return }

        cache[key] = res
        lines = res
        lyricsState = res.length > 0 ? "found" : "none"
    }

    Process {
        id: search
        stdout: StdioCollector { onStreamFinished: root.onSearchDone(this.text) }
    }

    // Starts a queued search as soon as the previous one has ended.
    Timer {
        interval: 100
        repeat: true
        running: root.needStart
        onTriggered: {
            if (search.running) return
            root.needStart = false
            root.startSearch(root.nextStep)
        }
    }

    // ---- player polling (only while shown) ------------------------------------
    // All players are asked; a playing one wins, else a paused one.
    function applyPoll(text) {
        var rows = text.trim().split("\n")
                       .map(function (l) { return l.split("\t") })
                       .filter(function (f) { return f.length >= 6 && f[3] !== "" })
        var pick = rows.find(function (f) { return f[1] === "Playing" })
                || rows.find(function (f) { return f[1] === "Paused" })

        if (!pick) {
            status = "Stopped"; artist = ""; title = ""; length = 0
            lyricsKey = ""; lines = []; lyricsState = "idle"
            return
        }

        status = pick[1]; artist = pick[2]; title = pick[3]
        polledPos = (parseFloat(pick[4]) || 0) / 1000000     // microseconds -> seconds
        polledAt = Date.now()
        position = polledPos
        length = (parseFloat(pick[5]) || 0) / 1000000

        var k = (artist + "\t" + title).replace(/[\r\n]+/g, " ")
        if (k !== lyricsKey) fetchLyrics(k)
    }

    Process {
        id: poll
        command: ["playerctl", "--all-players", "metadata", "--format",
                  "{{playerName}}\t{{status}}\t{{artist}}\t{{title}}\t{{position}}\t{{mpris:length}}"]

        stdout: StdioCollector {
            onStreamFinished: root.applyPoll(this.text)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.shown
        triggeredOnStart: true
        onTriggered: { if (!poll.running) poll.running = true }
    }

    // Smooth position between polls (the line changes on time, not once a second).
    Timer {
        interval: root.wordSync ? 16 : 100
        repeat: true
        running: root.shown && root.playing
        onTriggered: root.position = root.polledPos + (Date.now() - root.polledAt) / 1000
    }

    // ---- IPC ----------------------------------------------------------------
    IpcHandler {
        target: "lyrics"
        function toggle(): void { root.shown = !root.shown }
        function show(): void { root.shown = true }
        function hide(): void { root.shown = false }
        function pin(): void { if (root.shown) root.togglePinned() }
        function preview(kind: string): void {
            root.shown = true
            root.previewing = true
            if (root.pinToWorkspace) root.windowPinned = true
            else root.pinned = true           // click-to-hide can't close it mid-edit
        }
        function previewOff(): void {
            root.windowPinned = false
            root.pinned = false
            root.shown = false
        }
    }

    // ---- overlay window: only exists while shown ------------------------------------
    // Full-screen and transparent; only the card takes input. When the card is pinned
    // to a workspace it is re-parented into the floating window below.
    LazyLoader {
        active: root.shown

        PanelWindow {
            id: win

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: root.onTop || root.winDragging ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "lyricsosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // The card takes input. While dragging, the whole window does, so a fast
            // cursor can't outrun the card.
            mask: Region {
                Region { item: root.windowPinned || root.noLyrics ? null : card }
                Region { item: root.dragging ? scene : null }
            }

            onWidthChanged: root.winW = width
            onHeightChanged: root.winH = height
            Component.onCompleted: { root.winW = width; root.winH = height }

            // Card height, reported to the root (used to size the pinned window).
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
                    visible: !root.noLyrics
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    width: root.cardWidth
                    height: col.height + 28
                    x: root.windowPinned ? 0 : (scene.width - width) / 2 + root.offsetX
                    y: root.windowPinned ? 0 : scene.height - root.bottomGap - height + root.offsetY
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

                    // drag to move, click to hide, right-click resets the position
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
                            // card centre relative to screen centre, when offsetY is 0
                            var base = scene.height / 2 - root.bottomGap - card.height / 2
                            var s = snapGrid.snap(startX + dx, base + startY + dy, card.width, card.height)
                            root.setPosition(s.x, s.y - base, card.height)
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
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        anchors.topMargin: 14
                        anchors.leftMargin: 25
                        anchors.rightMargin: 25
                        spacing: 6

                        // track info
                        Text {
                            visible: root.showTrackInfo
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.title !== ""
                                  ? root.title + (root.artist !== "" ? "  ·  " + root.artist : "")
                                  : "Nothing playing"
                            font.family: root.effectiveFont
                            font.pixelSize: Math.max(6, root.textSize - 3)
                            color: root.themeColor(root.dimColor)
                        }

                        // previous lines (dim), oldest on top
                        Repeater {
                            model: root.showContext ? root.prevRows : 0

                            Text {
                                required property int index
                                readonly property int dist: root.prevRows - index    // 1 = line just before the current one
                                width: col.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: root.lineAt(root.idx - dist) || " "
                                font.family: root.effectiveFont
                                font.pixelSize: root.textSize
                                color: root.wordOn
                                opacity: root.dimOpacity / 100 * Math.pow(0.8, dist - 1)
                            }
                        }

                        // current line (bright)
                        Text {
                            id: curLine
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            visible: !root.wordMode
                            text: root.currentText
                            font.family: root.effectiveFont
                            font.pixelSize: root.textSize + 4
                            font.bold: true
                            color: root.wordOn
                            // includes idx so a repeated lyric still fades in
                            readonly property string animKey: root.idx + "|" + root.currentText
                            onAnimKeyChanged: lineAnim.restart()

                            ParallelAnimation {
                                id: lineAnim
                                NumberAnimation {
                                    target: curLine; property: "opacity"
                                    from: 0; to: 1; duration: root.animMs
                                }
                                NumberAnimation {
                                    target: wordBlock; property: "opacity"
                                    from: 0; to: 1; duration: root.animMs
                                }
                            }
                        }

                        // current line, word by word (each word is its own item so it can wobble)
                        Item {
                            id: wordBlock
                            visible: root.wordMode
                            width: parent.width
                            height: wordCol.height
                            property var rows: []
                            property real space: 4

                            TextMetrics {
                                id: meas
                                font.family: root.effectiveFont
                                font.pixelSize: root.textSize + 4
                                font.bold: true
                            }

                            // Wraps the words into centred rows that fit the card.
                            function relayout() {
                                var spans = root.wordSpans
                                meas.text = "aa"
                                var aa = meas.advanceWidth
                                meas.text = "a a"
                                space = Math.max(2, meas.advanceWidth - aa)

                                var out = [], cur = [], curW = 0
                                spans.forEach(function (s) {
                                    meas.text = s.w
                                    var ww = meas.advanceWidth
                                    if (cur.length > 0 && curW + space + ww > width) {
                                        out.push(cur); cur = []; curW = 0
                                    }
                                    curW += (cur.length > 0 ? space : 0) + ww
                                    cur.push(s)
                                })
                                if (cur.length > 0) out.push(cur)
                                rows = out
                            }

                            onWidthChanged: Qt.callLater(relayout)
                            Component.onCompleted: relayout()
                            Connections {
                                target: root
                                function onWordSpansChanged() { wordBlock.relayout() }
                                function onTextSizeChanged() { Qt.callLater(wordBlock.relayout) }
                                function onEffectiveFontChanged() { Qt.callLater(wordBlock.relayout) }
                            }

                            Column {
                                id: wordCol
                                anchors.horizontalCenter: parent.horizontalCenter

                                // one Row per wrapped line of the lyric
                                Repeater {
                                    model: wordBlock.rows

                                    Row {
                                        id: lineRow
                                        required property var modelData
                                        spacing: wordBlock.space

                                        // one Row per word
                                        Repeater {
                                            model: lineRow.modelData

                                            Row {
                                                id: wordRow
                                                required property var modelData
                                                spacing: 0

                                                // one Text per letter
                                                Repeater {
                                                    model: wordRow.modelData.n

                                                    Text {
                                                        id: letter
                                                        required property int index

                                                        readonly property int gi: wordRow.modelData.start + index
                                                        readonly property real total: wordRow.modelData.total

                                                        // sweep position through the line, in letters
                                                        readonly property real p: root.lineSpan > 0
                                                            ? (root.position - root.lineStart) / root.lineSpan : 1
                                                        readonly property real pos: p * total

                                                        // colour ramps in over ~3 letters, so the sweep is a soft wave
                                                        readonly property real f: Math.max(0, Math.min(1, (pos - gi + 1) / 3))
                                                        readonly property real e: f * f * (3 - 2 * f)

                                                        // seconds since this letter started; drives the spring
                                                        readonly property real t: root.position - root.lineStart
                                                                                  - (gi / total) * root.lineSpan
                                                        readonly property real k: root.wobble / 100
                                                        readonly property real amp: (k > 0 && t > 0)
                                                            ? Math.exp(-t * 5) * Math.sin(t * 16) : 0

                                                        text: wordRow.modelData.w.charAt(index)
                                                        font.family: root.effectiveFont
                                                        font.pixelSize: root.textSize + 4
                                                        font.bold: true
                                                        color: root.mixColor(root.wordOff, root.wordOn, e)

                                                        transform: Translate {
                                                            y: -root.textSize * (root.letterRaise * letter.e + 0.35 * letter.k * letter.amp)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        // following lines (dim)
                        Repeater {
                            model: root.showContext ? root.nextRows : 0

                            Text {
                                required property int index
                                readonly property int dist: index + 1                // 1 = line right after the current one
                                width: col.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: root.lineAt(root.idx + dist) || " "
                                font.family: root.effectiveFont
                                font.pixelSize: root.textSize
                                color: root.wordOn
                                opacity: root.dimOpacity / 100 * Math.pow(0.8, dist - 1)
                            }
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
            title: "lyricsosd"
            color: "transparent"
            mask: Region { item: root.noLyrics ? null : pinHost }
            implicitWidth: root.cardWidth
            implicitHeight: Math.ceil(root.cardH)
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: { root.windowPinned = false; if (root.previewing) root.shown = false }

            // Open at the same spot as the overlay card.
            Timer {
                interval: 200            // give Hyprland time to map the window
                running: true
                onTriggered: {
                    root.winScreen = root.focusedScreen()
                    root.moveWindow(root.winScreen)
                }
            }

            // Lyrics change the height: keep the bottom edge where it was.
            onImplicitHeightChanged: replaceTimer.restart()
            onImplicitWidthChanged: replaceTimer.restart()
            Timer {
                id: replaceTimer
                interval: 30
                onTriggered: if (root.winScreen && !root.winDragging) root.moveWindow(root.winScreen)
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