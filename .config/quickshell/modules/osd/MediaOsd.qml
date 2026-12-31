import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Media OSD (split out of the old VolumeOsd.qml).
// Volume + brightness now live in VolumeOsd.qml.
//
// IPC:  qs ipc call mediaosd media | settings | hide
// State: ~/.config/quickshell/state/mediaosd-state.json (same file as before,
//        volume/brightness keys in it are simply ignored now).
//
// Optional coordination with VolumeOsd (so both don't pop up on a volume key):
//   MediaOsd  { id: media }
//   VolumeOsd { mediaWins: media.takesVolume }
Scope {
    id: root

    // ---- window lifecycle ------------------------------------------------
    property bool mounted: false
    property real winW: 0; property real winH: 0
    property real cardH: 100

    // Must be longer than the fade-out (OsdCard opacity/scale = fadeMs).
    Timer {
        id: unmountTimer
        interval: root.fadeMs + 100
        onTriggered: { root.mounted = false; root.winW = 0; root.winH = 0; root.hovered = false; root.hoverTip = "" }
    }

    // ---- constants / specs -----------------------------------------------
    readonly property int topGap: 30
    readonly property int keepVisible: 40
    readonly property int toolsHeight: 28

    readonly property var numSpec: ({
        mediaScale:    { min: 20,  max: 200,   def: 60,   step: 2,   unit: "%" },
        mediaWidth:    { min: 200, max: 1000,  def: 420,  step: 10,  unit: "px" },
        portraitWidth: { min: 120, max: 700,   def: 260,  step: 10,  unit: "px" },
        artSize:       { min: 16,  max: 200,   def: 52,   step: 4,   unit: "px" },
        cardRadius:    { min: 0,   max: 80,    def: 24,   step: 2,   unit: "px" },
        barCount:      { min: 2,   max: 128,   def: 24,   step: 2,   unit: "" },
        barRadius:     { min: 0,   max: 40,    def: 40,   step: 2,   unit: "px", full: true },
        barSpacing:    { min: 0,   max: 30,    def: 3,    step: 1,   unit: "px" },
        barHeight:     { min: 4,   max: 400,   def: 20,   step: 2,   unit: "px" },
        barFps:        { min: 5,   max: 144,   def: 30,   step: 5,   unit: " fps" },
        barSensitivity:{ min: 20,  max: 300,   def: 100,  step: 10,  unit: "%" },
        mediaTimeout:  { min: 250, max: 60000, def: 3000, step: 250, unit: "s" },
        fadeMs:        { min: 0,   max: 1500,  def: 150,  step: 25,  unit: " ms" },
        bgOpacity:     { min: 0,   max: 100,   def: 45,   step: 5,   unit: "%" },
        artOpacity:    { min: 0,   max: 100,   def: 45,   step: 5,   unit: "%" },
        barOpacity:    { min: 0,   max: 100,   def: 65,   step: 5,   unit: "%" },
        barDimOpacity: { min: 0,   max: 100,   def: 40,   step: 5,   unit: "%" },
        mediaTextSize: { min: 8,   max: 28,    def: 13,   step: 1,   unit: "px" },
        borderOpacity: { min: 0,   max: 100,   def: 0,    step: 1,   unit: "%" },
        borderWidth:   { min: 0,   max: 4,     def: 1,    step: 1,   unit: "px" },
        controlsSize:  { min: 50,  max: 200,   def: 90,   step: 5,   unit: "%" },
        queueRows:     { min: 1,   max: 10,    def: 5,    step: 1,   unit: "" },
        controlsOpacity: { min: 0, max: 100,   def: 70,   step: 5,   unit: "%" },
        tiltStrength:  { min: 0,   max: 70,    def: 0,     step: 1,   unit: "" }
    })
    readonly property var numKeys: Object.keys(numSpec)

    readonly property var boolDefaults: ({
        mediaOsd: true, showTips: false, showTitle: true, showArtist: true, showBar: true,
        showVisualizer: true, trackChangeOsd: true, showOnVolume: false, showArt: false,
        showControls: true, musicOnly: true, artistBelow: false, portrait: false,
        controlsBorder: true, pinToWorkspace: false, showQueue: true, tiltFrozen: false
    })
    readonly property var boolKeys: Object.keys(boolDefaults)
    readonly property var posKeys: ["offsetX", "offsetY", "tiltPosX", "tiltPosY"]
    property real tiltPosX: 0; property real tiltPosY: 0   // frozen pointer position, -0.5..0.5

    property real offsetX: 0; property real offsetY: 0

    // Settings window: remembered position (offset from screen centre) and zoom (%).
    // Saved in the same state file, but deliberately NOT part of "Reset all" /
    // `modified`. Double-click the settings header / footer to reset them.
    readonly property var winKeys: ["setOffsetX", "setOffsetY", "settingsZoom"]
    readonly property real zoomMin: 50
    readonly property real zoomMax: 200
    property real setOffsetX: 0; property real setOffsetY: 0
    property real settingsZoom: 100

    // Every key in numSpec needs a matching property here.
    property int mediaScale: numSpec.mediaScale.def
    property int mediaWidth: numSpec.mediaWidth.def
    property int portraitWidth: numSpec.portraitWidth.def
    property int artSize: numSpec.artSize.def; property int cardRadius: numSpec.cardRadius.def
    property int barCount: numSpec.barCount.def; property int barRadius: numSpec.barRadius.def
    property int barSpacing: numSpec.barSpacing.def; property int barHeight: numSpec.barHeight.def
    property int barFps: numSpec.barFps.def; property int barSensitivity: numSpec.barSensitivity.def
    property int mediaTimeout: numSpec.mediaTimeout.def
    property int fadeMs: numSpec.fadeMs.def
    property int bgOpacity: numSpec.bgOpacity.def
    property int artOpacity: numSpec.artOpacity.def; property int barOpacity: numSpec.barOpacity.def
    property int barDimOpacity: numSpec.barDimOpacity.def
    property int mediaTextSize: numSpec.mediaTextSize.def
    property int borderOpacity: numSpec.borderOpacity.def
    property int borderWidth: numSpec.borderWidth.def
    property int controlsSize: numSpec.controlsSize.def
    property int controlsOpacity: numSpec.controlsOpacity.def
    property int tiltStrength: numSpec.tiltStrength.def
    property bool tiltFrozen: boolDefaults.tiltFrozen

    property bool mediaOsd: boolDefaults.mediaOsd
    property bool showTips: boolDefaults.showTips; property bool showTitle: boolDefaults.showTitle
    property bool showArtist: boolDefaults.showArtist; property bool showBar: boolDefaults.showBar
    property bool showVisualizer: boolDefaults.showVisualizer; property bool trackChangeOsd: boolDefaults.trackChangeOsd
    property bool showOnVolume: boolDefaults.showOnVolume
    property bool showArt: boolDefaults.showArt; property bool showControls: boolDefaults.showControls
    property bool musicOnly: boolDefaults.musicOnly; property bool artistBelow: boolDefaults.artistBelow
    property bool portrait: boolDefaults.portrait
    property bool controlsBorder: boolDefaults.controlsBorder
    property bool pinToWorkspace: boolDefaults.pinToWorkspace
    property bool showQueue: boolDefaults.showQueue

    property bool windowPinned: false      // media card lives in a real window
    property Item windowHost: null
    readonly property bool pinnedHere: pinned || windowPinned
    readonly property bool mediaVisible: showing || windowPinned
    onPinToWorkspaceChanged: { pinned = false; windowPinned = false }
    onWindowPinnedChanged: if (!windowPinned) winDragging = false

    // True while this OSD wants to handle volume changes itself. Bind VolumeOsd's
    // `mediaWins` to this so only one of the two cards appears.
    readonly property bool takesVolume: mediaOsd && showOnVolume && playing

    // ---- colours (same system as the power menu) -----------------------------
    readonly property var colorChoices: [
        { id: "text",    label: "Text" },
        { id: "textDim", label: "Dim text" },
        { id: "accent",  label: "Accent" },
        { id: "accent2", label: "Accent 2" },
        { id: "bg",      label: "Background" },
        { id: "black",   label: "Black" },
        { id: "white",   label: "White" }
    ]
    readonly property var colorDefaults: ({
        mediaBgColor:      "bg",
        mediaBorderColor:  "accent2",
        titleColor:        "text",
        artistColor:       "text",
        controlsColor:     "text",
        barColor:          "accent2"
    })
    readonly property var colorKeys: Object.keys(colorDefaults)

    property string mediaBgColor: colorDefaults.mediaBgColor
    property string mediaBorderColor: colorDefaults.mediaBorderColor
    property string titleColor: colorDefaults.titleColor
    property string artistColor: colorDefaults.artistColor
    property string controlsColor: colorDefaults.controlsColor
    property string barColor: colorDefaults.barColor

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
    function colorLabel(id) {
        var c = colorChoices.find(function (x) { return x.id === id })
        return c ? c.label : id
    }
    function cycleColor(key, dir) {
        var n = colorChoices.length
        var i = colorChoices.findIndex(function (c) { return c.id === root[key] })
        if (i < 0) i = 0
        root[key] = colorChoices[((i + dir) % n + n) % n].id
        saveState()
    }
    // solid: backgrounds, alpha = pct (ignores the source colour's own alpha)
    function solid(c, pct) { return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, pct / 100))) }
    // fade: foreground, source alpha scaled by pct
    function fade(c, pct) { return Qt.rgba(c.r, c.g, c.b, c.a * Math.max(0, Math.min(1, pct / 100))) }

    readonly property real scaleFactor: mediaScale / 100
    readonly property bool mediaMoved: offsetX !== 0 || offsetY !== 0
    readonly property bool modified: posKeys.some(k => root[k] !== 0)
        || numKeys.some(k => root[k] !== numSpec[k].def)
        || boolKeys.some(k => root[k] !== boolDefaults[k])
        || colorKeys.some(k => root[k] !== colorDefaults[k])
    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/mediaosd-state.json"

    function cardW() { return portrait ? portraitWidth : mediaWidth }

    // ---- settings menu look / scale -----------------------------------------
    // The settings controls (ActionButton, SectionHeader, ToggleRow, SliderRow)
    // live in CustomizationSettings.qml, shared by all menus. They read from
    // this Scope (the "host"): menuUi, th, cAccent, numSpec and the helper
    // functions below (cellW, focusStep, ensureVisible, fmtValue, setNumber,
    // toggleSetting, saveState).
    readonly property real settingsScale: Theme.settingsScale ?? 1
    property real menuUi: settingsScale
    readonly property color cAccent: Theme.accent

    readonly property QtObject th: QtObject {
        readonly property string fontFamily: Theme.fontFamily ?? "JetBrains Mono"
        readonly property int radius: Theme.radius ?? 20
        readonly property int animFast: Theme.animFast ?? 120
        readonly property int animMed: Theme.animMed ?? 220
        readonly property int textSizeSection: Theme.textSizeSection ?? 15
        readonly property int textSizeGroup: Theme.textSizeGroup ?? 12
        readonly property int textSizeBody: Theme.textSizeBody ?? 11
        readonly property int textSizeSmall: Theme.textSizeSmall ?? 10
    }

    // ---- player detection --------------------------------------------------
    readonly property var musicPlayers: [
        "spotify", "spotifyd", "spotify_player", "spotify-launcher", "mpd", "mopidy", "cmus",
        "rhythmbox", "strawberry", "amberol", "lollypop", "deadbeef", "audacious",
        "quodlibet", "clementine", "elisa", "youtube-music", "ncspot"
    ]
    readonly property var browserPlayers: [
        "firefox", "librewolf", "zen", "chromium", "chrome", "google-chrome", "brave",
        "vivaldi", "opera", "edge", "microsoft-edge", "plasma-browser-integration"
    ]
    readonly property var musicSites: [
        "music.youtube.com", "open.spotify.com", "soundcloud.com", "bandcamp.com",
        "music.apple.com", "tidal.com", "deezer.com", "music.amazon.", "pandora.com",
        "qobuz.com", "listen.tidal.com", "radio.", "last.fm"
    ]
    readonly property string playerFormat:
        "{{playerName}}\t{{status}}\t{{title}}\t{{artist}}\t{{album}}\t{{position}}\t{{mpris:length}}\t{{mpris:artUrl}}\t{{xesam:url}}"

    function isMusic(p) {
        var name = p.player.split(".")[0].toLowerCase()
        if (musicPlayers.indexOf(name) >= 0) return true
        if (browserPlayers.indexOf(name) < 0) return false
        if (p.album !== "") return true
        var u = p.url.toLowerCase()
        return musicSites.some(s => u.indexOf(s) >= 0)
    }

    function parsePlayer(line) {
        if (!line) return null
        var f = line.split("\t")
        if (f.length < 3) return null
        while (f.length < 9) f.push("")
        var p = { player: f[0], status: f[1], title: f[2], artist: f[3], album: f[4],
                  position: parseFloat(f[5]) || 0, length: parseFloat(f[6]) || 0, art: f[7], url: f[8] }
        p.music = isMusic(p)
        return p
    }

    function mediaCmd(cmd) {
        var c = ["playerctl"]
        if (player !== "") c.push("--player=" + player)
        c.push(cmd)
        Quickshell.execDetached(c)
        hideTimer.restart()
    }

    property string title: ""; property string artist: ""; property string status: "Stopped"
    property string artUrl: ""; property string player: ""
    property real position: 0; property real length: 0

    // ---- seeking -----------------------------------------------------------
    property bool scrubbing: false
    property real seekRatio: -1      // >= 0 overrides the bar while seeking
    readonly property real shownProgress: seekRatio >= 0 ? seekRatio : progress

    // Hold the new spot briefly so a stale playerctl reply can't make the dot jump back.
    Timer { id: seekHold; interval: 600; onTriggered: if (!root.scrubbing) root.seekRatio = -1 }

    function updateSeek(x, w) {
        if (w > 0) seekRatio = Math.max(0, Math.min(1, x / w))
    }

    function endSeek() {
        if (!scrubbing) return
        scrubbing = false
        if (length > 0 && player !== "") {
            position = seekRatio * length
            // playerctl wants seconds; position and length are in microseconds
            Quickshell.execDetached(["playerctl", "--player=" + player,
                                     "position", (position / 1000000).toFixed(2)])
        }
        seekHold.restart()
        hideTimer.restart()
    }

    readonly property bool playing: status === "Playing"
    // Settings preview: no real art available, so show a blank placeholder
    readonly property bool previewArt: preview && artUrl === ""
    readonly property real progress: length > 0 ? Math.min(position / length, 1) : 0

    function applyPlayer(p, withTiming) {
        player = p.player; status = p.status; title = p.title; artist = p.artist; artUrl = p.art
        if (withTiming) { position = p.position; length = p.length }
    }

    function clearPlayer() {
        status = "Stopped"; title = ""; artist = ""; artUrl = ""; player = ""; position = 0; length = 0
    }

    function pickPlayer(text) {
        var pool = text.trim().split("\n").map(parsePlayer).filter(p => p && (!musicOnly || p.music))
        return pool.find(p => p.status === "Playing") ?? pool[0] ?? null
    }

    function updateMedia() {
        if (!mediaProcess.running) mediaProcess.running = true
    }

    // ---- volume (scroll on the card, optional "show on volume change") ------
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    readonly property var sink: Pipewire.defaultAudioSink

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.triggerVolumeOsd() }
        function onMutedChanged() { root.triggerVolumeOsd() }
    }

    // Step / max come from the bar's settings file so both stay in sync.
    property int volStep: 2
    property int volMax: 100
    property real wheelAcc: 0

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var j = JSON.parse(text())
                if (typeof j.volStep === "number") root.volStep = j.volStep
                if (typeof j.volMax === "number") root.volMax = j.volMax
            } catch (e) {}
        }
    }

    function scrollVolume(delta) {
        if (!sink || !sink.audio) return

        // accumulate so smooth-scroll devices still give exactly one step per notch
        wheelAcc += delta
        if (Math.abs(wheelAcc) < 120) return
        var dir = wheelAcc > 0 ? 1 : -1
        wheelAcc = 0
        var step = Math.max(1, volStep)
        var cur = Math.round(sink.audio.volume * 100)
        var next = dir > 0 ? (Math.floor(cur / step) + 1) * step
                           : (Math.ceil(cur / step) - 1) * step
        next = Math.max(0, Math.min(volMax, next))
        if (dir > 0 && sink.audio.muted) sink.audio.muted = false
        sink.audio.volume = next / 100
    }

    // ---- OSD state ---------------------------------------------------------
    property bool ready: false; property bool showing: false
    property bool pendingShow: false; property bool dragging: false
    property bool pinned: false
    property bool preview: false     // pinned open while customizing (Widgets page)
    property bool hovered: false     // driven by a Binding inside the OSD window
    property string hoverTip: ""     // tooltip text of the control under the pointer

    Timer { interval: 2000; running: true; onTriggered: root.ready = true }

    Timer {
        id: hideTimer
        interval: root.mediaTimeout
        onTriggered: {
            if (root.hovered || root.dragging || root.scrubbing || root.dragFrom >= 0 || root.preview || (root.showing && root.pinnedHere))
                hideTimer.restart()
            else
                root.showing = false
        }
    }

    // Volume change: only when "On volume change" is enabled and a player is playing.
    function triggerVolumeOsd() {
        if (!ready || !showOnVolume || !mediaOsd) return
        if (showing) { hideTimer.restart(); return }
        pendingShow = true
        updateMedia()
    }

    function finishPendingShow() {
        if (!pendingShow) return
        pendingShow = false
        if (!(playing && mediaOsd && !windowPinned)) return
        showing = true
        hideTimer.restart()
    }

    function showMediaOsd() {
        if (windowPinned) return
        pendingShow = false; showing = true
        hideTimer.restart()
        updateMedia()
    }

    function triggerMediaOsd() { if (ready && mediaOsd) showMediaOsd() }

    // Right-click: hide the card and open the Widgets page of the settings window.
    function openSettings() {
        preview = false; pendingShow = false; dragging = false; showing = false
        Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
    }

    // Pins the card on screen so it can be edited live from the Widgets page.
    function setPreview(on) {
        if (on) {
            pendingShow = false
            if (pinToWorkspace) {
                showing = false
                windowPinned = true           // real window, same as the pin button
            } else {
                showing = true
                pinned = true                 // pinned open, pin button shows active
            }
            preview = true                    // set last: onShowingChanged clears it
            hideTimer.restart()
            updateMedia()
        } else {
            preview = false
            pinned = false
            windowPinned = false
            showing = false
        }
    }
    function togglePinned() {
        if (windowPinned) windowPinned = false
        else if (pinToWorkspace) { windowPinned = true; showing = false }
        else pinned = !pinned
        if (!pinned && !windowPinned) preview = false   // unpinned: end the preview too
        hideTimer.restart()
    }
    function closeAll() { preview = false; pinned = false; windowPinned = false; dragging = false; showing = false }

    onShowingChanged: {
        if (showing) {
            unmountTimer.stop()
            mounted = true
            updateMedia()
        } else {
            dragging = false; pinned = false; preview = false; hoverTip = ""
            scrubbing = false; seekRatio = -1
            bars = []
            queueOpen = false
            unmountTimer.restart()
        }
    }

    IpcHandler {
        target: "mediaosd"
        function media(): void { root.triggerMediaOsd() }
        function settings(): void { root.openSettings() }
        function hide(): void { root.closeAll() }
        function preview(kind: string): void { root.setPreview(true) }
        function previewOff(): void { root.setPreview(false) }
    }

    // ---- settings helpers (also the host API used by CustomizationSettings) --
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, Math.round(v))) }

    // width of one cell when `p` is a multi-column Grid, else the full width
    function cellW(p) {
        if (!p) return 0
        if (p.columns !== undefined && p.columns > 1 && p.columnSpacing !== undefined)
            return Math.floor((p.width - (p.columns - 1) * p.columnSpacing) / p.columns)
        return p.width
    }

    function fmtValue(key, v) {
        var s = numSpec[key]
        if (s.unit === "s") return (v / 1000).toFixed(1) + "s"
        if (s.full && v >= s.max) return "full"
        return v + s.unit
    }

    // Move keyboard focus to the next / previous Tab-focusable item.
    function focusStep(item, forward) {
        var n = item.nextItemInFocusChain(forward)
        if (n && n.activeFocusOnTab)
            n.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }

    // Scroll the enclosing Flickable (if any) so `item` is fully visible.
    function ensureVisible(item, margin) {
        var f = item.parent
        while (f && !(f.contentY !== undefined && f.contentHeight !== undefined))
            f = f.parent
        if (!f)
            return
        var p = item.mapToItem(f.contentItem, 0, 0)
        var top = p.y - margin
        var bottom = p.y + item.height + margin / 2
        var maxY = Math.max(0, f.contentHeight - f.height)
        if (top < f.contentY)
            f.contentY = Math.max(0, top)
        else if (bottom > f.contentY + f.height)
            f.contentY = Math.min(maxY, bottom - f.height)
    }

    // Only called while dragging; saved offsets are never rewritten by window resizes.
    function setPosition(x, y) {
        var nx = x, ny = y
        var hw = cardW() * scaleFactor
        if (winW > 0 && winH > 0) {
            var minY = -topGap
            nx = Math.max(keepVisible - winW / 2 - hw / 2, Math.min(winW / 2 - keepVisible + hw / 2, x))
            ny = Math.max(minY, Math.min(Math.max(minY, winH - keepVisible - topGap), y))
        }
        offsetX = nx; offsetY = ny
    }

    function resetPos() {
        offsetX = 0; offsetY = 0
        saveState()
    }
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
        var w = Math.ceil(cardW() * scaleFactor)
        var x = Math.round(scr.x + scr.width / 2 + offsetX - w / 2)
        var y = Math.round(scr.y + topGap + offsetY)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^mediaosd$" })')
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
        var w = cardW() * scaleFactor, h = cardH * scaleFactor
        var x = cx - grabX + w / 2 - (scr.x + scr.width / 2)
        var y = cy - grabY - scr.y - topGap
        var base = topGap + h / 2 - scr.height / 2
        var s = gridRef.snap(x, base + y, w, h)
        setPosition(s.x, s.y - base)
        moveWindow(scr)
    }

    Process {
        running: root.winDragging
        command: ["sh", "-c", "while :; do hyprctl cursorpos || exit; sleep 0.016; done"]
        stdout: SplitParser { onRead: data => root.dragWindow(data) }
    }
    // ---- settings window position / zoom -------------------------------------
    function setSettingsPosition(x, y, sw, sh, pw, ph) {
        if (sw <= 0 || sh <= 0 || pw <= 0 || ph <= 0) { setOffsetX = x; setOffsetY = y; return }
        var minX = keepVisible - (sw + pw) / 2
        var maxX = (sw + pw) / 2 - keepVisible
        var minY = -(sh - ph) / 2
        var maxY = Math.max(minY, (sh + ph) / 2 - keepVisible)
        setOffsetX = Math.max(minX, Math.min(maxX, x))
        setOffsetY = Math.max(minY, Math.min(maxY, y))
    }

    function zoomSettings(deltaPercent) {
        settingsZoom = Math.max(zoomMin, Math.min(zoomMax, settingsZoom + deltaPercent))
        zoomSaveTimer.restart()   // wheel events are frequent; write the file once they stop
    }

    function resetSettingsWindow() {
        setOffsetX = 0; setOffsetY = 0; settingsZoom = 100
        saveState()
    }

    Timer { id: zoomSaveTimer; interval: 400; onTriggered: root.saveState() }

    // ---- collapsed settings sections (saved in the state file) ----
    property var collapsedSections: ({ pos: true, viz: true, colors: true, opacity: true })
    function isCollapsed(k) { return collapsedSections[k] === true }
    function toggleSection(k) {
        var o = Object.assign({}, collapsedSections)
        if (o[k]) delete o[k]; else o[k] = true
        collapsedSections = o
        zoomSaveTimer.restart()
    }

    function setNumber(key, v) { root[key] = clamp(v, numSpec[key].min, numSpec[key].max) }
    function toggleSetting(key) { root[key] = !root[key]; saveState() }

    function resetAll() {
        posKeys.forEach(k => root[k] = 0)
        numKeys.forEach(k => root[k] = numSpec[k].def)
        boolKeys.forEach(k => root[k] = boolDefaults[k])
        colorKeys.forEach(k => root[k] = colorDefaults[k])
        saveState()
    }

    function saveState() {
        var s = {}
        posKeys.concat(winKeys, numKeys, boolKeys, colorKeys).forEach(k => s[k] = root[k])
        s.collapsed = root.collapsedSections
        stateFile.setText(JSON.stringify(s))
    }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        // live-reload when the Widgets settings page (or anything else) edits the file
        watchChanges: true
        onFileChanged: { if (!root.dragging) reload() }

        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                root.posKeys.forEach(k => { if (typeof s[k] === "number") root[k] = s[k] })
                if (typeof s.setOffsetX === "number") root.setOffsetX = s.setOffsetX
                if (typeof s.setOffsetY === "number") root.setOffsetY = s.setOffsetY
                if (typeof s.settingsZoom === "number")
                    root.settingsZoom = Math.max(root.zoomMin, Math.min(root.zoomMax, s.settingsZoom))
                root.numKeys.forEach(k => {
                    if (typeof s[k] === "number") root[k] = root.clamp(s[k], root.numSpec[k].min, root.numSpec[k].max)
                })
                root.boolKeys.forEach(k => { if (typeof s[k] === "boolean") root[k] = s[k] })
                root.colorKeys.forEach(k => {
                    if (typeof s[k] === "string" && root.colorChoices.some(c => c.id === s[k])) root[k] = s[k]
                })
                if (s.collapsed && typeof s.collapsed === "object" && !Array.isArray(s.collapsed))
                    root.collapsedSections = s.collapsed
            } catch (e) {
                console.warn("mediaosd: could not read saved state:", e)
            }
        }
    }
    // ---- queue ---------------------------------------------------------------
    property bool queueOpen: false
    property var queue: []
    property string queueNote: ""
    property string queueSource: ""
    property int queueRows: numSpec.queueRows.def
    onQueueRowsChanged: if (queueOpen) queueRefresh.restart()
    property int dragFrom: -1
    property int dragTo: -1
    readonly property string queueScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/spotify-queue.py"

    function toggleQueue() {
        queueOpen = !queueOpen
        if (queueOpen) { queue = []; fetchQueue() }
        hideTimer.restart()
    }

    function fetchQueue() {
        if (queueProc.running) { queueRefresh.restart(); return }
        var name = player.split(".")[0].toLowerCase()
        if (name === "spotify") {
            queueSource = "spotify"
            queueProc.command = ["python3", queueScript, "list"]
        } else if (name === "mpd" || name === "mopidy") {
            queueSource = "mpd"
            queueProc.command = ["sh", "-c", "p=$(mpc current -f %position%); " +
                "mpc playlist -f '%position%\t%title%\t%artist%' | tail -n +$((p + 1)) | head -n " + queueRows]
        } else {
            queue = []
            queueNote = "This player doesn't share its queue"
            return
        }
        if (queue.length === 0) queueNote = "Loading…"
        queueProc.running = true
    }

    function parseQueue(text) {
        if (dragFrom >= 0) return      // don't rebuild rows under the cursor
        var list = []
        try {
            if (queueSource === "spotify") {
                var d = JSON.parse(text)
                var first = (d.current ?? -1) + 1
                list = d.tracks.slice(first, first + queueRows).map((t, i) => ({
                    pos: first + i, uri: t.uri, title: t.title, artist: t.artists, art: t.art
                }))
            } else {
                list = text.split("\n").filter(l => l !== "").map(l => {
                    var f = l.split("\t")
                    return { pos: Number(f[0]), uri: "", title: f[1], artist: f[2] ?? "", art: "" }
                })
            }
            queueNote = "Nothing queued"
        } catch (e) {
            queueNote = "Couldn't read queue. Is Spotify's debug port on?"
        }
        queue = list
    }

    function playQueued(i) {
        var t = queue[i]
        if (!t || queueAction.running) return
        queueAction.command = queueSource === "spotify"
            ? ["python3", queueScript, "play", String(t.pos), t.uri]
            : ["mpc", "play", String(t.pos)]
        queueAction.running = true
        hideTimer.restart()
    }

    function moveQueued(from, to) {
        var a = queue[from], b = queue[to]
        if (from === to || !a || !b || queueAction.running) return
        queueAction.command = queueSource === "spotify"
            ? ["python3", queueScript, "move", String(a.pos), a.uri, String(b.pos), b.uri]
            : ["mpc", "move", String(a.pos), String(b.pos)]

        // show the new order right away; the re-read afterwards corrects it if needed
        var positions = queue.map(t => t.pos)
        var list = queue.slice()
        list.splice(to, 0, list.splice(from, 1)[0])
        queue = list.map((t, i) => Object.assign({}, t, { pos: positions[i] }))
        queueAction.running = true
    }

    Process {
        id: queueProc
        stdout: StdioCollector { onStreamFinished: root.parseQueue(this.text) }
    }

    Process {
        id: queueAction
        stderr: StdioCollector {
            onStreamFinished: if (this.text !== "") console.warn("queue:", this.text)
        }
        onExited: queueRefresh.restart()
    }

    Timer { id: queueRefresh; interval: 1000; onTriggered: if (root.queueOpen) root.fetchQueue() }
    onTitleChanged: if (queueOpen) queueRefresh.restart()
    onShowQueueChanged: if (!showQueue) queueOpen = false
    
    // ---- background processes ---------------------------------------------
    Process {
        id: mediaProcess
        command: ["playerctl", "--all-players", "metadata", "--format", root.playerFormat]

        stdout: StdioCollector {
            onStreamFinished: {
                var pick = root.pickPlayer(this.text)
                if (pick) root.applyPlayer(pick, true); else root.clearPlayer()
                root.finishPendingShow()
            }
        }
    }

    Process {
        command: ["playerctl", "--all-players", "--follow", "metadata", "--format", root.playerFormat]
        running: true

        stdout: SplitParser {
            onRead: data => {
                var p = root.parsePlayer(data.trim())
                if (!p || (root.musicOnly && !p.music)) return

                var trackChanged = p.title !== root.title || p.artist !== root.artist
                root.applyPlayer(p, false)

                if (root.ready && root.trackChangeOsd && trackChanged && p.title !== "" && p.status === "Playing")
                    root.triggerMediaOsd()
                if (root.ready) root.updateMedia()
            }
        }
    }

    Timer { interval: 1000; repeat: true; running: root.mediaVisible; onTriggered: root.updateMedia() }

    Timer {
        interval: 250
        repeat: true
        running: root.playing && root.mediaVisible
        onTriggered: { if (root.length > 0) root.position = Math.min(root.position + 250000, root.length) }
    }

    property var bars: []
    property bool cavaPaused: false

    Timer { id: cavaResume; interval: 350; onTriggered: root.cavaPaused = false }

    function restartCava() {
        if (cavaProcess.running) { cavaPaused = true; cavaResume.restart() }
    }

    onBarCountChanged: restartCava()
    onBarFpsChanged: restartCava()

    Process {
        id: cavaProcess
        running: root.mediaVisible && root.showBar && root.showVisualizer && !root.cavaPaused

        command: [
            "sh", "-c",
            "printf '%s\\n' " +
            "'[general]' 'bars = " + root.barCount + "' 'framerate = " + root.barFps + "' " +
            "'[input]' 'method = pipewire' " +
            "'[output]' 'method = raw' 'raw_target = /dev/stdout' " +
            "'data_format = ascii' 'ascii_max_range = 100' " +
            "'bar_delimiter = 59' 'frame_delimiter = 10' " +
            "> /tmp/quickshell-cava.conf && exec cava -p /tmp/quickshell-cava.conf"
        ]

        stdout: SplitParser {
            onRead: data => {
                var parts = data.split(";"), n = root.barCount, out = new Array(n)
                for (var i = 0; i < n; i++) out[i] = parseInt(parts[i]) || 0
                root.bars = out
            }
        }
    }

    // ---- OSD window: only exists while mounted ----------------------------
    LazyLoader {
        active: root.mounted || root.windowPinned

        PanelWindow {
            id: win

            // Stays false until one tick after creation so the card animates in.
            property bool reveal: false

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "mediaosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // The card (plus its hint bar) takes input. While dragging, the whole
            // window takes input so a fast cursor can't outrun the card.
            mask: Region {
                Region { item: mediaPanel.open && !root.windowPinned ? hitMedia : null }
                Region { item: root.dragging ? scene : null }
            }

            onWidthChanged: root.winW = width
            onHeightChanged: root.winH = height

            Component.onCompleted: {
                root.winW = width
                root.winH = height
                Qt.callLater(() => win.reveal = Qt.binding(() => root.showing))
            }

            // Card height, reported to the root (used to size the pinned window).
            Binding { target: root; property: "cardH"; value: mediaPanel.height }

            Binding {
                target: root
                property: "hovered"
                value: (mediaPanel.hovered && !root.windowPinned) || toolsHover.hovered
            }

            Item {
                id: scene
                anchors.fill: parent

                SnapGrid {
                    id: snapGrid
                    active: root.dragging || root.winDragging
                    color: Theme.text
                    Component.onCompleted: root.gridRef = snapGrid
                }

                Item {
                    id: hitMedia
                    width: mediaPanel.width * root.scaleFactor
                    height: (mediaPanel.height + root.toolsHeight) * root.scaleFactor
                    x: (scene.width - width) / 2 + root.offsetX
                    y: root.topGap + root.offsetY
                }

                // ---- media popup ----
                OsdCard {
                    id: mediaPanel
                    cardScale: root.scaleFactor
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    xOffset: root.windowPinned ? 0 : root.offsetX
                    yOffset: root.windowPinned ? -root.topGap : root.offsetY
                    open: root.windowPinned || (win.reveal && root.showing)
                    dim: root.preview && !root.mediaOsd
                    width: root.portrait ? root.portraitWidth : root.mediaWidth
                    height: mediaCol.height + 28 + queueBox.height
                    radius: root.cardRadius

                    readonly property bool artShown: root.showArt
                        && (root.previewArt || (root.artUrl !== "" && artImg.status !== Image.Error))
                    readonly property bool hasText: root.showTitle || root.showArtist
                    readonly property bool barShown: root.showBar && root.showVisualizer
                    readonly property bool lineShown: root.showBar && !root.showVisualizer

                    // Declared before the content so buttons stay clickable on top.
                    DragArea { anchors.fill: parent; enabled: mediaPanel.open; scene: scene; grid: snapGrid }

                    Column {
                        id: mediaCol
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        anchors.topMargin: 14
                        anchors.leftMargin: root.portrait ? 20 : 25
                        anchors.rightMargin: root.portrait ? 20 : 25
                        spacing: 6

                        Item {
                            id: topBlock
                            visible: mediaPanel.artShown || mediaPanel.hasText
                            width: parent.width
                            readonly property real artSize: mediaPanel.artShown ? (root.portrait ? width : root.artSize) : 0
                            height: root.portrait
                                ? artSize + (artSize > 0 && mediaPanel.hasText ? 8 : 0) + textCol.height
                                : Math.max(artSize, textCol.height)

                            Item {
                                visible: mediaPanel.artShown
                                width: topBlock.artSize
                                height: topBlock.artSize

                                Image {
                                    id: artImg
                                    anchors.fill: parent
                                    source: root.showArt ? root.artUrl : ""
                                    sourceSize: Qt.size(400, 400)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    visible: false
                                }

                                Rectangle {
                                    id: artMask
                                    anchors.fill: parent
                                    radius: root.portrait ? 16 : 10
                                    visible: false
                                    layer.enabled: true
                                }

                                MultiEffect {
                                    anchors.fill: parent
                                    source: artImg
                                    maskEnabled: true
                                    maskSource: artMask
                                    opacity: root.artOpacity / 100
                                }

                                // Blank stand-in while previewing in settings
                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.previewArt
                                    radius: root.portrait ? 16 : 10
                                    color: Theme.text
                                    opacity: 0.15 * root.artOpacity / 100
                                }
                            }

                            Column {
                                id: textCol
                                visible: mediaPanel.hasText
                                readonly property bool sameLine: !root.portrait && !root.artistBelow && root.showTitle && root.showArtist
                                x: root.portrait ? 0 : (topBlock.artSize > 0 ? topBlock.artSize + 12 : 0)
                                y: root.portrait
                                    ? (topBlock.artSize > 0 ? topBlock.artSize + 8 : 0)
                                    : (topBlock.height - height) / 2
                                width: topBlock.width - x
                                spacing: sameLine ? 2 : 6

                                Item {
                                    visible: root.showTitle
                                    width: parent.width
                                    height: titleText.implicitHeight

                                    Text {
                                        id: titleText
                                        width: textCol.sameLine ? parent.width / 2 - 5 : parent.width
                                        text: root.title || "Nothing playing"
                                        horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                                        elide: Text.ElideRight
                                        font.pixelSize: root.mediaTextSize
                                        font.bold: true
                                        color: root.themeColor(root.titleColor)
                                    }
                                    Text {
                                        visible: textCol.sameLine
                                        anchors.right: parent.right
                                        width: parent.width / 2 - 5
                                        text: root.artist || "No artist"
                                        horizontalAlignment: Text.AlignRight
                                        elide: Text.ElideLeft
                                        font.pixelSize: Math.max(6, root.mediaTextSize - 2)
                                        color: root.themeColor(root.artistColor)
                                        opacity: 0.65
                                    }
                                }

                                Text {
                                    visible: root.showArtist && !textCol.sameLine
                                    width: parent.width
                                    text: root.artist || "No artist"
                                    horizontalAlignment: root.portrait ? Text.AlignHCenter : Text.AlignLeft
                                    elide: Text.ElideRight
                                    font.pixelSize: Math.max(6, root.mediaTextSize - 2)
                                    color: root.themeColor(root.artistColor)
                                    opacity: 0.65
                                }
                            }
                        }

                        // visualizer (played part is brighter)
                        // Bar heights are the cava level (0-100) times the sensitivity setting,
                        // clamped to the visualizer height.
                        Item {
                            id: visualizer
                            visible: mediaPanel.barShown
                            width: parent.width
                            height: root.barHeight
                            readonly property real barWidth: Math.max(1, (width - root.barSpacing * (root.barCount - 1)) / root.barCount)

                            Repeater {
                                model: root.barCount
                                Rectangle {
                                    required property int index
                                    x: index * (visualizer.barWidth + root.barSpacing)
                                    width: visualizer.barWidth
                                    radius: Math.min(root.barRadius, width / 2)
                                    color: root.themeColor(root.barColor)
                                    opacity: (((index + 0.5) / root.barCount) <= root.shownProgress
                                              ? root.barOpacity : root.barDimOpacity) / 100
                                    height: Math.min(visualizer.height,
                                                     Math.max(3, ((root.bars[index] ?? 0) / 100)
                                                                 * (root.barSensitivity / 100) * visualizer.height))
                                    y: visualizer.height - height
                                    Behavior on height { NumberAnimation { duration: 60 } }
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                            }

                            // the dot, riding the bottom edge of the bars
                            Rectangle {
                                width: vizSeekArea.containsMouse || root.scrubbing ? 14 : 10
                                height: width
                                radius: width / 2
                                x: visualizer.width * root.shownProgress - width / 2
                                y: visualizer.height - height / 2 - 1.5
                                color: "transparent"
                                border.width: 1
                                border.color: root.themeColor(root.barColor)
                                opacity: 0.1
                                Behavior on width { NumberAnimation { duration: 100 } }
                            }

                            MouseArea {
                                id: vizSeekArea
                                anchors.fill: parent
                                anchors.topMargin: -4
                                anchors.bottomMargin: -6
                                enabled: mediaPanel.open && root.length > 0
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor

                                onPressed: mouse => {
                                    seekHold.stop()
                                    root.scrubbing = true
                                    root.updateSeek(mouse.x, width)
                                }
                                onPositionChanged: mouse => {
                                    if (root.scrubbing) root.updateSeek(mouse.x, width)
                                }
                                onReleased: root.endSeek()
                                onCanceled: { root.scrubbing = false; root.seekRatio = -1 }
                            }
                        }

                        Item {
                            id: seekBar
                            visible: mediaPanel.lineShown
                            width: parent.width
                            height: 14

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 4
                                radius: Math.min(root.barRadius, 2)
                                color: root.themeColor(root.barColor)
                                opacity: root.barDimOpacity / 100
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width * root.shownProgress
                                height: 4
                                radius: Math.min(root.barRadius, 2)
                                color: root.themeColor(root.barColor)
                                opacity: root.barOpacity / 100
                            }

                            // the dot
                            Rectangle {
                                width: seekArea.containsMouse || root.scrubbing ? 14 : 10
                                height: width
                                radius: width / 2
                                x: seekBar.width * root.shownProgress - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.themeColor(root.barColor)
                                Behavior on width { NumberAnimation { duration: 100 } }
                            }

                            MouseArea {
                                id: seekArea
                                anchors.fill: parent
                                anchors.topMargin: -4
                                anchors.bottomMargin: -4
                                enabled: mediaPanel.open && root.length > 0
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton   // right-click still opens settings
                                cursorShape: Qt.PointingHandCursor

                                onPressed: mouse => {
                                    seekHold.stop()
                                    root.scrubbing = true
                                    root.updateSeek(mouse.x, width)
                                }
                                onPositionChanged: mouse => {
                                    if (root.scrubbing) root.updateSeek(mouse.x, width)
                                }
                                onReleased: root.endSeek()
                                onCanceled: { root.scrubbing = false; root.seekRatio = -1 }
                            }
                        }
                        Item {
                            id: controlsRow
                            readonly property real cs: root.controlsSize / 100
                            visible: root.showControls || root.showQueue
                            width: parent.width
                            height: (mediaPanel.lineShown ? 36 : 44) * cs

                            Row {
                                visible: root.showControls
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: (mediaPanel.lineShown ? 0 : 5) * controlsRow.cs
                                spacing: 30 * controlsRow.cs

                                GlyphButton {
                                    text: "\udb81\udcae"
                                    font.pixelSize: Math.round(19 * controlsRow.cs)
                                    onClicked: root.mediaCmd("previous")
                                    onHoveredChanged: root.hoverTip = hovered ? "Previous track" : ""
                                }
                                GlyphButton {
                                    text: root.playing ? "\udb80\udfe4" : "\udb81\udc0a"
                                    font.pixelSize: Math.round(21 * controlsRow.cs)
                                    onClicked: root.mediaCmd("play-pause")
                                    onHoveredChanged: root.hoverTip = hovered ? (root.playing ? "Pause" : "Play") : ""
                                }
                                GlyphButton {
                                    text: "\udb81\udcad"
                                    font.pixelSize: Math.round(19 * controlsRow.cs)
                                    onClicked: root.mediaCmd("next")
                                    onHoveredChanged: root.hoverTip = hovered ? "Next track" : ""
                                }
                            }

                            GlyphButton {
                                visible: root.showQueue
                                bordered: false
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: (mediaPanel.lineShown ? 0 : 5) * controlsRow.cs
                                text: "\udb83\udcb8"
                                color: root.queueOpen ? Theme.accent : root.themeColor(root.controlsColor)
                                font.pixelSize: Math.round(19 * controlsRow.cs)
                                onClicked: root.toggleQueue()
                                onHoveredChanged: root.hoverTip = hovered ? (root.queueOpen ? "Hide queue" : "Show queue") : ""
                            }
                        }
                    }
                    // expands downward under the controls
                    Item {
                        id: queueBox
                        anchors { top: mediaCol.bottom; left: mediaCol.left; right: mediaCol.right }
                        height: root.queueOpen ? queueCol.implicitHeight + 10 : 0
                        opacity: root.queueOpen ? 1 : 0
                        clip: true
                        Behavior on height { NumberAnimation { duration: root.th.animMed; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: root.th.animMed } }

                        Column {
                            id: queueCol
                            y: 10
                            width: parent.width

                            Text {
                                visible: root.queue.length === 0
                                width: parent.width
                                text: root.queueNote
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                font.pixelSize: Math.max(6, root.mediaTextSize - 2)
                                color: root.themeColor(root.artistColor)
                                opacity: 0.65
                            }

                            Item {
                                id: queueList
                                readonly property int rowH: Math.max(40, root.mediaTextSize * 3)
                                property real dragY: 0
                                width: parent.width
                                height: root.queue.length * rowH

                                Repeater {
                                    model: root.queue
                                    Item {
                                        id: queueRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool held: root.dragFrom === index
                                        readonly property int slot: {
                                            var f = root.dragFrom, t = root.dragTo
                                            if (f < 0 || held) return index
                                            if (f < index && index <= t) return index - 1
                                            if (t <= index && index < f) return index + 1
                                            return index
                                        }
                                        width: queueList.width
                                        height: queueList.rowH
                                        y: held ? queueList.dragY : slot * queueList.rowH
                                        z: held ? 1 : 0
                                        Behavior on y {
                                            enabled: root.dragFrom >= 0 && !queueRow.held
                                            NumberAnimation { duration: 120 }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 8
                                            color: root.themeColor(root.titleColor)
                                            opacity: queueRow.held ? 0.15 : rowArea.containsMouse ? 0.08 : 0
                                        }

                                        Image {
                                            id: cover
                                            readonly property bool shown: root.showArt && queueRow.modelData.art !== ""
                                            x: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: shown
                                            opacity: root.artOpacity / 100
                                            width: shown ? queueList.rowH - 8 : 0
                                            height: queueList.rowH - 8
                                            source: shown ? queueRow.modelData.art : ""
                                            sourceSize: Qt.size(96, 96)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }

                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: cover.right
                                            anchors.leftMargin: cover.shown ? 10 : 4
                                            anchors.right: handle.left
                                            anchors.rightMargin: 8
                                            spacing: 2

                                            Text {
                                                width: parent.width
                                                text: queueRow.modelData.title
                                                textFormat: Text.PlainText
                                                elide: Text.ElideRight
                                                font.pixelSize: Math.max(6, root.mediaTextSize - 1)
                                                color: root.themeColor(root.titleColor)
                                            }
                                            Text {
                                                width: parent.width
                                                text: queueRow.modelData.artist
                                                textFormat: Text.PlainText
                                                elide: Text.ElideRight
                                                font.pixelSize: Math.max(6, root.mediaTextSize - 3)
                                                color: root.themeColor(root.artistColor)
                                                opacity: 0.65
                                            }
                                        }

                                        // click to play
                                        MouseArea {
                                            id: rowArea
                                            anchors.fill: parent
                                            anchors.rightMargin: handle.width
                                            enabled: root.queueOpen
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.playQueued(queueRow.index)
                                        }

                                        // drag to reorder
                                        Text {
                                            id: handle
                                            anchors.right: parent.right
                                            width: 28
                                            height: parent.height
                                            text: "≡"
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.pixelSize: 18
                                            color: root.themeColor(root.controlsColor)
                                            opacity: handleArea.containsMouse || queueRow.held ? 1 : 0.5

                                            MouseArea {
                                                id: handleArea
                                                property real grab: 0
                                                anchors.fill: parent
                                                enabled: root.queueOpen
                                                hoverEnabled: true
                                                preventStealing: true
                                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                                onPressed: mouse => {
                                                    var p = mapToItem(queueList, mouse.x, mouse.y)
                                                    grab = p.y - queueRow.index * queueList.rowH
                                                    queueList.dragY = queueRow.index * queueList.rowH
                                                    root.dragTo = queueRow.index
                                                    root.dragFrom = queueRow.index
                                                }
                                                onPositionChanged: mouse => {
                                                    if (!pressed) return
                                                    var p = mapToItem(queueList, mouse.x, mouse.y)
                                                    var max = (root.queue.length - 1) * queueList.rowH
                                                    queueList.dragY = Math.max(0, Math.min(max, p.y - grab))
                                                    root.dragTo = Math.round(queueList.dragY / queueList.rowH)
                                                }
                                                onReleased: {
                                                    var from = root.dragFrom, to = root.dragTo
                                                    root.dragFrom = -1
                                                    root.moveQueued(from, to)
                                                }
                                                onCanceled: root.dragFrom = -1
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- side tooltip ----
                Rectangle {
                    id: sideTip
                    readonly property real gap: 10
                    readonly property real cardW: mediaPanel.width * root.scaleFactor
                    readonly property real cardLeft: (scene.width - cardW) / 2 + root.offsetX
                    readonly property real shownW: width * root.scaleFactor
                    readonly property bool fitsRight: cardLeft + cardW + gap + shownW <= scene.width

                    width: tipText.implicitWidth + 24
                    height: tipText.implicitHeight + 16
                    x: cardLeft - gap - shownW >= 0 ? cardLeft - gap - shownW : cardLeft + cardW + gap
                    y: root.topGap + root.offsetY
                       + (mediaPanel.height - height) * root.scaleFactor / 2
                    transformOrigin: Item.TopLeft
                    scale: root.scaleFactor

                    radius: Math.min(root.cardRadius, 14)
                    color: root.solid(root.themeColor(root.mediaBgColor), root.bgOpacity)

                    visible: opacity > 0
                    opacity: root.showTips && root.showing && root.hovered && !root.dragging ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

                    Text {
                        id: tipText
                        anchors.centerIn: parent
                        font.pixelSize: 13
                        color: Theme.textDim
                        text: root.hoverTip !== "" ? root.hoverTip
                            : "RMB  settings\nMMB  freeze tilt\nDrag  to move"
                    }
                }

                // ---- tools bar under the card: pin ----
                Item {
                    id: tools
                    width: mediaPanel.width
                    height: root.toolsHeight
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: root.offsetX
                    anchors.top: parent.top
                    anchors.topMargin: root.topGap + root.offsetY + mediaPanel.height * root.scaleFactor
                    transformOrigin: Item.Top
                    scale: root.scaleFactor
                    visible: opacity > 0
                    opacity: (root.showing && (root.hovered || root.dragging)) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: root.fadeMs } }

                    HoverHandler { id: toolsHover; enabled: root.showing }

                    FooterButton {
                        id: pinButton
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26
                        radius: 8
                        color: root.pinnedHere ? Theme.alpha(Theme.accent, 0.18)
                             : hovered ? Theme.alpha(Theme.text, 0.12)
                             : "transparent"
                        label: "\uDB81\uDC03"
                        fontSize: 17
                        active: root.pinnedHere
                        opacity: (hovered || root.pinnedHere) ? 1 : 0.55
                        onClicked: root.togglePinned()
                        onHoveredChanged: root.hoverTip = hovered
                            ? (root.pinnedHere ? "Unpin (allow auto-hide)"
                               : root.pinToWorkspace ? "Pin to this workspace"
                               : "Pin open (disable auto-hide)") : ""
                    }
                }
            }
        }
    }

    LazyLoader {
        active: root.windowPinned

        FloatingWindow {
            title: "mediaosd"
            color: "transparent"
            implicitWidth: Math.ceil(root.cardW() * root.scaleFactor)
            implicitHeight: Math.ceil(root.cardH * root.scaleFactor)
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: root.windowPinned = false
            // Open at the same spot as the OSD card.
            Timer {
                interval: 200            // give Hyprland time to map the window
                running: true
                onTriggered: root.moveWindow(root.focusedScreen())
            }

            Item {
                id: pinHost
                anchors.fill: parent
                Component.onCompleted: root.windowHost = pinHost
                Component.onDestruction: root.windowHost = null
                HoverHandler { id: pinHover }

                FooterButton {
                    z: 10
                    anchors { top: parent.top; right: parent.right; margins: 4 }
                    width: 22; height: 22
                    label: "\uDB81\uDC03"
                    fontSize: 14
                    active: true
                    opacity: pinHover.hovered ? 1 : 0
                    onClicked: root.togglePinned()
                }
            }
        }
    }
    // ---- components --------------------------------------------------------

    component OsdCard: Rectangle {
        id: card
        property bool open: false
        property var host: root
        property real xOffset: 0
        property real yOffset: 0
        property real cardScale: 1
        property bool dim: false             // OSD switched off, shown only for the settings preview
        readonly property bool hovered: cardHover.hovered

        color: host.solid(host.themeColor(host.mediaBgColor), host.bgOpacity)
        border.width: host.borderWidth
        border.color: host.fade(host.themeColor(host.mediaBorderColor), host.borderOpacity)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: xOffset
        anchors.top: parent.top
        anchors.topMargin: host.topGap + yOffset
        transformOrigin: Item.Top
        opacity: open ? (dim ? 0.4 : 1) : 0
        visible: opacity > 0
        scale: (open ? 1 : 0.9) * cardScale

        Behavior on opacity { NumberAnimation { duration: host.fadeMs } }
        Behavior on scale { NumberAnimation { duration: host.fadeMs; easing.type: Easing.OutCubic } }

        // ---- tilt ----
        property real liveX: 0
        property real liveY: 0
        readonly property real poseX: host.tiltFrozen ? host.tiltPosX : liveX
        readonly property real poseY: host.tiltFrozen ? host.tiltPosY : liveY

        function toggleFreeze() {
            if (!host.tiltFrozen) { host.tiltPosX = liveX; host.tiltPosY = liveY }
            host.tiltFrozen = !host.tiltFrozen
            host.saveState()
        }

        transform: [
            Rotation {
                origin.x: card.width / 2; origin.y: card.height / 2
                axis { x: 1; y: 0; z: 0 }
                angle: -card.poseY * card.host.tiltStrength
                Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
            },
            Rotation {
                origin.x: card.width / 2; origin.y: card.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: card.poseX * card.host.tiltStrength
                Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
            }
        ]

        HoverHandler {
            id: cardHover
            enabled: card.open
            onPointChanged: {
                // hold still while dragging or seeking so the pointer math doesn't wobble
                if (!hovered || card.host.dragging || card.host.winDragging
                        || card.host.scrubbing || card.host.dragFrom >= 0) return
                card.liveX = Math.max(-0.5, Math.min(0.5, point.position.x / card.width - 0.5))
                card.liveY = Math.max(-0.5, Math.min(0.5, point.position.y / card.height - 0.5))
            }
            onHoveredChanged: if (!hovered) { card.liveX = 0; card.liveY = 0 }
        }

        TapHandler {
            enabled: card.open
            acceptedButtons: Qt.MiddleButton
            onTapped: card.toggleFreeze()
        }

        // scroll anywhere on the card changes the volume
        WheelHandler {
            enabled: card.open
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => host.scrollVolume(e.angleDelta.y)
        }
    }

    component FooterButton: Rectangle {
        id: fb
        property string label: ""
        property int fontSize: 11
        property bool active: false
        readonly property bool hovered: fbArea.containsMouse
        signal clicked()

        width: 16; height: 16; radius: 6
        color: Theme.bg
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            anchors.centerIn: parent
            text: fb.label
            font.family: "Symbols Nerd Font"
            font.pixelSize: fb.fontSize
            font.bold: true
            color: fb.active ? Theme.accent : (fb.hovered ? Theme.text : Theme.textDim)
        }

        MouseArea {
            id: fbArea
            anchors.fill: parent
            anchors.margins: -4          // slightly larger click target than the visible button
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fb.clicked()
        }
    }

    component GlyphButton: Text {
        id: gb
        readonly property bool hovered: gbArea.containsMouse
        property real ringSize: 32 * root.controlsSize / 100   // same circle for every button
        signal clicked()
        property bool bordered: root.controlsBorder
        font.family: "Symbols Nerd Font"
        color: root.themeColor(root.controlsColor)
        opacity: (hovered ? 1 : 0.8) * root.controlsOpacity / 100
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        // Always the ring-sized box so the glyph sits in the same spot with or without the border.
        width: ringSize
        height: ringSize
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Rectangle {
            visible: gb.bordered && root.controlsBorder
            anchors.centerIn: parent
            width: gb.ringSize
            height: gb.ringSize
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: gb.color
        }

        MouseArea {
            id: gbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: gb.clicked()
        }
    }

    // Fill the card with this to make the whole card draggable.
    component DragArea: MouseArea {
        id: da
        property var host: root
        property Item scene
        property var grid
        property real pressX: 0; property real pressY: 0; property real startX: 0; property real startY: 0

        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: host.dragging || host.winDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        function finish() {
            if (!host.dragging && !host.winDragging) return
            host.dragging = false
            host.winDragging = false
            host.saveState()
        }

        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                host.openSettings()
                return
            }
            if (host.windowPinned) {
                var local = da.mapToItem(null, mouse.x, mouse.y)
                host.startWindowDrag(local.x, local.y)
                return
            }
            var p = da.mapToItem(da.scene, mouse.x, mouse.y)
            pressX = p.x; pressY = p.y
            startX = host.offsetX; startY = host.offsetY
            host.dragging = true
        }
        onPositionChanged: mouse => {
            if (!host.dragging) return
            var p = da.mapToItem(da.scene, mouse.x, mouse.y)
            var x = startX + (p.x - pressX), y = startY + (p.y - pressY)
            if (da.grid) {
                var w = da.width * host.scaleFactor, h = da.height * host.scaleFactor
                var base = host.topGap + h / 2 - da.scene.height / 2
                var s = da.grid.snap(x, base + y, w, h)
                x = s.x
                y = s.y - base
            }
            host.setPosition(x, y)
        }
        onReleased: finish()
        onCanceled: finish()
        onDoubleClicked: mouse => {
            if (mouse.button !== Qt.LeftButton) return
            host.resetPos()
            if (host.windowPinned) host.moveWindow(host.focusedScreen())
        }
    }
}