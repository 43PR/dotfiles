import qs.modules.osd
import qs.components
import qs.services
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import QtQuick.Shapes
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
Scope {
    id: root
    readonly property var defaults: ({
        position: "left", style: "strip", thickness: 22, margin: 4, insetH: 5, insetV: 5,
        reserveSpace: true, noReserve: "top,bottom", allScreens: true, dragModules: true, autoFit: true,
        scale: 1, barScale: 1, bgOpacity: 0.45, syncOpacity: true, border: true, borderOpacity: 0.3, radius: 15, calRadius: 15, calScale: 0.9,
        tooltips: true, tooltipHints: true, tooltipBorder: false, tipDelay: 450, tooltipScale: 0.85,
        modPad: 0, islandGap: 4, wsDot: 15, wsGap: 10, wsScroll: true, wsStyle: "minimal",
        wsTextScale: 1.35, wsText: true,
        tasksScale: 1, tasksGap: 2, tasksColor: "accent",
        statsRing: true, statsNumbers: false, statsPercent: false, statsIcons: false, statsScale: 1, statsBorder: false, statsRadius: 24, statsGap: 0, statsWarn: 85, tempWarn: 85, batLowPct: 15,
        batNumber: false, batPercent: false, batRing: true, batLabel: false, batScale: 1,
        volStep: 5, volMax: 100, volScale: 1, volNumber: false, volPercent: false, volRing: true, volLabel: false,
        trayArrowScale: 1, lightIcons: "star", brightStep: 5, nightStep: 100, brightRing: true, nightRing: true,
        clock24: true, clockScale: 1, clockBold: true, dateBold: false, clockSeconds: false, clockPadHour: true, clockAmPm: true, clockDate: true, clockDay: true, clockDot: true, clockDivider: "dot", clockDayOnly: false, clockCase: "normal", dateOrder: "md", weekMonday: true,
        weatherIcon: true, weatherF: false, weatherCity: "", weatherCase: "normal", weatherSymbol: true, weatherNumber: false,
        mediaMaxW: 80, mediaScroll: true, mediaMusicOnly: true, mediaStyle: "text", mediaIcon: "state", hoverFx: "dot",
        mediaVizBars: 10, mediaVizWidth: 40, mediaVizDot: 2, mediaVizHeight: 11, mediaVizSens: 100, mediaVizRound: true, mediaVizFade: true,
        stripCorner: "tab", stripAngle: 18, stripRadius: 11, stripFlare: 14, stripDivide: "wings", stripPad: 3, stripFrame: true, frameRadius: 13, frameMargin: 4, borderWidth: 1,
        posTop: 0, posBottom: 0, posLeft: 0, posRight: 0,
        clockPrimary: "calendar", clockSecondary: "settings", clockTertiary: "barsettings",
        settingsPrimary: "settings", settingsSecondary: "barsettings", settingsTertiary: "none",
        hidden: "settings,netspeed,net,gputemp,night,bright,tasks",
        startMods: "cputemp,cpu,gpu,ram,tasks,tray,ws,gputemp",
        midLeftMods: "",
        centerMods: "clock,weather",
        midRightMods: "",
        endMods: "media,volume,battery,net,bt,notif,launcher,power,bright,night,settings,netspeed",
        layout: "{\"top\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"clock,weather,tasks\",\"midRight\":\"\",\"end\":\"\"},\"right\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"\"},\"bottom\":{\"start\":\"\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"\"},\"left\":{\"start\":\"cpu,gpu,ram,cputemp,tray,ws,gputemp\",\"midLeft\":\"\",\"center\":\"\",\"midRight\":\"\",\"end\":\"volume,battery,media,net,bt,notif,launcher,power,bright,night,settings,netspeed\"}}"
    })
    readonly property var positions: ["top", "right", "bottom", "left"]
    readonly property var styles: ["floating", "joined", "strip", "islands"]
    readonly property var sections: ["start", "midLeft", "center", "midRight", "end"]
    required property string edge
    readonly property var config: cfg
    Component.onCompleted: { if (root.edge === "top") BluetoothState.init(); }
    FileView {
        id: cfgFile; path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"; printErrors: false
        watchChanges: true
        onFileChanged: { if (BarBus.dragging) reloadLater.restart(); else reload(); }
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }
        adapter: JsonAdapter {
            id: cfg; property string position: root.defaults.position; property string style: root.defaults.style
            property int thickness: root.defaults.thickness; property int margin: root.defaults.margin
            property int insetH: root.defaults.insetH; property int insetV: root.defaults.insetV
            property bool reserveSpace: root.defaults.reserveSpace; property string noReserve: root.defaults.noReserve; property bool allScreens: root.defaults.allScreens
            property bool dragModules: root.defaults.dragModules; property bool autoFit: root.defaults.autoFit
            property real scale: root.defaults.scale
            property real barScale: root.defaults.barScale; property real bgOpacity: root.defaults.bgOpacity
            property bool syncOpacity: root.defaults.syncOpacity
            property bool border: root.defaults.border; property real borderOpacity: root.defaults.borderOpacity
            property int radius: root.defaults.radius; property int calRadius: root.defaults.calRadius
            property real calScale: root.defaults.calScale; property bool tooltips: root.defaults.tooltips
            property bool tooltipHints: root.defaults.tooltipHints
            property bool tooltipBorder: root.defaults.tooltipBorder; property int tipDelay: root.defaults.tipDelay
            property real tooltipScale: root.defaults.tooltipScale; property int modPad: root.defaults.modPad; property int islandGap: root.defaults.islandGap
            property int wsDot: root.defaults.wsDot; property int wsGap: root.defaults.wsGap
            property bool wsScroll: root.defaults.wsScroll; property string wsStyle: root.defaults.wsStyle
            property real wsTextScale: root.defaults.wsTextScale; property bool wsText: root.defaults.wsText
            property real tasksScale: root.defaults.tasksScale; property int tasksGap: root.defaults.tasksGap
            property string tasksColor: root.defaults.tasksColor; property bool statsRing: root.defaults.statsRing
            property bool statsNumbers: root.defaults.statsNumbers
            property bool statsPercent: root.defaults.statsPercent; property bool statsIcons: root.defaults.statsIcons
            property real statsScale: root.defaults.statsScale; property bool statsBorder: root.defaults.statsBorder
            property int statsRadius: root.defaults.statsRadius; property int statsGap: root.defaults.statsGap
            property int statsWarn: root.defaults.statsWarn; property int tempWarn: root.defaults.tempWarn
            property int batLowPct: root.defaults.batLowPct; property bool batNumber: root.defaults.batNumber
            property bool batPercent: root.defaults.batPercent; property bool batRing: root.defaults.batRing
            property bool batLabel: root.defaults.batLabel; property bool volRing: root.defaults.volRing
            property bool volLabel: root.defaults.volLabel; property int volStep: root.defaults.volStep
            property int volMax: root.defaults.volMax; property real volScale: root.defaults.volScale; property real batScale: root.defaults.batScale; property bool volNumber: root.defaults.volNumber
            property bool volPercent: root.defaults.volPercent; property int brightStep: root.defaults.brightStep
            property int nightStep: root.defaults.nightStep; property bool brightRing: root.defaults.brightRing
            property real trayArrowScale: root.defaults.trayArrowScale
            property bool nightRing: root.defaults.nightRing; property string lightIcons: root.defaults.lightIcons
            property real clockScale: root.defaults.clockScale; property bool clockBold: root.defaults.clockBold; property bool dateBold: root.defaults.dateBold; property bool clock24: root.defaults.clock24; property bool clockSeconds: root.defaults.clockSeconds
            property bool clockPadHour: root.defaults.clockPadHour; property bool clockAmPm: root.defaults.clockAmPm
            property bool clockDate: root.defaults.clockDate
            property bool clockDot: root.defaults.clockDot
            property string clockDivider: root.defaults.clockDivider
            property bool clockDayOnly: root.defaults.clockDayOnly
            property bool clockDay: root.defaults.clockDay; property string clockCase: root.defaults.clockCase
            property string dateOrder: root.defaults.dateOrder; property bool weekMonday: root.defaults.weekMonday
            property string clockPrimary: root.defaults.clockPrimary
            property string clockSecondary: root.defaults.clockSecondary
            property string clockTertiary: root.defaults.clockTertiary
            property string settingsPrimary: root.defaults.settingsPrimary
            property string settingsSecondary: root.defaults.settingsSecondary
            property string settingsTertiary: root.defaults.settingsTertiary
            property bool weatherIcon: root.defaults.weatherIcon; property bool weatherF: root.defaults.weatherF
            property string weatherCity: root.defaults.weatherCity; property string weatherCase: root.defaults.weatherCase
            property bool weatherSymbol: root.defaults.weatherSymbol
            property bool weatherNumber: root.defaults.weatherNumber
            property int mediaMaxW: root.defaults.mediaMaxW; property bool mediaScroll: root.defaults.mediaScroll
            property bool mediaMusicOnly: root.defaults.mediaMusicOnly
            property string mediaStyle: root.defaults.mediaStyle
            property string mediaIcon: root.defaults.mediaIcon
            property int mediaVizBars: root.defaults.mediaVizBars
            property int mediaVizWidth: root.defaults.mediaVizWidth
            property int mediaVizDot: root.defaults.mediaVizDot
            property int mediaVizHeight: root.defaults.mediaVizHeight
            property int mediaVizSens: root.defaults.mediaVizSens
            property bool mediaVizRound: root.defaults.mediaVizRound
            property bool mediaVizFade: root.defaults.mediaVizFade
            property string hoverFx: root.defaults.hoverFx
            property string stripCorner: root.defaults.stripCorner
            property int stripAngle: root.defaults.stripAngle
            property int stripRadius: root.defaults.stripRadius
            property int stripFlare: root.defaults.stripFlare
            property string stripDivide: root.defaults.stripDivide
            property int stripPad: root.defaults.stripPad
            property bool stripFrame: root.defaults.stripFrame
            property int frameRadius: root.defaults.frameRadius; property int frameMargin: root.defaults.frameMargin
            property real borderWidth: root.defaults.borderWidth
            property real posTop: root.defaults.posTop; property real posBottom: root.defaults.posBottom
            property real posLeft: root.defaults.posLeft; property real posRight: root.defaults.posRight
            property string hidden: root.defaults.hidden; property string startMods: root.defaults.startMods
            property string midLeftMods: root.defaults.midLeftMods
            property string centerMods: root.defaults.centerMods
            property string midRightMods: root.defaults.midRightMods; property string endMods: root.defaults.endMods
            property string layout: root.defaults.layout
        }
    }
    Scope {
        id: mq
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
        function isMusic(p) {
            const name = (p.dbusName ?? "").replace("org.mpris.MediaPlayer2.", "").split(".")[0].toLowerCase();
            if (musicPlayers.indexOf(name) >= 0) return true;
            if (browserPlayers.indexOf(name) < 0) return false;
            if ((p.trackAlbum ?? "") !== "") return true;
            const u = String((p.metadata ?? {})["xesam:url"] ?? "").toLowerCase();
            return musicSites.some(s => u.indexOf(s) >= 0);
        }
        readonly property var livePlayer: {
            const all = Mpris.players.values;
            const ps = cfg.mediaMusicOnly ? all.filter(p => isMusic(p)) : all;
            return ps.find(p => p.isPlaying)
                ?? ps.find(p => (p.trackTitle ?? "") !== "")
                ?? ps[0] ?? null;
        }
        readonly property bool livePlaying: livePlayer !== null && livePlayer.isPlaying
        property bool playing: false
        onLivePlayingChanged: { if (livePlaying) { playTimer.stop(); playing = true; } else playTimer.restart(); }
        Timer { id: playTimer; interval: 400; onTriggered: mq.playing = false }
        readonly property string liveTitle: livePlayer
            ? ((livePlayer.trackArtist ? livePlayer.trackArtist + " - " : "") + (livePlayer.trackTitle ?? ""))
            : ""
        readonly property bool liveOk: livePlayer !== null && (livePlayer.trackTitle ?? "") !== ""

        // What the bar actually shows: updates instantly, clears only after a short grace period
        property var player: null
        property bool held: false
        property string title: ""
        function sync() {
            if (liveOk) { hideTimer.stop(); held = true; player = livePlayer; title = liveTitle; }
            else if (!hideTimer.running && held) hideTimer.start();
        }
        onLivePlayerChanged: sync()
        onLiveTitleChanged: sync()
        onLiveOkChanged: sync()
        Component.onCompleted: { sync(); playing = livePlaying; }
        Timer { id: hideTimer; interval: 4000; onTriggered: { mq.held = false; mq.player = null; mq.title = ""; } }
        readonly property string glyph: cfg.mediaIcon === "music" ? "\uec1b"
                                        : playing ? "\uead1" : "\ueb2c"
        readonly property string text: title
        readonly property int maxW: cfg.mediaMaxW          // from the slider
        readonly property bool scrollOn: cfg.mediaScroll   // from the toggle
        readonly property int gap: 20
        readonly property int step: 1
        readonly property int interval: 33
        readonly property int holdMs: 2500

        readonly property real textW: measure.implicitWidth
        readonly property bool animating: root.hosts("media") && cfg.mediaStyle === "text" && scrollOn && playing && textW > maxW

        // minimal dots: real audio levels (5 bands, 0..1), cava runs only while needed
        property var levels: []
        readonly property bool cavaOn: root.barVisible && root.hosts("media")
                                       && cfg.mediaStyle === "minimal" && playing
        onCavaOnChanged: if (!cavaOn) levels = []
        // cava is restarted when the bar count changes (its config is rewritten on start)
        property bool cavaPaused: false
        Timer { id: cavaResume; interval: 350; onTriggered: mq.cavaPaused = false }
        Connections {
            target: cfg
            function onMediaVizBarsChanged() { if (mq.cavaOn) { mq.cavaPaused = true; cavaResume.restart() } }
        }
        Process {
            running: mq.cavaOn && !mq.cavaPaused
            command: [
                "sh", "-c",
                "printf '%s\\n' " +
                "'[general]' 'bars = " + cfg.mediaVizBars + "' 'framerate = 30' " +
                "'[smoothing]' 'noise_reduction = 20' 'monstercat = 0' " +
                "'[input]' 'method = pipewire' " +
                "'[output]' 'method = raw' 'raw_target = /dev/stdout' " +
                "'data_format = ascii' 'ascii_max_range = 100' " +
                "'bar_delimiter = 59' 'frame_delimiter = 10' " +
                "> /tmp/quickshell-bar-cava.conf && exec cava -p /tmp/quickshell-bar-cava.conf"
            ]
            stdout: SplitParser {
                onRead: data => {
                    const n = cfg.mediaVizBars;
                    const p = data.split(";"), out = new Array(n);
                    for (let i = 0; i < n; i++) out[i] = (parseInt(p[i]) || 0) / 100;
                    mq.levels = out;
                }
            }
        }

        property int x: 0
        property bool hold: true

        Item {
            visible: false
            Text {
                id: measure
                text: mq.text
                font.family: Theme.fontFamily
                font.pixelSize: root.sz.mq
            }
        }

        onAnimatingChanged: { x = 0; hold = true; }
        onTitleChanged: { x = 0; hold = true; }
        onMaxWChanged: { x = 0; hold = true; }

        Timer {
            interval: mq.holdMs
            repeat: false
            running: mq.animating && mq.hold
            onTriggered: mq.hold = false
        }
        Timer {
            interval: mq.interval
            repeat: true
            running: mq.animating && !mq.hold
            onTriggered: {
                mq.x -= mq.step;
                if (mq.x <= -(mq.textW + mq.gap)) {
                    mq.x = 0;
                    mq.hold = true;
                }
            }
        }
    }
    Timer { id: reloadLater; interval: 250; onTriggered: { if (BarBus.dragging) restart(); else cfgFile.reload(); } }
    Timer { id: saveTimer; interval: 300; onTriggered: cfgFile.writeAdapter() }
    function save() { saveTimer.restart(); }
    function resetSettings() { for (const k in defaults) cfg[k] = defaults[k]; }
    readonly property bool modified: Object.keys(defaults).some(k => cfg[k] !== defaults[k])
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property bool strip: cfg.style === "strip"; readonly property bool islands: cfg.style === "islands"
    readonly property bool joined: cfg.style === "joined" || cfg.style === "strip"
    readonly property bool stripSplit: strip && (cfg.stripDivide === "sections" || cfg.stripDivide === "wings")
    readonly property bool stripSections: stripSplit
    readonly property bool shaped: strip && (cfg.stripCorner !== "square" || stripSplit)
    readonly property real bs: cfg.barScale

    // screen frame + strip tabs live in ScreenFrame.qml
    readonly property ScreenFrame fg: ScreenFrame { bar: root }
    readonly property bool frameOn: fg.frameOn

    readonly property int baseThick: Math.round((vertical ? cfg.thickness + 12 : cfg.thickness) * bs)
    // Auto fit in strip mode: extra thickness so icons/text keep clear of the border line
    readonly property int stripFit: cfg.autoFit && strip ? Math.round(baseThick * 0.40) : 0
    readonly property int panelThick: baseThick + stripFit
    // Auto fit: spacing to the screen edge and between islands, derived from bar thickness and style.
    // End insets (insetH / insetV) are never touched by auto fit.
    readonly property int fitGap: strip ? 0 : Math.round(baseThick * (islands ? 0.25 : 0.30))
    readonly property int effEdge: strip ? fg.margin : (cfg.autoFit ? fitGap : Math.round(cfg.margin * bs))
    readonly property int effGap: strip || cfg.autoFit ? 0 : Math.round(6 * bs)
    readonly property int alongMargin: strip || islands ? 0
        : (cfg.autoFit ? fitGap : Math.round(14 * bs))
    readonly property int barInset: vertical ? cfg.insetV : cfg.insetH
    readonly property int modPadPx: Math.round(cfg.modPad * bs)
    readonly property int islandGapPx: cfg.autoFit ? fitGap : Math.round(cfg.islandGap * bs)
    readonly property var selfPadded: ["cpu", "ram", "gpu", "cputemp", "gputemp", "ws", "tasks", "clock", "media"]

    readonly property int wsBoxPx: Math.max(3, Math.round(cfg.wsDot * bs))
    readonly property int wsGapPx: Math.round(cfg.wsGap * bs)
    readonly property real barRadius: strip ? 0 : cfg.radius
    readonly property color bgColor: Qt.alpha(Theme.bg, cfg.syncOpacity ? Theme.bgAlpha : cfg.bgOpacity)
    readonly property color borderColor: Qt.alpha(IconTune.color("*", "ringArc"), cfg.borderOpacity)
    readonly property real borderPx: cfg.border ? (cfg.borderWidth > 0 ? cfg.borderWidth : defaults.borderWidth) : 0
    function s(n) { return Math.round(n * cfg.scale * cfg.barScale); }
    // IconTune values plus the global offsets from the Bar settings page
    function tune(id, vert, variant) {
        const t = IconTune.resolve(id, vert, variant, vert && root.edge === "right");
        const p = root.edge === "top" ? cfg.posTop : root.edge === "bottom" ? cfg.posBottom
                : root.edge === "left" ? cfg.posLeft : cfg.posRight;
        const ix = vert ? p : 0, iy = vert ? 0 : p;
        const tx = ix, ty = iy;
        // modules whose icon is drawn as text in the icon font (notif, power, wall, settings)
        const glyphAsText = !!(defMap[id] && defMap[id].g);
        t.iconX += ix; t.iconY += iy;
        if (t.ringIconY !== null) t.ringIconY += iy;
        t.textX += glyphAsText ? ix : tx;
        t.textY += glyphAsText ? iy : ty;
        return t;
    }
    readonly property var sz: ({
        stat: s(12), clock: s(12), mq: s(12),
        icon: s(16), batText: s(12), power: s(16), taskIcon: s(18)
    })
    readonly property int sizeIconGap: Math.round(12 * bs); readonly property int iconYOffset: 1
    readonly property int taskIconPx: Math.max(8, Math.min(Math.round(sz.taskIcon * cfg.tasksScale), panelThick - 2))
    readonly property int taskGapPx: Math.round(cfg.tasksGap * bs)
    readonly property int trayIconPx: Math.max(8, Math.round(taskIconPx * IconTune.resolve("tray", vertical).trayScale))
    readonly property bool hasTray: SystemTray.items.values.some(i => i.status !== Status.Passive)
    readonly property int trayEdge: vertical ? (root.edge === "left" ? Edges.Right : Edges.Left)
    : (root.edge === "top" ? Edges.Bottom : Edges.Top)
    function trayChevron(flip) {
        const down = trayEdge === Edges.Bottom, up = trayEdge === Edges.Top, right = trayEdge === Edges.Right;
        if (flip) return down ? "\uf077" : up ? "\uf078" : right ? "\uf053" : "\uf054";
        return down ? "\uf078" : up ? "\uf077" : right ? "\uf054" : "\uf053";
    }
    function trayHostOf(item) {
        let p = item;
        while (p) {
            if (p.isTrayHost === true) return p;
            p = p.parent;
        }
        return null;
    }
    function cornerBusy(nb) {
        const sec = (root.edge === "top" || root.edge === "left") ? "start" : "end";
        if (!layout[nb][sec].some(id => modVisible(id))) return false;
        // Screen frame: a horizontal bar's corner module keeps the corner, and the vertical bar
        // ends above / below it. Only the vertical bar ever moves aside, so the two never both
        // give up the corner (which squeezed the curve) and the module is placed by its inset alone.
        if (fg.frameMode && !vertical) return false;
        // reserve the corner only if the two bars' modules could really collide there:
        // the neighbour's first module must start inside this bar's thickness, and this bar's
        // first module inside the neighbour's thickness (end insets push them out of the corner)
        const nbInset = (nb === "left" || nb === "right") ? cfg.insetV : cfg.insetH;
        return nbInset < thickFor(root.edge) && barInset < thickFor(nb);
    }
    function edgeMargin(side) {
        if (root.edge === side) return effEdge;
        const alongBar = vertical ? (side === "top" || side === "bottom")
                                  : (side === "left" || side === "right");
        if (!alongBar) return 0;
        return alongMargin + (cornerBusy(side) ? thickFor(side) : 0);
    }
    function snapStep(cur, step, dir) {
        return dir > 0 ? (Math.floor(cur / step) + 1) * step : (Math.ceil(cur / step) - 1) * step;
    }
    function desktopEntry(appId) {
        const id = appId ?? "";
        try {
            return DesktopEntries.heuristicLookup(id)
                ?? DesktopEntries.heuristicLookup(id.toLowerCase())
                ?? DesktopEntries.byId(id)
                ?? DesktopEntries.byId(id.toLowerCase());
        } catch (e) { return null; }
    }
    function iconFor(appId) {
        const id = appId ?? "";
        const low = id.toLowerCase();
        const cands = [];
        const add = c => { if (c && cands.indexOf(c) < 0) cands.push(c); };
        const entry = desktopEntry(id);
        if (entry) {
            add(entry.icon);
            add(entry.id);
            add((entry.id ?? "").toLowerCase());
        }
        add(id);
        add(low);
        add(low.replace(/\s+/g, "-"));
        add(low.replace(/[._\s]+/g, "-"));
        const parts = low.split(".");
        if (parts.length > 1) {
            add(parts[parts.length - 1]);
            add(parts.slice(-2).join("-"));
        }
        const dash = low.split("-");
        if (dash.length > 1) add(dash[0]);
        for (const c of cands) {
            if (c.startsWith("/")) return "file://" + c;
            if (c.startsWith("file://") || c.startsWith("image://")) return c;
            const p = Quickshell.iconPath(c, true);
            if (p !== "") return p;
        }
        return Quickshell.iconPath("application-x-executable", true)
            || Quickshell.iconPath("application-default-icon", true)
            || Quickshell.iconPath("image-missing");
    }
    function appName(appId) {
        const entry = desktopEntry(appId);
        return entry && entry.name ? entry.name : (appId ?? "");
    }
    function pad2(n) { return String(n).padStart(2, "0"); }
    function dividerChar() { return cfg.clockDivider === "bar" ? "|" : "\u2022"; }
    function applyCase(v) {
        return cfg.clockCase === "upper" ? v.toUpperCase()
             : cfg.clockCase === "lower" ? v.toLowerCase() : v;
    }
    function hourText(d) {
        const h = cfg.clock24 ? d.getHours() : (d.getHours() % 12 || 12);
        return cfg.clockPadHour ? pad2(h) : String(h);
    }
    function ampmText(d) { return applyCase(d.getHours() >= 12 ? "PM" : "AM"); }
    function dayText(d) { return applyCase(Qt.formatDate(d, "ddd")); }
    function clockParts(d) {
        const p = [hourText(d), pad2(d.getMinutes())];
        if (cfg.clockSeconds) p.push(pad2(d.getSeconds()));
        return p;
    }
    function clockText(d) {
        const t = clockParts(d).join(":");
        return cfg.clock24 || !cfg.clockAmPm ? t : t + " " + ampmText(d);
    }
    // rich version: seconds drawn at half size
    readonly property real secScale: 0.8
    function clockRichTime(d) {
        const half = Math.max(4, Math.round(sz.clock * cfg.clockScale * secScale));
        const p = [hourText(d), pad2(d.getMinutes())];
        let t = p.join(":");
        if (cfg.clockSeconds)
            t += ":<span style='font-size:" + half + "px; font-weight:normal'>" + pad2(d.getSeconds()) + "</span>";
        return cfg.clock24 || !cfg.clockAmPm ? t : t + " " + ampmText(d);
    }
    function clockRichTimeV(d) {
        const half = Math.max(4, Math.round(sz.clock * cfg.clockScale * secScale));
        const p = [hourText(d), pad2(d.getMinutes())];
        if (cfg.clockSeconds)
            p.push("<span style='font-size:" + half + "px; font-weight:normal'>" + pad2(d.getSeconds()) + "</span>");
        if (!cfg.clock24 && cfg.clockAmPm) p.push(ampmText(d));
        return p.join("<br/>");
    }
    function clockVText(d) {
        const p = clockParts(d);
        if (!cfg.clock24 && cfg.clockAmPm) p.push(ampmText(d));
        return p.join("\n");
    }
    function clockBarText(d) {
        const t = clockText(d);
        if (!cfg.clockDate) return t;
        const sep = cfg.clockDot ? "  \u2022  " : "  ";
        const date = cfg.clockDayOnly
            ? (cfg.clockDay ? dayText(d) + " " : "") + Qt.formatDate(d, "dd")
            : (cfg.clockDay ? dayText(d) + ", " : "")
              + Qt.formatDate(d, cfg.dateOrder === "md" ? "MM/dd" : "dd/MM");
        return t + sep + date;
    }
    function clockBarVText(d) {
        const t = clockVText(d);
        if (!cfg.clockDate) return t;
        const dd = Qt.formatDate(d, "dd"), mm = Qt.formatDate(d, "MM");
        const date = cfg.clockDayOnly ? dd
                   : (cfg.dateOrder === "md" ? mm + "\n" + dd : dd + "\n" + mm);
        return t + (cfg.clockDot ? "\n\u2022\n" : "\n") + (cfg.clockDay ? dayText(d) + "\n" : "") + date;
    }
    readonly property bool batTest: BarBus.batTest
    function bold(on, s) { return on ? "<b>" + s + "</b>" : s; }
    function clockRichText(d) {
        const t = bold(cfg.clockBold, clockRichTime(d));
        if (!cfg.clockDate) return t;
        const sep = cfg.clockDot ? "&nbsp;" + dividerChar() + "&nbsp;" : "&nbsp;&nbsp;";
        const date = cfg.clockDayOnly
            ? (cfg.clockDay ? dayText(d) + " " : "") + Qt.formatDate(d, "dd")
            : (cfg.clockDay ? dayText(d) + ", " : "")
              + Qt.formatDate(d, cfg.dateOrder === "md" ? "MM/dd" : "dd/MM");
        return t + sep + bold(cfg.dateBold, date);
    }
    function clockRichV(d) {
        const t = bold(cfg.clockBold, clockRichTimeV(d));
        if (!cfg.clockDate) return t;
        const dd = Qt.formatDate(d, "dd"), mm = Qt.formatDate(d, "MM");
        const date = cfg.clockDayOnly ? dd
                   : (cfg.dateOrder === "md" ? mm + "<br/>" + dd : dd + "<br/>" + mm);
        const full = (cfg.clockDay ? dayText(d) + "<br/>" : "") + date;
        return t + (cfg.clockDot ? "<br/>" + dividerChar() + "<br/>" : "<br/>") + bold(cfg.dateBold, full);
    }
    readonly property int batTestPct: BarBus.batTestPct
    readonly property bool batTestCharging: BarBus.batTestCharging
    readonly property var battery: UPower.devices.values.find(d => d.isLaptopBattery)
        ?? (UPower.displayDevice && UPower.displayDevice.isPresent
            && UPower.displayDevice.type === UPowerDeviceType.Battery
            ? UPower.displayDevice : null)
    readonly property bool hasBattery: batTest || battery !== null
    readonly property int batPct: batTest ? batTestPct
                                          : battery ? Math.round(battery.percentage * 100) : 0
    readonly property bool batCharging: batTest ? batTestCharging
        : battery !== null
          && (battery.state === UPowerDeviceState.Charging
              || battery.state === UPowerDeviceState.PendingCharge
              || battery.state === UPowerDeviceState.FullyCharged)
    readonly property bool batLow: hasBattery && !batCharging && batPct <= cfg.batLowPct
    readonly property var batGlyphsV: [
        "\uDB80\uDC8E", "\uDB80\uDC7A", "\uDB80\uDC7B", "\uDB80\uDC7C", "\uDB80\uDC7D", "\uDB80\uDC7E",
        "\uDB80\uDC7F", "\uDB80\uDC80", "\uDB80\uDC81", "\uDB80\uDC82", "\uDB80\uDC79"
    ]
    readonly property string batGlyphV: batGlyphsV[Math.max(0, Math.min(10, Math.round(batPct / 10)))]
    function fmtTime(sec) {
        const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60);
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }
    readonly property string batTip: {
        if (batTest)
            return "Battery " + batPct + "% · " + (batCharging ? "charging" : "on battery") + " · test mode";
        if (battery === null) return "";
        const t = batCharging ? battery.timeToFull : battery.timeToEmpty;
        const st = battery.state === UPowerDeviceState.FullyCharged ? "fully charged"
                 : batCharging ? "charging" : "on battery";
        return "Battery " + batPct + "% · " + st
            + (t > 0 ? " · " + fmtTime(t) + (batCharging ? " to full" : " left") : "");
    }
    readonly property bool hasBt: Bluetooth.defaultAdapter !== null
    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    function btDevices() {
        const a = Bluetooth.defaultAdapter;
        if (!a || !a.enabled || !a.devices) return [];
        return a.devices.values !== undefined ? a.devices.values : a.devices;
    }
    readonly property var btConnectedNames: {
        const out = [];
        for (const d of btDevices()) {
            if (d.state !== BluetoothDeviceState.Connected) continue;
            let n = d.name || d.deviceName || d.address;
            if (d.batteryAvailable) n += " " + Math.round(d.battery * 100) + "%";
            out.push(n);
        }
        return out;
    }
    readonly property bool btConnecting: btDevices().some(d => d.state === BluetoothDeviceState.Connecting)
    readonly property string btGlyph: !btOn ? "\uECEB"       // bluetooth-off
    : btConnectedNames.length > 0 ? "\uECEA"             // bluetooth-connected
    : "\uEA37"                                           // bluetooth
    readonly property string btTip: !btOn ? "Bluetooth: off"
    : btConnecting ? "Bluetooth: connecting…"
    : btConnectedNames.length > 0 ? "Bluetooth: " + btConnectedNames.join(", ")
    : "Bluetooth: on, no devices connected"
    readonly property var moduleDefs: [
        { id: "clock",    l: "Clock" },
        { id: "cpu",      l: "CPU" },
        { id: "ram",      l: "RAM" },
        { id: "gpu",      l: "GPU" },
        { id: "cputemp",  l: "CPU temperature" },
        { id: "gputemp",  l: "GPU temperature" },
        { id: "ws",       l: "Workspaces" },
        { id: "tasks",    l: "Open apps" },
        { id: "tray",     l: "System tray" },
        { id: "media",    l: "Media" },
        { id: "volume",   l: "Volume" },
        { id: "bright",   l: "Brightness" },
        { id: "night",    l: "Night light" },
        { id: "battery",  l: "Battery" },
        { id: "bt",       l: "Bluetooth" },
        { id: "net",      l: "Network" },
        { id: "netspeed", l: "Net speed" },
        { id: "weather",  l: "Weather" },
        { id: "notif",    l: "Notifications", cmd: "qs ipc call notifications toggle", g: "\ueaa2",
                                              tip: "Notifications", hint: "Notification" },
        { id: "settings", l: "Settings",      cmd: "qs ipc call settings toggle", g: "\ueaf8",
                                              tip: "Settings", hint: "Settings" },
        { id: "power",    l: "Power",         cmd: "qs ipc call powermenu toggle", g: "\uDB81\uDC25",
                                              tip: "Power menu", hint: "Power menu" },
        { id: "launcher", l: "Launcher",      cmd: "qs ipc call launcher toggle", g: "\uea6d",
                                              tip: "Launcher", hint: "Launcher" }
    ]
    readonly property var moduleIds: moduleDefs.map(d => d.id)
    readonly property var defMap: moduleDefs.reduce((m, d) => { m[d.id] = d; return m; }, {})
    readonly property var comps: ({
        cpu: cpuC, ram: ramC, gpu: gpuC, cputemp: cpuTempC, gputemp: gpuTempC,
        ws: wsMinimal ? wsMinC : wsDotsC, tasks: tasksC, tray: trayC, media: mediaC, volume: volumeC,
        bright: brightC, night: nightC, battery: batteryC,
        bt: btC, net: netC, netspeed: netSpeedC, weather: weatherC, clock: clockC, icon: iconC
    })
    function csv(str) {
        if (str === "") return [];
        const out = [];
        for (const x of str.split(","))
            x === "stats" ? out.push("cpu", "ram")
          : x === "temp"  ? out.push("cputemp", "gputemp")
          : x === "light" ? out.push("bright", "night")
          : out.push(x);
        return out;
    }
    function valid(id) { return moduleIds.indexOf(id) >= 0; }
    readonly property var hiddenList: csv(cfg.hidden)
    function isOn(id) { return hiddenList.indexOf(id) < 0; }
    function setOn(id, on) {
        const h = hiddenList.filter(x => x !== id);
        if (!on) h.push(id);
        cfg.hidden = h.join(",");
    }
    function modVisible(id) {
        if (!isOn(id)) return false;
        switch (id) {
        case "media":   return mq.held && mq.title !== "";
        case "battery": return hasBattery;
        case "bt":      return hasBt;
        case "tray":    return SystemTray.items.values.length > 0;
        case "tasks":   return ToplevelManager.toplevels.values.length > 0;
        default:        return true;
        }
    }
    readonly property var edges: ["top", "right", "bottom", "left"]
    // cfg.position is now the HOME edge: legacy lists migrate there, unplaced modules land there
    readonly property string home: edges.indexOf(cfg["position"]) >= 0 ? cfg["position"] : "left"
    // layout[edge][section] = module ids (always all 4 edges x 5 sections)
    readonly property var layout: {
        const out = {};
        for (const e of edges) { out[e] = {}; for (const k of sections) out[e][k] = []; }
        let raw = null;
        try { if (cfg.layout !== "") raw = JSON.parse(cfg.layout); } catch (err) { raw = null; }
        if (raw === null) {
            const legacy = { start: cfg.startMods, midLeft: cfg.midLeftMods, center: cfg.centerMods,
                             midRight: cfg.midRightMods, end: cfg.endMods };
            for (const k of sections) out[home][k] = csv(legacy[k]).filter(valid);
        } else {
            for (const e of edges) for (const k of sections)
                out[e][k] = csv(raw[e] && raw[e][k] ? String(raw[e][k]) : "").filter(valid);
        }
        const seen = {};
        for (const e of edges) for (const k of sections)
            out[e][k] = out[e][k].filter(id => seen[id] ? false : (seen[id] = true));
        for (const id of moduleIds) if (!seen[id]) out[home].end.push(id);
        return out;
    }
    readonly property var startList: layout[edge].start
    readonly property var midLeftList: layout[edge].midLeft
    readonly property var centerList: layout[edge].center
    readonly property var midRightList: layout[edge].midRight
    readonly property var endList: layout[edge].end
    readonly property var hostedIds: startList.concat(midLeftList, centerList, midRightList, endList)
    function hosts(id) { return hostedIds.indexOf(id) >= 0 && isOn(id); }
    function edgeHasMods(e) {
        const l = layout[e];
        return sections.some(k => l[k].some(id => modVisible(id)));
    }
    readonly property bool hasMods: edgeHasMods(edge)
    readonly property bool soleEdge: edges.every(e => e === edge || !edgeHasMods(e))
    readonly property bool edgeLive: barLive
    readonly property var screenList: cfg.allScreens ? Quickshell.screens : Quickshell.screens.slice(0, 1)
    // panelThick + effEdge of another edge (same formulas as above, so neighbours can leave room)
    function thickFor(e) {
        const v = e === "left" || e === "right";
        const b = Math.round((v ? cfg.thickness + 12 : cfg.thickness) * bs);
        const f = cfg.autoFit && strip ? Math.round(b * 0.40) : 0;
        const g = strip ? 0 : Math.round(b * (islands ? 0.25 : 0.30));
        return b + f + (strip ? fg.margin : (cfg.autoFit ? g : Math.round(cfg.margin * bs)));
    }
    function listOf(e, sec) { return layout[e][sec].slice(); }
    function placeOf(id) {
        for (const e of edges) for (const k of sections)
            if (layout[e][k].indexOf(id) >= 0) return { edge: e, sec: k };
        return { edge: home, sec: "end" };
    }
    function cloneLayout() {
        const n = {};
        for (const e of edges) { n[e] = {}; for (const k of sections) n[e][k] = layout[e][k].slice(); }
        return n;
    }
    // written immediately (not via saveTimer) so the other edge instances reload at once
    function commitLayout(next) {
        const o = {};
        for (const e of edges) { o[e] = {}; for (const k of sections) o[e][k] = next[e][k].join(","); }
        cfg.layout = JSON.stringify(o);
        saveTimer.stop();
        cfgFile.writeAdapter();
    }
    function moveToIndex(id, e, sec, idx) {
        const next = cloneLayout();
        const from = next[e][sec].indexOf(id);
        for (const a of edges) for (const k of sections) next[a][k] = next[a][k].filter(x => x !== id);
        if (from >= 0 && from < idx) idx -= 1;
        idx = Math.max(0, Math.min(idx, next[e][sec].length));
        next[e][sec].splice(idx, 0, id);
        commitLayout(next);
    }
    function moveTo(id, e, sec) { moveToIndex(id, e, sec, layout[e][sec].length); }
    function shiftBy(id, d) {
        const p = placeOf(id), a = listOf(p.edge, p.sec), i = a.indexOf(id), j = i + d;
        if (j < 0 || j >= a.length) return;
        [a[i], a[j]] = [a[j], a[i]];
        const next = cloneLayout(); next[p.edge][p.sec] = a; commitLayout(next);
    }
    // "move the whole bar to <edge>": swap the two edges' contents and make it home
    function setHome(pos) {
        if (edges.indexOf(pos) < 0 || pos === home) return;
        const next = cloneLayout(), old = home, t = next[pos];
        next[pos] = next[old]; next[old] = t;
        cfg["position"] = pos;
        commitLayout(next);
    }
    readonly property var statIds: ["cpu", "ram", "gpu", "cputemp", "gputemp", "netspeed"]
    function groupsOf(ids) {
        if (!islands) return [ids];
        const out = [];
        let last = "";
        for (const id of ids) {
            if (!isOn(id)) continue;
            const key = statIds.indexOf(id) >= 0 ? "stats" : id;
            if (out.length > 0 && key === last) out[out.length - 1].push(id);
            else out.push([id]);
            last = key;
        }
        return out;
    }
    function slotOf(item) {
        let p = item;
        while (p) {
            if (p.isSlot === true) return p;
            p = p.parent;
        }
        return null;
    }
    readonly property bool barVisible: BarBus.visible; property bool barLive: true
    function rebuildBar() { barLive = false; rebuildTimer.restart(); }
    Timer { id: rebuildTimer; interval: 80; onTriggered: root.barLive = true }
    Connections {
        target: cfg
        function onStyleChanged() { root.rebuildBar(); }
        function onStripFrameChanged() { root.rebuildBar(); }
        function onStripDivideChanged() { root.rebuildBar(); }
    }
    Connections { target: root; function onFrameOnChanged() { root.rebuildBar(); } }
    function openSettings() { run("qs ipc call settings bar"); }
    function actionHint(a) {
        return a === "calendar" ? "Side panel"
             : a === "settings" ? "Settings"
             : a === "barsettings" ? "Bar settings"
             : a === "quickactions" ? "Quick actions" : "";
    }
    function doAction(a) {
        if (a === "calendar") openSidepanelAt(null);
        else if (a === "settings") run("qs ipc call settings toggle");
        else if (a === "barsettings") openSettings();
        else if (a === "quickactions") run("qs ipc call qa toggle");
    }
    function openSidepanelAt(item, view) {
        const v = (view === "calendar" || view === "weather") ? view : "";
        const win = item && item.QsWindow ? item.QsWindow.window : null;
        if (!win || !win.screen) {
            if (v !== "") Quickshell.execDetached(["qs", "ipc", "call", "sidepanel", "view", v]);
            Quickshell.execDetached(["qs", "ipc", "call", "sidepanel", "toggle"]);
            return;
        }
        const c = item.mapToItem(win.contentItem, item.width / 2, item.height / 2);
        const along = Math.round(root.vertical ? c.y : c.x);
        const edge = root.panelThick + root.effEdge;
        Quickshell.execDetached(v !== ""
            ? ["qs", "ipc", "call", "sidepanel", "toggleAtView",
               win.screen.name, root.edge, String(along), String(edge), v]
            : ["qs", "ipc", "call", "sidepanel", "toggleAt",
               win.screen.name, root.edge, String(along), String(edge)]);
    }
    IpcHandler {
        // one handler for all four edge instances (target must be unique)
        target: root.edge === "top" ? "bar" : "bar-" + root.edge
        enabled: root.edge === "top"
        function toggle(): void { BarBus.visible = !BarBus.visible; }
        function show(): void { BarBus.visible = true; }
        function hide(): void { BarBus.visible = false; }
        function setPosition(pos: string): void { root.setHome(pos); }
        function cyclePosition(): void { root.setHome(root.edges[(root.edges.indexOf(root.home) + 1) % 4]); }
        function setStyle(st: string): void {
            if (root.styles.indexOf(st) >= 0) { cfg.style = st; root.save(); }
        }
        function customize(): void { root.openSettings(); }
        function moveModule(id: string, section: string): void {
            if (root.valid(id) && root.sections.indexOf(section) >= 0) root.moveTo(id, root.placeOf(id).edge, section);
        }
        function moveModuleTo(id: string, edgeName: string, section: string): void {
            if (root.valid(id) && root.edges.indexOf(edgeName) >= 0 && root.sections.indexOf(section) >= 0)
                root.moveTo(id, edgeName, section);
        }
        function shiftModule(id: string, delta: int): void { if (root.valid(id)) root.shiftBy(id, delta); }
        function batteryTest(on: bool): void { BarBus.batTest = on; }
        function batteryLevel(pct: int): void { BarBus.batTestPct = Math.max(0, Math.min(100, pct)); }
        function batteryCharging(on: bool): void { BarBus.batTestCharging = on; }
    }
    StatsSubscription { active: root.barVisible && root.hosts("cpu");  keys: ["cpu"] }
    StatsSubscription { active: root.barVisible && root.hosts("ram");  keys: ["mem"] }
    StatsSubscription { active: root.barVisible && root.hosts("gpu");  keys: ["gpu"] }
    StatsSubscription { active: root.barVisible && (root.hosts("cputemp") || root.hosts("gputemp")); keys: ["temp"] }
    StatsSubscription { active: root.barVisible && root.hosts("netspeed"); keys: ["net"]; fast: true }
    readonly property int cpuUsage: Math.round(SystemStats.cpuUsage)
    readonly property int memPercent: Math.round(SystemStats.memPercent)
    readonly property real memUsedG: SystemStats.memUsedG; readonly property real memTotalG: SystemStats.memTotalG
    readonly property int gpuUsage: SystemStats.gpuUsage; readonly property bool gpuHasUsage: SystemStats.gpuHasUsage
    readonly property int cpuTemp: SystemStats.cpuTemp; readonly property int gpuTemp: SystemStats.gpuTemp
    function tempText(v) { return v >= 0 ? v + "" : "–"; }
    // compact rate for the bar: 0K, 512K, 1.2M, 15M, 1.1G
    function rateText(b) {
        if (b >= 1073741824) return (b / 1073741824).toFixed(1) + "G";
        if (b >= 1048576) { const m = b / 1048576; return (m >= 10 ? Math.round(m) : m.toFixed(1)) + "M"; }
        return Math.round(b / 1024) + "K";
    }
    function rateLong(b) {
        if (b >= 1073741824) return (b / 1073741824).toFixed(2) + " GB/s";
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s";
        if (b >= 1024) return Math.round(b / 1024) + " KB/s";
        return Math.round(b) + " B/s";
    }
    function tempTip(name, v) {
        return name + " temperature: " + (v >= 0 ? v + "°C" : "no sensor detected");
    }
    property bool wxOk: false; property real wxTempC: 0; property int wxCode: 0; property bool wxDay: true
    property bool wxHave: false; property real wxLat: 0; property real wxLon: 0
    property string wxReal: ""
    readonly property var wxNames: ({
        0: "Clear sky", 1: "Mainly clear", 2: "Partly cloudy", 3: "Overcast",
        45: "Fog", 48: "Fog", 51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle",
        56: "Freezing drizzle", 57: "Freezing drizzle", 61: "Light rain", 63: "Rain", 65: "Heavy rain",
        66: "Freezing rain", 67: "Freezing rain", 71: "Light snow", 73: "Snow", 75: "Heavy snow",
        77: "Snow grains", 80: "Rain showers", 81: "Rain showers", 82: "Heavy showers",
        85: "Snow showers", 86: "Snow showers", 95: "Thunderstorm", 96: "Thunderstorm", 99: "Thunderstorm"
    })
    readonly property string wxDesc: {
    if (wxCode === 0) return wxDay ? "Sunny" : "Clear"
    if (wxCode === 1) return wxDay ? "Mostly sunny" : "Mostly clear"
    if (wxCode === 3) return "Cloudy"
    return wxNames[wxCode] ?? ""
}
    function wxGlyph(c) {
        if (c === 0 || c === 1) return wxDay ? "\uDB81\uDD99" : "\uDB81\uDD94";
        if (c === 2) return wxDay ? "\uDB81\uDD95" : "\uDB83\uDF31";
        if (c === 3) return "\uDB81\uDD90";
        if (c === 45 || c === 48) return "\uDB81\uDD91";
        if (c >= 95) return "\uDB81\uDE7E";
        if (c === 56 || c === 57 || c === 66 || c === 67) return "\uDB81\uDE7F";
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "\uDB81\uDD98";
        if (c === 65 || c === 82) return "\uDB81\uDD96";
        return "\uDB81\uDD97";
    }
    readonly property string wxTemp: !cfg.weatherNumber ? ""
        : wxOk
        ? Math.round(cfg.weatherF ? wxTempC * 9 / 5 + 32 : wxTempC) + (cfg.weatherSymbol ? "°" : "") : "–"
    readonly property string wxText: cfg.weatherCase === "upper" ? wxDesc.toUpperCase()
                                   : cfg.weatherCase === "lower" ? wxDesc.toLowerCase() : wxDesc
    function wxDeg(c) { return Math.round(cfg.weatherF ? c * 9 / 5 + 32 : c) + "°" + (cfg.weatherF ? "F" : "C"); }
    readonly property string wxTip: wxOk ? wxDesc + " · " + wxDeg(wxTempC)
                                         : "Weather: unavailable"
    function fetchWx() {
        if (!wxProc.running) wxProc.running = true;
        if (!wxRealProc.running) wxRealProc.running = true;
    }
    function refreshWeather() {
        if (!root.hosts("weather")) return;
        if (wxHave) fetchWx();
        else if (!geoProc.running) geoProc.running = true;
    }
    Process {
        id: geoProc
        command: cfg.weatherCity === ""
            ? ["curl", "-sf", "-m", "10", "http://ip-api.com/json/?fields=status,lat,lon"]
            : ["curl", "-sf", "-m", "10",
               "https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(cfg.weatherCity)]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    const r = cfg.weatherCity === "" ? j : j.results[0];
                    root.wxLat = r.lat ?? r.latitude; root.wxLon = r.lon ?? r.longitude;
                    root.wxHave = true;
                    root.fetchWx();
                } catch (e) {}
            }
        }
    }
    Process {
        id: wxProc
        command: ["curl", "-sf", "-m", "15",
                  "https://api.open-meteo.com/v1/forecast?latitude=" + root.wxLat + "&longitude=" + root.wxLon
                  + "&current=temperature_2m,weather_code,is_day&timezone=auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text).current;
                    root.wxTempC = c.temperature_2m; root.wxCode = c.weather_code;
                    root.wxDay = c.is_day === 1; root.wxOk = true;
                } catch (e) {}
            }
        }
    }
    Process {
        id: wxRealProc
        command: ["curl", "-sf", "-m", "15", "https://wttr.in/" + root.wxLat + "," + root.wxLon + "?format=%25C"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (t !== "" && t.length < 40 && t.indexOf("<") < 0) root.wxReal = t;
            }
        }
    }
    Timer {
        interval: 900000; repeat: true; triggeredOnStart: true
        running: root.barVisible && root.hosts("weather"); onTriggered: root.refreshWeather()
    }
    Timer { id: wxRecheck; interval: 800; onTriggered: root.refreshWeather() }
    Connections { target: cfg; function onWeatherCityChanged() { root.wxHave = false; wxRecheck.restart(); } }
    property string netState: "disconnected"; property string netName: ""; property bool wifiOn: true
    readonly property bool netOff: !wifiOn && netState === "disconnected"
    readonly property string netGlyph: netState === "wifi" ? "\uDB81\uDDA9"
                                     : netState === "ethernet" ? "" : "\uDB81\uDDAA"
    readonly property string netTip: {
        const w = wifiOn ? "" : " · Wi-Fi off";
        if (netState === "ethernet") return "Ethernet" + (netName !== "" ? ": " + netName : "") + w;
        if (netState === "wifi") return "Wi-Fi" + (netName !== "" ? ": " + netName : "");
        return wifiOn ? "Disconnected" : "Wi-Fi: off";
    }
    function toggleWifi() {
        wifiOn = !wifiOn;
        run("nmcli radio wifi " + (wifiOn ? "on" : "off"));
        netRecheck.restart();
    }
    function refreshNet() {
        if (!netProc.running) netProc.running = true;
        if (!netRadioProc.running) netRadioProc.running = true;
    }
    Timer { id: netRecheck; interval: 900; onTriggered: root.refreshNet() }
    Process {
        id: netProc; command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let st = "disconnected", name = "";
                for (const l of text.split("\n")) {
                    const p = l.split(":");
                    if (p.length < 2) continue;
                    const n = p.slice(2).join(":").replace(/\\:/g, ":");
                    if (p[0] === "ethernet" && p[1] === "connected") { st = "ethernet"; name = n; break; }
                    if (p[0] === "wifi" && p[1] === "connected") { st = "wifi"; name = n; }
                }
                if (st !== root.netState) root.netState = st;
                if (name !== root.netName) root.netName = name;
            }
        }
    }
    Process {
        id: netRadioProc; command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: root.wifiOn = text.trim() === "enabled"
        }
    }
    Timer {
        interval: 10000; running: root.barVisible && root.hosts("net"); repeat: true; triggeredOnStart: true
        onTriggered: root.refreshNet()
    }
    property int notifCount: 0; property bool notifDnd: false
    readonly property string notifTip: (notifCount > 0 ? "Notifications: " + notifCount : "No notifications")
                                       + (notifDnd ? " · DND" : "")
    FileView {
        path: root.hosts("notif") ? Quickshell.env("HOME") + "/.cache/43pr/notifications.json" : ""; printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.notifCount = JSON.parse(text()).length; }
            catch (e) { root.notifCount = 0; }
        }
        onLoadFailed: root.notifCount = 0
    }
    FileView {
        path: (root.hosts("notif") || root.hosts("night")) ? Quickshell.env("HOME") + "/.config/quickshell/state/sidepanel-state.json" : ""; printErrors: false
        watchChanges: true; onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.notifDnd = j.dnd === true;
                root.nightOn = j.night === true;
                if (typeof j.nightTemp === "number") root.nightTemp = j.nightTemp;
            } catch (e) { root.notifDnd = false; }
        }
        onLoadFailed: root.notifDnd = false
    }
    function toggleDnd() {
        notifDnd = !notifDnd;
        run("qs ipc call notifications dnd");
    }
    property real brightness: -1; property bool nightOn: false; property int nightTemp: 4500
    readonly property bool hasBacklight: brightness >= 0
    readonly property int brightPct: Math.round(Math.max(0, brightness) * 100)
    readonly property real brightLevel: hasBacklight ? brightness : 0
    readonly property real nightLevel: nightOn ? (6500 - nightTemp) / 4000 : 0
    readonly property string brightTip: hasBacklight ? "Brightness: " + brightPct + "%"
                                                     : "Brightness: no backlight detected"
    readonly property string nightTip: "Night light: " + (nightOn ? "on" : "off") + " · " + nightTemp + " K"
    function qa(args) { Quickshell.execDetached(["qs", "ipc", "call", "qa"].concat(args)); }
    Process {
        id: brightProc; command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(text.trim().split(",")[3]);
                if (!isNaN(v)) root.brightness = v / 100;
            }
        }
    }
    function refreshBright() { if (!brightProc.running) brightProc.running = true; }
    Timer { id: brightRecheck; interval: 400; onTriggered: root.refreshBright() }
    Timer {
        interval: 5000; repeat: true; triggeredOnStart: true; running: root.barVisible && root.hosts("bright")
        onTriggered: root.refreshBright()
    }
    function brightAdjust(dir) {
        if (!hasBacklight) return;
        const step = Math.max(1, cfg.brightStep);
        const next = Math.max(1, Math.min(100, snapStep(Math.round(brightness * 100), step, dir)));
        brightness = next / 100;
        Quickshell.execDetached(["brightnessctl", "set", next + "%"]);
        brightRecheck.restart();
    }
    function toggleNight() { nightOn = !nightOn; qa(["nightToggle"]); }
    function nightAdjust(dir) {
        const delta = dir * Math.max(50, cfg.nightStep);
        nightTemp = Math.max(2500, Math.min(6500, nightTemp + delta));
        qa(["nightAdjust", String(delta)]);
    }
    property var wheelAcc: ({})
    function notch(key, delta) {
        const a = (wheelAcc[key] ?? 0) + delta;
        if (Math.abs(a) < 120) { wheelAcc[key] = a; return 0; }
        wheelAcc[key] = 0;
        return a > 0 ? 1 : -1;
    }
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    // bind app playback streams so their volume/properties are readable
    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n.isStream && n.isSink) }
    // playback streams that belong to a window's appId (matched by app name / binary / id)
    function streamsFor(appId) {
        const id = (appId ?? "").toLowerCase();
        if (id === "") return [];
        const names = [id, id.split(".").pop()];
        const entry = desktopEntry(appId);
        if (entry && entry.name) names.push(entry.name.toLowerCase());
        return Pipewire.nodes.values.filter(n => {
            if (!n.isStream || !n.isSink || !n.audio) return false;
            const pr = n.properties ?? {};
            const keys = [pr["application.name"], pr["application.process.binary"], pr["application.id"],
                          pr["pipewire.access.portal.app_id"], pr["application.icon-name"]];
            return keys.some(k => k && names.indexOf(String(k).toLowerCase()) >= 0);
        });
    }
    function appVolAdjust(appId, dir) {
        const ss = streamsFor(appId);
        if (ss.length === 0) return;
        const step = Math.max(1, cfg.volStep);
        const next = Math.max(0, Math.min(cfg.volMax, snapStep(Math.round(ss[0].audio.volume * 100), step, dir)));
        for (const n of ss) { n.audio.muted = false; n.audio.volume = next / 100; }
    }
    Process { id: runner }
    function run(cmd) { runner.command = ["sh", "-c", cmd]; runner.running = true; }
    function mediaAct(kind) {
        const p = mq.livePlayer;
        if (!p) return;
        if (kind === "toggle") {
            if (p.canTogglePlaying) p.togglePlaying();
            else if (p.isPlaying && p.canPause) p.pause();
            else if (p.canPlay) p.play();
        }
        else if (kind === "next") { if (p.canGoNext) p.next(); }
        else { if (p.canGoPrevious) p.previous(); }
    }
    readonly property string wsHints: "Scroll: Previous / next workspace"
    readonly property bool wsMinimal: cfg.wsStyle === "minimal"
    readonly property bool wsNumbers: cfg.wsStyle === "numbers"
    function wsWheel(dy) {
        run("hyprctl dispatch 'hl.dsp.focus({workspace=\"e" + (dy > 0 ? "+1" : "-1") + "\"})'");
    }
    component Lane: GridLayout {
        property int gap: 0
        flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        // one single line along the bar, however many items there are (default is 4 per line)
        rows: root.vertical ? 999 : 1
        columns: root.vertical ? 1 : 999
        rowSpacing: gap; columnSpacing: gap
    }
    component DMouseArea: MouseArea {
        id: dm; property bool suppressClick: false; property bool dragging: false
        property point startScene: Qt.point(0, 0); property var owner: null
        onPressed: mouse => {
            suppressClick = false;
            dragging = false;
            owner = root.slotOf(dm);
            startScene = dm.mapToItem(null, mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (!pressed || owner === null || !owner.dragAllowed) return;
            const sp = dm.mapToItem(null, mouse.x, mouse.y);
            const dx = sp.x - startScene.x, dy = sp.y - startScene.y;
            if (!dragging) {
                if (Math.hypot(dx, dy) < 10) return;
                dragging = true;
                suppressClick = true;
                owner.dragging = true;
                BarBus.startDrag();
            }
            owner.dragDx = root.vertical ? 0 : dx;
            owner.dragDy = root.vertical ? dy : 0;
            const win = dm.QsWindow.window;
            if (win) { const sc = win.toScreen(sp.x, sp.y); BarBus.hoverEdge = win.edgeAt(sc.x, sc.y); }
        }
        onReleased: mouse => {
            if (!dragging) return;
            dragging = false;
            BarBus.endDrag();
            const sp = dm.mapToItem(null, mouse.x, mouse.y);
            { const o = owner; if (o !== null) Qt.callLater(() => { if (o) o.finishDrag(sp.x, sp.y); }); }
        }
        onCanceled: {
            if (!dragging) return;
            dragging = false;
            BarBus.endDrag();
            if (owner !== null) owner.cancelDrag();
        }
    }
    component Tip: Item {
        id: tp; property Item target: parent; property bool hot: false; property string title: ""
        property string hints: ""; property bool shown: false; property bool suppressed: false
        readonly property bool usable: cfg.tooltips && !suppressed && (title !== "" || hints !== ""); width: 0
        height: 0; onHotChanged: if (!hot) { shown = false; suppressed = false; }
        function dismiss() { suppressed = true; shown = false; }
        Timer {
            interval: cfg.tipDelay; running: tp.hot && tp.usable && !tp.shown; onTriggered: tp.shown = true
        }
        LazyLoader {
            active: tp.shown && tp.usable
            PopupWindow {
                readonly property real k: cfg.tooltipScale; readonly property var win: tp.target.QsWindow.window
                readonly property point p: win.contentItem.mapFromItem(tp.target, 0, 0); anchor.window: win
                anchor.adjustment: PopupAdjustment.Slide
                anchor.rect.x: root.vertical
                    ? (root.edge === "left" ? p.x + tp.target.width + 6 : p.x - implicitWidth - 6)
                    : p.x + (tp.target.width - implicitWidth) / 2
                anchor.rect.y: root.vertical
                    ? p.y + (tp.target.height - implicitHeight) / 2
                    : (root.edge === "top" ? p.y + tp.target.height + 6 : p.y - implicitHeight - 6)
                implicitWidth: tcol.implicitWidth + Math.round(20 * k)
                implicitHeight: tcol.implicitHeight + Math.round(14 * k); color: "transparent"; visible: true
                Rectangle {
                    anchors.fill: parent; radius: Math.min(cfg.radius, height / 2); color: root.bgColor
                    border.width: cfg.tooltipBorder ? root.borderPx : 0; border.color: root.borderColor
                    Column {
                        id: tcol; anchors.centerIn: parent; spacing: Math.round(3 * k)
                        Text {
                            visible: tp.title !== ""; text: tp.title; color: Theme.text; font.family: Theme.fontFamily
                            font.pixelSize: Math.max(6, Math.round(12 * k)); font.bold: false
                            renderType: Text.NativeRendering
                        }
                        Text {
                            visible: tp.hints !== ""; text: tp.hints; color: Theme.textDim
                            font.family: Theme.fontFamily; font.pixelSize: Math.max(6, Math.round(11 * k))
                            font.bold: false; renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
    component Interactive: Item {
        id: it; property string mid: ""; property string tip: ""; property string primaryHint: ""
        property string secondaryHint: ""; property string tertiaryHint: ""; property string scrollHint: ""
        property string disabledReason: ""; property bool active: false; property bool warning: false
        property bool disabled: false; property bool interactive: true; property bool noTip: false
        property bool noSecondary: false; property bool noHints: false
        signal primary()
        signal secondary()
        signal tertiary()
        signal scrolled(real delta)
        readonly property bool hovered: ma.containsMouse && !disabled
        readonly property string hintText: {
            if (disabled) return disabledReason;
            if (!cfg.tooltipHints || noHints) return "";
            const l = [];
            if (primaryHint !== "") l.push("LMB: " + primaryHint);
            if (!noSecondary) l.push("RMB: " + (secondaryHint !== "" ? secondaryHint : "Quick actions"));
            if (tertiaryHint !== "") l.push("MMB: " + tertiaryHint);
            if (scrollHint !== "") l.push("Scroll: " + scrollHint);
            return l.join("\n");
        }
        function secondaryAction() {
            if (noSecondary) return;
            if (secondaryHint !== "") secondary();
            else root.openSettings();
        }
        opacity: disabled ? 0.4 : 1
        Behavior on opacity { NumberAnimation { duration: 120 } }
        // hover animation: cfg.hoverFx = off | line | dot
        Rectangle {
            z: 1
            visible: it.fx === "dot" && it.hoverT > 0
            readonly property bool v: root.vertical
            width: 4 * it.hoverT; height: width; radius: width / 2
            x: v ? (root.edge === "left" ? it.width - width - 1 : 1) : (it.width - width) / 2
            y: v ? (it.height - height) / 2 : (root.edge === "top" ? it.height - height - 1 : 1)
            color: Theme.accent2
        }
        readonly property string fx: cfg.hoverFx
        property real hoverT: hovered && interactive && fx !== "off" ? 1 : 0
        Behavior on hoverT { enabled: it.fx !== "off"; NumberAnimation { duration: 110; easing.type: Easing.OutQuad } }
        Rectangle {
            z: 1
            visible: it.fx === "line" && it.hoverT > 0
            readonly property bool v: root.vertical
            readonly property real lw: cfg.borderWidth > 0 ? cfg.borderWidth : root.defaults.borderWidth
            width: v ? lw : Math.max(0, it.width - 8) * it.hoverT
            height: v ? Math.max(0, it.height - 8) * it.hoverT : lw
            x: v ? (root.edge === "left" ? it.width - lw : 0) : (it.width - width) / 2
            y: v ? (it.height - height) / 2 : (root.edge === "top" ? it.height - lw : 0)
            radius: lw / 2
            color: Theme.accent2
        }
        Rectangle {
            anchors.fill: parent; anchors.margins: 1; anchors.verticalCenterOffset: 3; radius: Theme.radius
            color: ma.pressed && it.interactive && !it.disabled ? IconTune.color(it.mid, "pressed")
                 : it.active ? IconTune.color(it.mid, "activeBg")
                 : it.warning ? IconTune.color(it.mid, "warnBg")
                 : "transparent"
            Behavior on color { ColorAnimation { duration: 100 } }
        }
        DMouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; z: 10
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: it.interactive && !it.disabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: tipper.dismiss()
            onClicked: mouse => {
                if (it.disabled || ma.suppressClick) return;
                if (mouse.button === Qt.LeftButton) it.primary();
                else if (mouse.button === Qt.MiddleButton) it.tertiary();
                else it.secondaryAction();
            }
            onWheel: wheel => {
                wheel.accepted = it.scrollHint !== "" && !it.disabled;
                if (wheel.accepted) it.scrolled(wheel.angleDelta.y);
            }
        }
        Tip {
            id: tipper; target: it; hot: !it.noTip && ma.containsMouse; title: it.tip; hints: it.hintText
        }
    }
    component RingGauge: Item {
        id: rg; property real level: 0; property string glyph: ""; property string glyphFont: Theme.iconFont
        property string mid: ""; property color fg: IconTune.color(mid, "normal"); property bool warning: false
        property int size: 0; property real strokeRatio: 0.09; property real minStroke: 1.5
        readonly property int diameter: size > 0 ? size
            : Math.max(10, Math.min(root.panelThick - 4, Math.round(root.sz.icon * 1.5)))
        readonly property real stroke: Math.max(minStroke, diameter * strokeRatio)
        property real shownLevel: Math.max(0, Math.min(1, level))
        Behavior on shownLevel { NumberAnimation { duration: 250; easing.type: Easing.OutQuad } }
        implicitWidth: diameter; implicitHeight: diameter
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: IconTune.color(rg.mid, "ringTrack"); strokeWidth: rg.stroke; fillColor: "transparent"
                PathAngleArc {
                    centerX: rg.width / 2; centerY: rg.height / 2; radiusX: (rg.width - rg.stroke) / 2
                    radiusY: (rg.height - rg.stroke) / 2; startAngle: -90; sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: rg.shownLevel <= 0 ? "transparent"
                           : rg.warning ? IconTune.color(rg.mid, "ringWarn")
                                        : IconTune.color(rg.mid, "ringArc")
                strokeWidth: rg.stroke; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: rg.width / 2; centerY: rg.height / 2; radiusX: (rg.width - rg.stroke) / 2
                    radiusY: (rg.height - rg.stroke) / 2; startAngle: -90
                    sweepAngle: Math.min(359.9, 360 * rg.shownLevel)
                }
            }
        }
        Text {
            anchors.centerIn: parent; text: rg.glyph; color: rg.fg; font.family: rg.glyphFont
            font.pixelSize: Math.round(rg.diameter * 0.5); renderType: Text.NativeRendering
        }
    }
    component Mod: Interactive {
        id: mod; property string text: ""; property string vtext: text; property string glyph: ""
        property string vglyph: glyph; property Component iconComp: null; property bool meter: false
        property bool ringOn: false; property bool labelOn: false; property string labelText: ""
        property string numText: ""; property real ringLevel: 0; property string ringGlyph: ""
        property string plainGlyph: ""; property Component plainIcon: null; property string glyphFont: Theme.iconFont
        readonly property bool asLabel: meter && labelOn && !ringOn
        property real meterScale: 1; property real glyphSize: meter ? Math.round((root.sz.icon - 2) * meterScale) : 16; property real baseSize: meter ? Math.max(4, Math.round(10 * meterScale * cfg.scale * root.bs)) : 11
        property string tone: "normal"; property bool bold: false; property real xOffset: 0; property real yOffset: 0
        property real iconX: 0; property real iconY: 0; property real textX: 0; property real textY: 0
        property real glyphXScale: 1; property int spacing: meter ? Math.round(4 * root.bs) : root.sizeIconGap
        property int padX: 0; property bool rich: false; property string variant: ""
        readonly property var tn: root.tune(mid, root.vertical, variant)
        readonly property real iconYEff: meter && ringOn && tn.ringIconY !== null ? tn.ringIconY : tn.iconY
        readonly property real padEff: padX + tn.pad
        readonly property real basePad: root.selfPadded.indexOf(mid) >= 0 ? 0 : Math.round(8 * root.bs)
        readonly property color fg: IconTune.color(mid, warning ? "warning" : active ? "active" : tone)
        readonly property string shown: !meter ? (root.vertical ? vtext : text)
            : asLabel ? (numText !== "" ? labelText + (root.vertical ? "\n" : " ") + numText : labelText)
            : numText
        readonly property string shownGlyph: !meter ? (root.vertical ? vglyph : glyph)
            : (ringOn || asLabel ? "" : plainGlyph)
        readonly property Component shownIcon: !meter ? iconComp : ringOn ? ringC : asLabel ? null : plainIcon
        Component {
            id: ringC
            RingGauge {
                size: Math.max(10, Math.min(root.panelThick - 4, Math.round(Math.max(4, Math.round(10 * mod.meterScale * cfg.scale * root.bs)) * 2.3)) + mod.tn.ringSize)
                strokeRatio: 0.08; minStroke: 1.2
                mid: mod.mid; level: mod.ringLevel; glyph: mod.ringGlyph; fg: mod.fg; warning: mod.warning; glyphFont: mod.glyphFont
            }
        }
        Layout.alignment: Qt.AlignCenter
        implicitWidth: root.vertical ? root.panelThick : content.implicitWidth + padEff + basePad
        implicitHeight: root.vertical ? Math.max(20, content.implicitHeight + Math.round(padEff * 0.4))
                                      : Math.max(root.panelThick - 2, content.implicitHeight)
        GridLayout {
            id: content; anchors.centerIn: parent
            anchors.verticalCenterOffset: root.vertical ? mod.tn.y : mod.yOffset + mod.tn.y
            anchors.horizontalCenterOffset: mod.xOffset + mod.tn.x
            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight; rowSpacing: 2
            columnSpacing: mod.spacing + mod.tn.spacing
            Loader {
                id: iconLoader; active: mod.shownIcon !== null; visible: active; Layout.alignment: Qt.AlignCenter
                sourceComponent: mod.shownIcon
                layer.enabled: mod.tn.brightness !== 0
                layer.effect: MultiEffect { brightness: mod.tn.brightness }
                transform: [
                    Translate { x: mod.iconX + mod.tn.iconX; y: mod.iconY + mod.iconYEff },
                    Scale {
                        xScale: mod.tn.scaleX; yScale: mod.tn.scaleY; origin.x: iconLoader.width / 2
                        origin.y: iconLoader.height / 2
                    },
                    Rotation {
                        angle: mod.tn.rotation; origin.x: iconLoader.width / 2; origin.y: iconLoader.height / 2
                    }
                ]
            }
            Text {
                id: glyphText; visible: mod.shownGlyph !== ""; Layout.alignment: Qt.AlignCenter
                // extra room so the brightness layer doesn't clip wide icons
                leftPadding: 4; rightPadding: 4
                // cancel the padding in the layout so spacing stays the same
                Layout.leftMargin: -4; Layout.rightMargin: -4
                horizontalAlignment: Text.AlignHCenter; text: mod.shownGlyph; color: mod.fg
                font.family: mod.glyphFont; font.pixelSize: mod.glyphSize + mod.tn.glyphSize
                layer.enabled: mod.tn.brightness !== 0
                layer.effect: MultiEffect { brightness: mod.tn.brightness }
                renderType: Text.NativeRendering
                transform: [
                    Translate { x: mod.iconX + mod.tn.iconX; y: mod.iconY + mod.iconYEff },
                    Scale {
                        xScale: mod.glyphXScale * mod.tn.scaleX; yScale: mod.tn.scaleY; origin.x: glyphText.width / 2
                        origin.y: glyphText.height / 2
                    },
                    Rotation {
                        angle: mod.tn.rotation; origin.x: glyphText.width / 2; origin.y: glyphText.height / 2
                    }
                ]
            }
            Text {
                enabled: false
                visible: mod.shown !== ""; Layout.alignment: Qt.AlignCenter; horizontalAlignment: Text.AlignHCenter
                text: mod.shown; textFormat: mod.rich ? Text.RichText : Text.PlainText; color: mod.fg
                font.family: (root.defMap[mod.mid] && root.defMap[mod.mid].g) ? Theme.iconFont : Theme.fontFamily
                font.bold: mod.bold
                font.pixelSize: mod.baseSize + mod.tn.textSize; renderType: Text.NativeRendering
                layer.enabled: mod.tn.brightness !== 0
                layer.effect: MultiEffect { brightness: mod.tn.brightness }
                transform: Translate { x: mod.textX + mod.tn.textX; y: mod.textY + mod.tn.textY }
            }
        }
    }
    component StatBadge: Interactive {
        id: stat; anchors.verticalCenterOffset: 1; property string label: ""; property string icon: ""
        property string iconFont: Theme.iconFont; property int pct: 0; property bool known: true
        property bool isTemp: false; property string valueText: known ? String(pct) : "–"
        property string unit: known ? (isTemp ? "°C" : "%") : ""; property real level: known ? pct / 100 : 0
        warning: known && pct >= (isTemp ? cfg.tempWarn : cfg.statsWarn)
        readonly property bool ring: cfg.statsRing && icon !== ""
        readonly property bool useIcon: cfg.statsIcons && icon !== ""
        readonly property string shownLabel: useIcon ? icon : label
        readonly property string shownValue: valueText + (cfg.statsPercent ? unit : "")
        readonly property color fg: IconTune.color(mid, warning ? "warning" : "normal")
        readonly property var tn: root.tune(mid, root.vertical)
        readonly property int maxCross: Math.max(8, root.panelThick - (cfg.border ? 2 : 0))
        readonly property int crossPad: root.vertical ? 8 : 6
        readonly property int wantedPx: Math.max(4, Math.round(10 * cfg.statsScale * cfg.scale * cfg.barScale))
        readonly property int labelWantedPx: useIcon ? wantedPx + 2 : Math.max(4, wantedPx - 1)
        readonly property string sampleValue: "100" + (cfg.statsPercent ? "%" : "")
        readonly property real contentCross: root.vertical
            ? Math.max(mLabel.width, mValue.width)
            : Math.max(mLabel.height, mValue.height)
        readonly property int fontPx: wantedPx
        // same size as the clock and horizontal workspace number
        readonly property int textPx: Math.max(4, Math.round(root.sz.clock * cfg.clockScale * cfg.statsScale)) + tn.textSize
        readonly property int ringPx: Math.max(10, Math.min(Math.round(wantedPx * 2.3), root.panelThick - 4))
        primaryHint: "System settings"
        onPrimary: root.run("qs ipc call settings system")
        noSecondary: true
        TextMetrics {
            id: mLabel; text: stat.shownLabel; font.family: stat.useIcon ? stat.iconFont : Theme.fontFamily
            font.pixelSize: stat.labelWantedPx
        }
        TextMetrics {
            id: mValue; text: cfg.statsNumbers ? stat.sampleValue : ""; font.family: Theme.fontFamily; font.bold: true
            font.pixelSize: stat.wantedPx
        }
        Layout.alignment: Qt.AlignCenter; implicitWidth: root.vertical ? root.panelThick : badge.width + cfg.statsGap
        implicitHeight: root.vertical ? badge.height + cfg.statsGap
                                      : Math.min(root.panelThick, Math.max(root.panelThick - 2, badge.height + 4))
        Rectangle {
            id: badge; anchors.centerIn: parent
            width: root.vertical ? statRow.implicitWidth + 8 : statRow.implicitWidth + 12
            height: root.vertical ? statRow.implicitHeight + 8 : statRow.implicitHeight + 4
            clip: true; radius: Math.min(cfg.statsRadius, Math.min(width, height) / 2); color: "transparent"
            border.width: cfg.statsBorder ? 1 : 0; border.color: Qt.alpha(stat.fg, 0.18)
            GridLayout {
                id: statRow; anchors.centerIn: parent
                flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight; rowSpacing: stat.ring ? 2 : 0
                columnSpacing: stat.ring ? 4 : 3
                RingGauge {
                    mid: stat.mid; visible: stat.ring; Layout.alignment: Qt.AlignCenter; size: stat.ringPx
                    strokeRatio: 0.08; minStroke: 1.2; level: stat.level; glyph: stat.icon; glyphFont: stat.iconFont
                    fg: stat.fg; warning: stat.warning
                    transform: Translate { x: stat.tn.iconX; y: stat.tn.iconY }
                }
                Text {
                    visible: !stat.ring; Layout.alignment: Qt.AlignCenter; text: stat.shownLabel
                    color: Qt.alpha(stat.fg, 0.75); font.family: stat.useIcon ? stat.iconFont : Theme.fontFamily
                    font.pixelSize: stat.useIcon ? stat.fontPx + 2 : stat.textPx
                    transform: Translate { x: stat.useIcon ? stat.tn.iconX : stat.tn.textX
                                           y: stat.useIcon ? stat.tn.iconY : stat.tn.y + stat.tn.textY }
                    renderType: Text.NativeRendering
                }
                Text {
                    visible: cfg.statsNumbers; Layout.alignment: Qt.AlignCenter; text: stat.shownValue; color: stat.fg
                    font.family: Theme.fontFamily; font.bold: true; font.pixelSize: stat.textPx
                    renderType: Text.NativeRendering
                    transform: Translate { x: stat.tn.textX; y: stat.tn.y + stat.tn.textY }
                }
            }
        }
    }
    component Slot: Loader {
        id: slot
        required property string modelData
        readonly property bool isSlot: true; readonly property bool dragAllowed: cfg.dragModules
        property bool dragging: false; property real dragDx: 0; property real dragDy: 0
        signal droppedAt(real sx, real sy)
        function cancelDrag() { dragging = false; dragDx = 0; dragDy = 0; }
        function finishDrag(sx, sy) { cancelDrag(); droppedAt(sx, sy); }
        visible: root.modVisible(modelData); Layout.alignment: Qt.AlignCenter; z: dragging ? 100 : 0
        opacity: dragging ? 0.75 : 1; transform: Translate { x: slot.dragDx; y: slot.dragDy }
        sourceComponent: root.comps[modelData] ?? root.comps.icon
        onLoaded: if (item.mid !== undefined) item.mid = modelData
    }
    component Panel: Rectangle {
        id: panel; property var model: []; property bool dragActive: false; readonly property Item lane: laneItem
        readonly property bool isPanel: true
        property int mergeSide: 0   // 1 = merged at the screen-left/top end, 2 = at the right/bottom end
        readonly property real along0: root.vertical ? y : x
        readonly property real alongLen: root.vertical ? height : width
        signal dropped(string modId, real sx, real sy)
        readonly property bool hasVisible: model.some(id => root.modVisible(id)); visible: hasVisible
        readonly property var visIds: model.filter(id => root.modVisible(id))
        readonly property int padAlong: root.islands ? 0
            : cfg.stripPad + 6 + (root.stripSections ? root.fg.cornerPad : 0)
        z: dragActive ? 100 : 0
        width: root.vertical ? root.panelThick : laneItem.implicitWidth + padAlong
        height: root.vertical ? laneItem.implicitHeight + padAlong : root.panelThick
        radius: root.barRadius; color: root.joined || root.islands ? "transparent" : root.bgColor
        border.width: !root.joined && !root.islands ? root.borderPx : 0; border.color: root.borderColor
        Loader {
            anchors.fill: parent; active: root.stripSections && !root.fg.frameMode; visible: active
            sourceComponent: ScreenFrame.Tab { geo: root.fg; mergeSide: panel.mergeSide }
        }
        Lane {
            id: laneItem; anchors.centerIn: parent; gap: root.islands ? root.effGap + root.islandGapPx : 0
            Repeater {
                model: root.groupsOf(panel.model)
                delegate: Rectangle {
                    id: isl
                    required property var modelData
                    readonly property Item lane: islLane; readonly property int pad: root.islands ? 4 + root.modPadPx : 0
                    property bool dragActive: false; visible: modelData.some(id => root.modVisible(id))
                    z: dragActive ? 100 : 0; Layout.alignment: Qt.AlignCenter
                    implicitWidth: root.vertical ? root.panelThick : islLane.implicitWidth + pad
                    implicitHeight: root.vertical ? islLane.implicitHeight + pad : root.panelThick
                    radius: root.barRadius; color: root.islands ? root.bgColor : "transparent"
                    border.width: root.islands ? root.borderPx : 0; border.color: root.borderColor
                    onDragActiveChanged: panel.dragActive = dragActive
 
                    Lane {
                        id: islLane; anchors.centerIn: parent; gap: root.modPadPx
                        Repeater {
                            model: isl.modelData
                            delegate: Slot {
                                id: slotD; onDroppedAt: (sx, sy) => panel.dropped(slotD.modelData, sx, sy)
                                onDraggingChanged: isl.dragActive = dragging
                            }
                        }
                    }
                }
            }
        }
    }
    component MarqueeStrip: Item {
        id: strip
        readonly property int glyphGap: 9
        readonly property var tn: root.tune("media", root.vertical)
        // screen-space offset -> this (possibly rotated) strip's local axes
        function lx(sx, sy) { return !root.vertical ? sx : root.edge === "left" ? -sy : sy }
        function ly(sx, sy) { return !root.vertical ? sy : root.edge === "left" ? sx : -sx }
        // widest of both glyphs, so toggling play/pause never shifts the title
        readonly property real glyphW: cfg.mediaIcon === "none" ? 0
            : Math.ceil(cfg.mediaIcon === "music" ? gMusic.width : Math.max(gPlay.width, gPause.width))
        readonly property real glyphSpace: glyphW > 0 ? glyphW + glyphGap : 0
        readonly property real titleW: Math.min(mq.textW, mq.maxW)
        readonly property real totalW: glyphSpace + titleW
        TextMetrics { id: gMusic; text: "\uDB81\uDF5A"; font.family: Theme.iconFont; font.pixelSize: root.sz.mq }
        TextMetrics { id: gPlay;  text: "\ueb2c"; font.family: Theme.iconFont; font.pixelSize: root.sz.mq }
        TextMetrics { id: gPause; text: "\uead1"; font.family: Theme.iconFont; font.pixelSize: root.sz.mq }
        // fixed icon
        Item {
            id: iconBox
            visible: cfg.mediaIcon !== "none"
            width: strip.glyphW; height: parent.height
            Text {
                anchors.centerIn: parent
                readonly property real nudgeX: strip.tn.iconX + (root.vertical && cfg.mediaIcon === "music" ? -1 : 0)
                anchors.horizontalCenterOffset: strip.lx(nudgeX, strip.tn.iconY)
                anchors.verticalCenterOffset: (root.vertical ? 0 : root.iconYOffset) + strip.ly(nudgeX, strip.tn.iconY)
                text: mq.glyph; color: Theme.text; font.family: Theme.iconFont
                opacity: cfg.mediaIcon === "music" ? 1 : 0.8   // dim play/pause only
                font.pixelSize: root.sz.mq + (!root.vertical && cfg.mediaIcon === "music" ? 1 : 0)
                rotation: root.vertical ? (root.edge === "left" ? 90 : -90) : 0
                renderType: Text.NativeRendering
            }
        }
        // fade mask for the scrolling title
        readonly property int fadePx: 10
        Rectangle {
            id: fadeMask
            width: strip.titleW; height: strip.height
            visible: false; layer.enabled: mq.animating
            readonly property real edge: Math.min(0.45, strip.fadePx / Math.max(1, width))
            property real leftAlpha: mq.x < 0 ? 0 : 1    // 1 = no fade on the left
            Behavior on leftAlpha { NumberAnimation { duration: 200 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, fadeMask.leftAlpha) }
                GradientStop { position: fadeMask.edge; color: "black" }
                GradientStop { position: 1 - fadeMask.edge; color: "black" }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        // scrolling title
        Item {
            x: strip.glyphSpace + strip.lx(strip.tn.textX, strip.tn.textY)
            y: strip.ly(strip.tn.textX, strip.tn.textY)
            width: strip.titleW; height: parent.height; clip: true
            layer.enabled: mq.animating || root.vertical
            layer.textureSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio),
                                       Math.ceil(height * Screen.devicePixelRatio))
            layer.effect: MultiEffect {
                maskEnabled: mq.animating; maskSource: fadeMask
                maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
            }
            Row {
                x: mq.animating ? mq.x : 0; spacing: mq.gap
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: root.vertical ? 0 : root.iconYOffset
                Repeater {
                    model: mq.animating ? 2 : 1
                    delegate: Text {
                        required property int index
                        text: mq.text; color: Theme.text; font.family: Theme.fontFamily
                        font.pixelSize: root.sz.mq
                        renderType: Text.NativeRendering
                        width: index === 0 ? (mq.animating ? mq.textW : strip.titleW)
                                           : implicitWidth
                        elide: index === 0 && !mq.animating ? Text.ElideRight : Text.ElideNone
                    }
                }
            }
        }
    }
    Component {
        id: iconC
        Mod {
            id: ic; property var def: root.defMap[mid] ?? ({}); readonly property bool isNotif: mid === "notif"
            readonly property bool isSettings: mid === "settings"
            readonly property bool isPower: mid === "power"                                   // NEW
            baseSize: root.sz.icon - 2
            text: isNotif && root.notifDnd ? "\uec08" : (def.g ?? ""); tip: isNotif ? root.notifTip : (def.tip ?? "")
            primaryHint: isSettings ? root.actionHint(cfg.settingsPrimary) : (def.hint ?? "")
            secondaryHint: mid === "launcher" ? "Launcher settings"
                         : isSettings ? root.actionHint(cfg.settingsSecondary)
                         : isNotif ? (root.notifDnd ? "Turn off DND" : "Turn on DND")
                         : isPower ? "Appearance settings"                                    // NEW
                         : ""
            tertiaryHint: isSettings ? root.actionHint(cfg.settingsTertiary) : ""
            noSecondary: isSettings && cfg.settingsSecondary === "none"
            onPrimary: {
                if (isSettings)
                root.doAction(cfg.settingsPrimary);
                else if (isNotif)
                root.openSidepanelAt(null);   // same placement as the clock (centred)
                else if (def.cmd)
                root.run(def.cmd);
            }
            onSecondary: {
                if (mid === "launcher") root.run("qs ipc call settings launcher");
                else if (isSettings) root.doAction(cfg.settingsSecondary);
                else if (isNotif) root.toggleDnd();
                else if (isPower) root.run("qs ipc call settings appearance");                // NEW
             }
            onTertiary: if (isSettings) root.doAction(cfg.settingsTertiary)
            Rectangle {
                visible: ic.isNotif && root.notifCount > 0; anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenterOffset: Math.round(root.sz.icon / 2) - 3
                anchors.verticalCenterOffset: -Math.round(root.sz.icon / 2) + (root.vertical ? 4 : 2)
                width: Math.max(height, badgeText.implicitWidth + 4)
                height: Math.max(11, badgeText.implicitHeight + 1); radius: height / 2
                color: root.bgColor
                Text {
                    id: badgeText; anchors.centerIn: parent; text: root.notifCount > 9 ? "9+" : root.notifCount
                    color: Theme.text; font.family: Theme.fontFamily; font.pixelSize: Math.max(8, root.s(8))
                    font.bold: true; renderType: Text.NativeRendering
                }
            }
        }
    }
    Component {
        id: clockC
        Mod {
            id: clockMod
            padX: root.joined ? 0 : Math.round((root.vertical ? 28 : 16) * root.bs)
            function act(a) {
                if (a === "calendar") root.openSidepanelAt(null);
                else root.doAction(a);
            }
            rich: true; baseSize: Math.max(4, Math.round(root.sz.clock * cfg.clockScale)); text: root.clockRichText(clk.date)
            vtext: root.clockRichV(clk.date); tip: Qt.formatDate(clk.date, "dddd, d MMMM yyyy")
            primaryHint: root.actionHint(cfg.clockPrimary); secondaryHint: root.actionHint(cfg.clockSecondary)
            tertiaryHint: root.actionHint(cfg.clockTertiary); noSecondary: secondaryHint === ""
            onPrimary: act(cfg.clockPrimary); onSecondary: act(cfg.clockSecondary); onTertiary: act(cfg.clockTertiary)
        }
    }
    SystemClock {
        id: clk; enabled: root.hosts("clock"); precision: cfg.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    Component {
        id: weatherC
        Mod {
            id: wxMod
            glyph: cfg.weatherIcon ? root.wxGlyph(root.wxCode) : ""
            vglyph: root.wxGlyph(root.wxCode)
            text: cfg.weatherIcon || !root.wxOk ? root.wxTemp
                : root.wxText + (root.wxTemp !== "" ? "  " + root.wxTemp : "")
            vtext: root.wxTemp
            glyphSize: root.sz.icon - 2; baseSize: root.sz.clock; bold: true
            tip: root.wxTip; primaryHint: "Weather panel"; secondaryHint: "Bar settings"; tertiaryHint: "Refresh"
            onPrimary: root.openSidepanelAt(null, "weather"); onSecondary: root.openSettings()
            onTertiary: root.refreshWeather()
        }
    }
    Component {
        id: ethIconC
        Item {
            implicitWidth: root.sz.icon - 3; implicitHeight: root.sz.icon - 3
            transform: Translate { x: root.vertical ? 2 : 1; y: root.vertical ? 1 : 0 }
            Image {
                id: ethImg; anchors.fill: parent; visible: false
                sourceSize: Qt.size(width, height); smooth: true; asynchronous: true
                fillMode: Image.PreserveAspectFit
                source: Quickshell.iconPath("network-wired-symbolic", true)
                        || Quickshell.iconPath("network-wired", true)
            }
            MultiEffect {
                anchors.fill: ethImg; source: ethImg; colorization: 1.0
                brightness: 0.4
                colorizationColor: Theme.accent
            }
        }
    }
    Component {
        id: netC
        Mod {
            glyphSize: root.sz.icon - 2; glyph: root.netGlyph
            iconComp: root.netState === "ethernet" ? ethIconC : null
            tone: root.netOff ? "off" : "ok"
            warning: root.netState === "disconnected" && root.wifiOn; tip: root.netTip
            primaryHint: "Network settings"; secondaryHint: root.wifiOn ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            onPrimary: root.run("qs ipc call settings network"); onSecondary: root.toggleWifi()
        }
    }
    Component {
        id: netSpeedC
        Mod {
            id: ns
            baseSize: root.sz.stat
            text: "↓ " + root.rateText(SystemStats.netDown) + "  ↑ " + root.rateText(SystemStats.netUp)
            vtext: "↓\n" + root.rateText(SystemStats.netDown) + "\n↑\n" + root.rateText(SystemStats.netUp)
            tip: "Network speed: ↓ " + root.rateLong(SystemStats.netDown) + " · ↑ " + root.rateLong(SystemStats.netUp)
            primaryHint: "System settings"
            onPrimary: root.run("qs ipc call settings system")
            // fixed width in horizontal bars, so changing digits don't make the bar jitter
            TextMetrics {
                id: nsSample
                text: "↓ 999M  ↑ 999M"
                font.family: Theme.fontFamily
                font.pixelSize: ns.baseSize + ns.tn.textSize
            }
            implicitWidth: root.vertical ? root.panelThick : Math.ceil(nsSample.advanceWidth) + ns.padEff + ns.basePad
        }
    }
    Component {
        id: btC
        Mod {
            glyphSize: root.sz.icon - 2; glyph: root.btGlyph; glyphFont: Theme.tablerFont
            tone: !root.btOn ? "off" : root.btConnectedNames.length > 0 ? "connected" : "idle"; disabled: !root.hasBt
            disabledReason: "No Bluetooth adapter"; tip: root.btTip; primaryHint: "Bluetooth settings"
            secondaryHint: root.btOn ? "Turn Bluetooth off" : "Turn Bluetooth on"
            onPrimary: root.run("qs ipc call settings bluetooth"); onSecondary: BluetoothState.togglePower()
        }
    }

    Component {
        id: cpuC
        StatBadge {
            label: "CPU"; icon: "\uEF8E"; iconFont: Theme.tablerFont; pct: root.cpuUsage
            tip: "CPU usage: " + root.cpuUsage + "%"
        }
    }
    Component {
        id: ramC
        StatBadge {
            label: "RAM"; icon: "\uD800\uDEB7"; iconFont: Theme.tablerFont; pct: root.memPercent
            tip: "Memory: " + root.memUsedG.toFixed(1) + " / " + root.memTotalG.toFixed(1)
                 + " GiB (" + root.memPercent + "%)"
        }
    }
    Component {
        id: gpuC
        StatBadge {
            label: "GPU"; icon: "\uD800\uDE99"; iconFont: Theme.tablerFont; known: root.gpuHasUsage
            pct: root.gpuUsage; tip: root.gpuHasUsage ? "GPU usage: " + root.gpuUsage + "%" : "GPU usage: unavailable"
        }
    }
    Component {
        id: cpuTempC
        StatBadge {
            label: "CPUT"; icon: "\uEB38"; iconFont: Theme.tablerFont
            isTemp: true; known: root.cpuTemp >= 0; pct: root.cpuTemp; tip: root.tempTip("CPU", root.cpuTemp)
        }
    }
    Component {
        id: gpuTempC
        StatBadge {
            label: "GPUT"; icon: "\uEB38"; iconFont: Theme.tablerFont
            isTemp: true; known: root.gpuTemp >= 0; pct: root.gpuTemp; tip: root.tempTip("GPU", root.gpuTemp)
        }
    }
    Component {
        id: wsDotsC
        Item {
            id: wd0
            readonly property var tn: root.tune("ws", root.vertical)
            implicitWidth: root.vertical ? root.panelThick : wsLane.implicitWidth + 12
            implicitHeight: wsLane.implicitHeight + (root.vertical ? 12 : 0)
            Lane {
                id: wsLane; anchors.centerIn: parent; gap: root.wsGapPx
                anchors.horizontalCenterOffset: wd0.tn.x + wd0.tn.iconX
                anchors.verticalCenterOffset: wd0.tn.y + wd0.tn.iconY
                Repeater {
                    model: Hyprland.workspaces
                    delegate: Rectangle {
                        id: dot
                        required property var modelData
                        readonly property bool wide: modelData.focused && !root.wsNumbers
                        visible: modelData.id > 0
                        Layout.alignment: Qt.AlignCenter
                        implicitWidth: !root.vertical && wide ? Math.round(root.wsBoxPx * 3.2) : root.wsBoxPx
                        implicitHeight: root.vertical && wide ? Math.round(root.wsBoxPx * 2.4) : root.wsBoxPx
                        radius: root.wsBoxPx / 2
                        color: modelData.urgent ? Theme.danger
                             : modelData.focused ? Qt.alpha(Theme.accent2, 0.5)
                             : dotMa.containsMouse ? Theme.accent2
                             : Qt.alpha(Theme.text, 0.2)
                        Behavior on implicitWidth { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutQuad } }
                        Behavior on implicitHeight { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutQuad } }
                        Loader {
                            anchors.centerIn: parent
                            active: cfg.wsText
                            sourceComponent: Text {
                                text: dot.modelData.id; color: Theme.text; font.family: Theme.fontFamily
                                font.pixelSize: Math.max(4, Math.round(root.wsBoxPx * 0.62 * cfg.wsTextScale)) + wd0.tn.textSize
                                font.bold: dot.modelData.focused
                                renderType: Text.NativeRendering
                                transform: Translate { x: wd0.tn.textX; y: wd0.tn.textY }
                            }
                        }
                        DMouseArea {
                            id: dotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton; onPressed: dotTip.dismiss()
                            onClicked: mouse => {
                                if (dotMa.suppressClick) return;
                                if (mouse.button === Qt.RightButton) root.openSettings();
                                else Hyprland.dispatch("hl.dsp.focus({ workspace = " + dot.modelData.id + " })");
                            }
                        }
                        Tip {
                            id: dotTip; hot: dotMa.containsMouse
                            title: "Workspace " + dot.modelData.id
                                   + (dot.modelData.urgent ? " · urgent" : dot.modelData.focused ? " · focused" : "")
                            hints: cfg.tooltipHints ? root.wsHints : ""
                        }
                    }
                }
            }
            WheelHandler {
                enabled: cfg.wsScroll; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => root.wsWheel(e.angleDelta.y)
            }
        }
    }
Component {
    id: wsMinC
    Item {
        id: wm
        readonly property int dotPx: Math.max(2, Math.round(3 * root.bs))
        readonly property int hit: dotPx + 2
        readonly property int circle: root.vertical
            ? Math.max(8, Math.min(Math.round(root.wsBoxPx * 1.5), root.panelThick - hit - 2))
            : Math.max(8, Math.min(Math.round(root.wsBoxPx * 1.5), root.panelThick - 4))
        readonly property var focusedWs: Hyprland.focusedWorkspace
        readonly property int focusedId: focusedWs ? focusedWs.id : 0
        readonly property int perRow: Math.max(1, Math.floor((root.panelThick - 6) / hit))
        readonly property int perCol: Math.max(1, Math.floor((root.panelThick - 4) / hit))
        readonly property int wsCount: Math.max(1, Hyprland.workspaces.values.length)
        readonly property var tn: root.tune("ws", root.vertical)
        implicitWidth: root.vertical ? root.panelThick : lay.implicitWidth + 12
        implicitHeight: root.vertical ? lay.implicitHeight + 4 : root.panelThick

        GridLayout {
            id: lay; anchors.centerIn: parent
            anchors.horizontalCenterOffset: wm.tn.x
            anchors.verticalCenterOffset: wm.tn.y
            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rowSpacing: root.vertical ? 0 : 2; columnSpacing: root.vertical ? 3 : 3

            Rectangle {
                visible: cfg.wsText
                Layout.alignment: Qt.AlignCenter
                implicitWidth: root.vertical ? wm.circle : Math.ceil(wsNum.implicitWidth)
                implicitHeight: root.vertical ? Math.ceil(wsNum.implicitHeight) : wm.circle
                radius: width / 2
                color: "transparent"; border.width: 0
                Text {
                    id: wsNum
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: wm.tn.textX
                    anchors.verticalCenterOffset: wm.tn.y + wm.tn.textY
                    text: wm.focusedId > 0 ? wm.focusedId : ""
                    color: wmMa.containsMouse ? Theme.accent2 : Theme.text
                    font.family: Theme.fontFamily; font.bold: true
                    // same size formula as StatBadge's `wantedPx`
                    font.pixelSize: root.vertical
                        ? Math.max(4, Math.round(10 * cfg.statsScale * cfg.scale * cfg.barScale * cfg.wsTextScale)) + wm.tn.textSize
                        : Math.max(4, Math.round(root.sz.clock * cfg.clockScale)) + wm.tn.textSize
                    renderType: Text.NativeRendering
                }
            }
            Grid {
                Layout.alignment: Qt.AlignCenter
                flow: root.vertical ? Grid.LeftToRight : Grid.TopToBottom
                transform: Translate { x: wm.tn.iconX; y: wm.tn.iconY }
                rows: 2
                columns: root.vertical
                    ? Math.max(1, Math.min(wm.perRow, Math.ceil(wm.wsCount / 2)))
                    : Math.max(1, Math.ceil(wm.wsCount / 2))
                spacing: 0
                Repeater {
                    model: Hyprland.workspaces
                    delegate: Item {
                        id: wd
                        required property var modelData
                        visible: modelData.id > 0
                        width: wm.hit; height: wm.hit
                        // purely visual: no mouse input
                        Rectangle {
                            anchors.centerIn: parent; width: wm.dotPx; height: wm.dotPx; radius: width / 2
                            color: wd.modelData.urgent ? Theme.danger
                                 : wd.modelData.focused ? Theme.accent2
                                 : Qt.alpha(Theme.text, 0.3)
                        }
                    }
                }
            }
        }
        // single mouse area over the whole module: drag from anywhere, right-click = settings
        DMouseArea {
            id: wmMa; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onPressed: wmTip.dismiss()
            onClicked: mouse => {
                if (wmMa.suppressClick) return;
                if (mouse.button === Qt.RightButton) root.openSettings();
            }
        }
        Tip {
            id: wmTip; hot: wmMa.containsMouse
            title: "Workspace " + wm.focusedId
            hints: cfg.tooltipHints ? root.wsHints : ""
        }
        WheelHandler {
            enabled: cfg.wsScroll; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => root.wsWheel(e.angleDelta.y)
        }
    }
}
    Component {
        id: tasksC
        Item {
            id: tk
            readonly property int count: ToplevelManager.toplevels.values.length
            implicitWidth: root.vertical ? root.panelThick : tkLane.implicitWidth
            implicitHeight: root.vertical ? tkLane.implicitHeight
                                          : Math.max(root.panelThick - 2, root.taskIconPx + 6)
            Lane {
                id: tkLane
                anchors.centerIn: parent
                gap: root.taskGapPx
                Repeater {
                    model: ToplevelManager.toplevels
                    delegate: Interactive {
                        id: task
                        required property var modelData
                        Layout.alignment: Qt.AlignCenter
                        implicitWidth: root.vertical ? root.panelThick : root.taskIconPx + 10
                        implicitHeight: root.vertical ? root.taskIconPx + 10
                                                      : Math.max(root.panelThick - 2, root.taskIconPx + 6)
                        readonly property var streams: root.streamsFor(modelData.appId)
                        readonly property int appVol: streams.length > 0 ? Math.round(streams[0].audio.volume * 100) : -1
                        mid: "tasks"; active: modelData.activated; noHints: true
                        tip: root.appName(modelData.appId) + (appVol >= 0 ? " · " + appVol + "%" : "")
                        scrollHint: appVol >= 0 ? "App volume" : ""
                        onScrolled: delta => {
                            const d = root.notch("app:" + modelData.appId, delta);
                            if (d !== 0) root.appVolAdjust(modelData.appId, d);
                        }
                        readonly property var tn: root.tune("tasks", root.vertical)
                        primaryHint: "Focus window"; tertiaryHint: "Close window"; onPrimary: modelData.activate()
                        onTertiary: modelData.close()
                        Image {
                            id: appIcon; anchors.centerIn: parent; width: root.taskIconPx; height: root.taskIconPx
                            anchors.horizontalCenterOffset: task.tn.x + task.tn.iconX
                            anchors.verticalCenterOffset: task.tn.y + task.tn.iconY
                            sourceSize: Qt.size(width, height); asynchronous: true; smooth: true; visible: false
                            source: root.iconFor(task.modelData.appId)
                        }
                        MultiEffect {
                            anchors.fill: appIcon; source: appIcon; colorization: cfg.tasksColor === "accent" ? 1.0 : 0.0
                            colorizationColor: IconTune.color("tasks", task.modelData.activated ? "taskActive" : "normal")
                            opacity: task.modelData.activated ? 1 : 0.5
                            scale: IconTune.resolve("tasks", root.vertical).taskScale
                        }
                    }
                }
            }
        }
    }
Component {
    id: trayIconC
    Interactive {
        id: ti
        required property var modelData
        readonly property bool flyout: true
        readonly property bool attention: modelData.status === Status.NeedsAttention
        function hostItem() { return root.trayHostOf(ti); }
        function openMenu() { if (modelData.hasMenu) menuAnchor.open(); }

        visible: flyout || modelData.status !== Status.Passive
        Layout.alignment: Qt.AlignCenter
        implicitWidth: flyout ? root.trayIconPx + 14 : (root.vertical ? root.panelThick : root.trayIconPx + 10)
        implicitHeight: flyout ? root.trayIconPx + 10
                      : root.vertical ? root.trayIconPx + 8
                                      : Math.max(root.panelThick - 4, root.trayIconPx + 4)
        mid: "tray"; warning: attention; noHints: true
        tip: modelData.tooltipTitle !== "" ? modelData.tooltipTitle
           : modelData.title !== "" ? modelData.title : modelData.id
        primaryHint: "Activate"; secondaryHint: "Menu"
        tertiaryHint: "Secondary action"; scrollHint: "Scroll action"
        noSecondary: !modelData.hasMenu

        onPrimary: {
            if (modelData.onlyMenu && modelData.hasMenu) openMenu();
            else {
                modelData.activate();
                const h = hostItem();
                if (h) h.dismiss();
            }
        }
        onSecondary: openMenu()
        onTertiary: modelData.secondaryActivate()
        onScrolled: delta => {
            const d = root.notch("tray:" + modelData.id, delta);
            if (d !== 0) modelData.scroll(d * 120, false);
        }

        QsMenuAnchor {
            id: menuAnchor
            menu: ti.modelData.menu
            anchor.item: ti
            anchor.edges: root.trayEdge
            anchor.gravity: root.trayEdge
            anchor.adjustment: PopupAdjustment.Slide
            onOpened: { const h = ti.hostItem(); if (h) h.menuOpen = true; }
            onClosed: { const h = ti.hostItem(); if (h) h.menuOpen = false; }
        }
        Image {
            id: trayImg
            anchors.centerIn: parent
            width: root.trayIconPx; height: root.trayIconPx
            sourceSize: Qt.size(width, height)
            asynchronous: true; smooth: true; fillMode: Image.PreserveAspectFit
            visible: false
            source: ti.modelData.icon
        }
        MultiEffect {
            anchors.fill: trayImg; source: trayImg
            colorization: cfg.tasksColor === "accent" ? 1.0 : 0.0
            colorizationColor: IconTune.color("tasks", ti.attention ? "taskActive" : "normal")
            opacity: ti.attention ? 1 : 0.5
        }
    }
}

Component {
    id: trayArrowC
    Mod {
        id: arrow
        property bool open: false
        mid: "tray"; glyphSize: Math.round((root.sz.icon - 2) * cfg.trayArrowScale); glyph: root.trayChevron(open)
        tip: "System tray"; primaryHint: open ? "Hide tray" : "Show tray"
        noSecondary: true; noTip: open
        onPrimary: open = !open

        LazyLoader {
            active: arrow.open && SystemTray.items.values.length > 0
            PopupWindow {
                id: pop
                readonly property var win: arrow.QsWindow.window
                readonly property point p: win.contentItem.mapFromItem(arrow, 0, 0)
                readonly property int gap: 8 + root.effEdge
                readonly property int count: Math.max(1, SystemTray.items.values.length)
                anchor.window: win
                anchor.adjustment: PopupAdjustment.Slide
                anchor.rect.x: root.vertical
                ? (root.edge === "left" ? p.x + arrow.width + gap : p.x - implicitWidth - gap)
                : p.x + (arrow.width - implicitWidth) / 2
                anchor.rect.y: root.vertical
                ? p.y + (arrow.height - implicitHeight) / 2
                : (root.edge === "top" ? p.y + arrow.height + gap : p.y - implicitHeight - gap)
                implicitWidth: card.implicitWidth; implicitHeight: card.implicitHeight
                color: "transparent"; visible: true
                HyprlandFocusGrab {
                    windows: [pop, arrow.QsWindow.window]
                    active: !card.menuOpen
                    onCleared: arrow.open = false
                    }
                    Rectangle {
                        id: card
                        readonly property bool isTrayHost: true
                        property bool menuOpen: false
                        function dismiss() { arrow.open = false; }
                        anchors.fill: parent
                        implicitWidth: root.vertical ? arrow.width : grid.implicitWidth + 12
                        implicitHeight: root.vertical ? grid.implicitHeight + 12 : arrow.height
                        radius: Math.min(cfg.radius, Math.min(width, height) / 2); color: root.bgColor
                        border.width: root.borderPx; border.color: root.borderColor
                        GridLayout {
                            id: grid; anchors.centerIn: parent
                            columns: root.vertical ? 1 : pop.count
                            rowSpacing: 2; columnSpacing: 2
                            Repeater { model: SystemTray.items; delegate: trayIconC }
                        }
                    }
                }
            }
        }
    }

Component {
    id: trayC
    Lane {
        gap: root.taskGapPx
        Loader {
            Layout.alignment: Qt.AlignCenter
            sourceComponent: trayArrowC
        }
    }
}
    Component {
        id: mediaC
        Interactive {
            readonly property bool playing: mq.playing
            readonly property bool minimal: cfg.mediaStyle === "minimal"
            readonly property real len: minimal ? dots.width : strip.totalW
            implicitWidth: root.vertical ? root.panelThick : len + 14; implicitHeight: root.vertical ? len + 14 : Math.max(18, minimal ? dots.height : 0)
            tip: mq.text; primaryHint: playing ? "Pause" : "Play"; secondaryHint: "Next track"
            tertiaryHint: "Previous track"; onPrimary: root.mediaAct("toggle"); onSecondary: root.mediaAct("next")
            onTertiary: root.mediaAct("prev")
            Item {
                id: dots
                visible: minimal
                readonly property int count: cfg.mediaVizBars
                readonly property int dotPx: cfg.mediaVizDot
                readonly property int maxH: Math.max(cfg.mediaVizHeight, cfg.mediaVizDot)
                // never narrower than the bars themselves (1 px gaps)
                width: Math.max(cfg.mediaVizWidth, count * dotPx + (count - 1))
                readonly property real gap: count > 1 ? (width - count * dotPx) / (count - 1) : 0
                height: Math.max(22, maxH)
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: strip.tn.x
                anchors.verticalCenterOffset: strip.tn.y
                rotation: root.vertical ? (root.edge === "left" ? -90 : 90) : 0

                Repeater {
                    model: dots.count
                    delegate: Rectangle {
                        required property int index
                        readonly property real c: (dots.count - 1) / 2
                        readonly property real env: 1 - Math.abs(index - c) / (c + 1)
                        readonly property bool live: mq.levels.length > 0
                        readonly property real raw: live ? (mq.levels[index] ?? 0) : 0
                        // gain, then a curve that lifts quiet parts so small changes are visible
                        readonly property real level: live
                            ? Math.min(1, raw * 1.2 * cfg.mediaVizSens / 100)
                            : env * 0.3          // resting taper when paused / before the first frame
                        x: index * (dots.dotPx + dots.gap)
                        width: dots.dotPx
                        height: dots.dotPx + (dots.maxH - dots.dotPx) * level
                        radius: cfg.mediaVizRound ? width / 2 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        opacity: cfg.mediaVizFade ? 0.45 + 0.55 * env : 1
                        Behavior on height { NumberAnimation { duration: 33 } }
                    }
                }
            }
            MarqueeStrip {
                id: strip
                visible: !minimal
                anchors.centerIn: parent; width: 2 * Math.ceil(totalW / 2); height: 18
                anchors.horizontalCenterOffset: tn.x
                anchors.verticalCenterOffset: tn.y
                rotation: root.vertical ? (root.edge === "left" ? -90 : 90) : 0
            }
        }
    }
    Component {
        id: volumeC
        Mod {
            id: vol; meter: true; readonly property var sink: Pipewire.defaultAudioSink
            readonly property bool ready: !!(sink && sink.audio)
            readonly property real level: ready ? sink.audio.volume : 0
            readonly property bool muted: ready ? sink.audio.muted : false
            readonly property string speaker: muted || level <= 0 ? "\uF1C3" : "\uEB51"
            glyphFont: Theme.tabler300Font
            meterScale: cfg.volScale; ringOn: cfg.volRing; labelOn: cfg.volLabel; labelText: "VOL"
            numText: cfg.volNumber && ready
                ? String(muted ? 0 : Math.round(level * 100)) + (cfg.volPercent ? "%" : "") : ""
            ringLevel: muted ? 0 : level; ringGlyph: speaker; plainGlyph: speaker; warning: muted; disabled: !ready
            disabledReason: "No audio output available"
            tip: !ready ? "Volume" : muted ? "Volume: muted" : "Volume: " + Math.round(level * 100) + "%"
            primaryHint: "Audio settings"; secondaryHint: "Mute / unmute"; scrollHint: "Adjust volume"
            onPrimary: root.run("qs ipc call settings sound")
            onSecondary: root.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
            onScrolled: delta => {
                if (!ready) return;
                const dir = root.notch("vol", delta);
                if (dir === 0) return;
                const next = root.snapStep(Math.round(sink.audio.volume * 100), Math.max(1, cfg.volStep), dir);
                sink.audio.volume = Math.max(0, Math.min(cfg.volMax, next)) / 100;
            }
        }
    }
    Component {
        id: batteryC
        Mod {
            id: bat; meter: true; meterScale: cfg.batScale; ringOn: cfg.batRing; labelOn: cfg.batLabel; labelText: "BAT"
            numText: cfg.batNumber ? String(root.batPct) + (cfg.batPercent ? "%" : "") : ""
            ringLevel: root.batPct / 100; ringGlyph: "\uDB80\uDC79"; plainGlyph: root.vertical ? "" : root.batGlyphV
            plainIcon: root.vertical ? batHoriz : null; warning: root.batLow; tip: root.batTip
            Component {
                id: batHoriz
                Item {
                    id: ico
                    transform: Scale {
                        xScale: 0.9; yScale: 1.0; origin.x: ico.width / 2; origin.y: ico.height / 2
                    }
                    readonly property int bodyW: Math.round(bat.glyphSize * 1.25)
                    readonly property int bodyH: Math.round(bat.glyphSize * 0.68); readonly property int nubW: 2
                    TextMetrics {
                        id: refGlyph; text: "\uDB81\uDD7E"; font.family: Theme.iconFont; font.pixelSize: bat.glyphSize
                    }
                    implicitWidth: bodyW + nubW; implicitHeight: Math.max(refGlyph.height, bodyH)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: ico.bodyW; height: ico.bodyH; radius: 2
                        color: "transparent"; border.width: 1; border.color: Qt.alpha(bat.fg, 0.9)
                        Rectangle {
                            x: 2; y: 2; height: parent.height - 4
                            width: root.batPct > 0
                                   ? Math.max(1, Math.round((parent.width - 4) * Math.min(100, root.batPct) / 100))
                                   : 0
                            radius: 1; color: bat.fg
                        }
                    }
                    Rectangle {
                        x: ico.bodyW; anchors.verticalCenter: parent.verticalCenter; width: ico.nubW
                        height: Math.round(ico.bodyH * 0.4); radius: 1; color: Qt.alpha(bat.fg, 0.9)
                    }
                }
            }
        }
    }
    Component {
        id: brightC
        Mod {
            id: br; meter: true; readonly property string look: cfg.lightIcons === "star" ? "star" : "normal"
            ringOn: cfg.brightRing; ringLevel: root.brightLevel; ringGlyph: look === "star" ? "\u2726" : "\uf185"
            plainGlyph: ringGlyph; variant: look; disabled: !root.hasBacklight
            disabledReason: "No backlight detected"; tip: root.brightTip; primaryHint: "Quick actions"
            secondaryHint: "Bar settings"; scrollHint: "Adjust brightness"; onPrimary: root.qa(["toggle"])
            onSecondary: root.openSettings()
            onScrolled: delta => { const d = root.notch("bright", delta); if (d !== 0) root.brightAdjust(d); }
        }
    }
    Component {
        id: nightC
        Mod {
            id: ng; meter: true; readonly property string look: cfg.lightIcons === "star" ? "star" : "normal"
            ringOn: cfg.nightRing; ringLevel: root.nightLevel; ringGlyph: look === "star" ? "\u2727" : "\uf186"
            plainGlyph: ringGlyph; variant: look; active: root.nightOn; tip: root.nightTip
            primaryHint: root.nightOn ? "Turn night light off" : "Turn night light on"; secondaryHint: "Quick actions"
            scrollHint: "Adjust temperature"; onPrimary: root.toggleNight(); onSecondary: root.qa(["toggle"])
            onScrolled: delta => { const d = root.notch("night", delta); if (d !== 0) root.nightAdjust(d); }
        }
    }

    Variants {
        model: root.edgeLive && (root.hasMods || BarBus.dragging) ? root.screenList : []
        PanelWindow {
            id: bar
            required property var modelData
            screen: modelData
            anchors {
                top: root.frameOn || root.edge !== "bottom"; bottom: root.frameOn || root.edge !== "top"
                left: root.frameOn || root.edge !== "right"; right: root.frameOn || root.edge !== "left"
            }
            implicitWidth: root.frameOn ? 0 : (root.vertical ? root.panelThick + root.effEdge : 0)
            implicitHeight: root.frameOn ? 0 : (root.vertical ? 0 : root.panelThick + root.effEdge)
            exclusionMode: ExclusionMode.Ignore   // space is reserved by the separate reserve window below
            color: "transparent"
            visible: root.barVisible
            mask: Region {
                Region { x: frame.x + startPanel.x; y: frame.y + startPanel.y; width: startPanel.visible ? startPanel.width : 0; height: startPanel.visible ? startPanel.height : 0 }
                Region { x: frame.x + midLeftPanel.x; y: frame.y + midLeftPanel.y; width: midLeftPanel.visible ? midLeftPanel.width : 0; height: midLeftPanel.visible ? midLeftPanel.height : 0 }
                Region { x: frame.x + clockPanel.x; y: frame.y + clockPanel.y; width: clockPanel.visible ? clockPanel.width : 0; height: clockPanel.visible ? clockPanel.height : 0 }
                Region { x: frame.x + midRightPanel.x; y: frame.y + midRightPanel.y; width: midRightPanel.visible ? midRightPanel.width : 0; height: midRightPanel.visible ? midRightPanel.height : 0 }
                Region { x: frame.x + endPanel.x; y: frame.y + endPanel.y; width: endPanel.visible ? endPanel.width : 0; height: endPanel.visible ? endPanel.height : 0 }
            }
            // ---- multi-edge helpers (valid because Ignore gives a fixed, full-length window) ----
            readonly property real ox: root.edge === "right" ? screen.width - width : 0
            readonly property real oy: root.edge === "bottom" ? screen.height - height : 0
            readonly property string busKey: root.edge + ":" + bar.modelData.name
            function toScreen(x, y) { return Qt.point(ox + x, oy + y); }
            function toLocal(x, y) { return Qt.point(x - ox, y - oy); }
            // nearest screen edge; the current edge gets a 48px head start so it doesn't flicker
            function edgeAt(sx, sy) {
                const d = { top: sy, bottom: screen.height - sy, left: sx, right: screen.width - sx };
                // in a corner zone (near one horizontal AND one vertical edge) there is no head start,
                // so the diagonal decides and both the v and h edge are reachable
                const reach = Math.max(cfg.insetH, cfg.insetV) + root.panelThick + root.effEdge + 48;
                const nearH = d.top < reach || d.bottom < reach;
                const nearV = d.left < reach || d.right < reach;
                if (!(nearH && nearV)) d[root.edge] -= 48;
                let best = root.edge;
                for (const e of root.edges) if (d[e] < d[best]) best = e;
                return best;
            }
            // reassign (not mutate) so bindings on BarBus.bars update when bars come and go
            Component.onCompleted: { const n = Object.assign({}, BarBus.bars); n[busKey] = bar; BarBus.bars = n; }
            Component.onDestruction: {
                if (BarBus.bars[busKey] !== bar) return;
                const n = Object.assign({}, BarBus.bars); delete n[busKey]; BarBus.bars = n;
            }
            // read by ScreenFrame.Overlay in every bar window on this screen
            readonly property var frameSpans: root.fg.toWindowSpans(frame.flipSpans)
            readonly property real frameDepth: root.panelThick + root.effEdge
            readonly property bool frameHasMods: root.hasMods
            // window-local point -> {sec, idx} a drop there would get on THIS bar
            function resolveDrop(lx, ly, modId) {
                const pt = frame.mapFromItem(null, lx, ly);
                const pos = root.vertical ? pt.y : pt.x;
                const panels = {
                    start: startPanel, midLeft: midLeftPanel, center: clockPanel,
                    midRight: midRightPanel, end: endPanel
                };
                let sec = null;
                for (const k of root.sections) {
                    const p = panels[k];
                    if (!p.visible) continue;
                    const a = root.vertical ? p.y : p.x;
                    const b = a + (root.vertical ? p.height : p.width);
                    if (pos >= a && pos <= b) { sec = k; break; }
                }
                if (sec === null) {
                    const targets = {
                        start: startPanel.visible ? (frame.startBeg + frame.startEnd) / 2 : 0,
                        midLeft: frame.midLeftC,
                        center: frame.axisLen / 2,
                        midRight: frame.midRightC,
                        end: endPanel.visible ? (frame.endBeg + frame.endFin) / 2 : frame.axisLen
                    };
                    let best = Infinity;
                    for (const k of root.sections) {
                        const d = Math.abs(pos - targets[k]);
                        if (d < best) { best = d; sec = k; }
                    }
                }
                const panel = panels[sec];
                const list = root.listOf(root.edge, sec);
                const slots = {};
                for (const isl of panel.lane.children) {
                    if (!isl.lane) continue;
                    for (const ch of isl.lane.children)
                        if (ch.isSlot === true) slots[ch.modelData] = ch;
                }
                let idx = 0;
                for (let i = 0; i < list.length; i++) {
                    const sl = slots[list[i]];
                    if (list[i] === modId || !sl || !sl.visible) continue;
                    const c = sl.mapToItem(frame, sl.width / 2, sl.height / 2);
                    if ((root.vertical ? c.y : c.x) < pos) idx = i + 1;
                }
                return { sec: sec, idx: idx };
            }
            function dropModule(modId, sx, sy) {
                const sc = toScreen(sx, sy);
                const e = edgeAt(sc.x, sc.y);
                const tgt = e === root.edge ? bar : BarBus.bars[e + ":" + bar.modelData.name];
                let r = { sec: "end", idx: 1000000 };
                if (tgt) { const p = tgt.toLocal(sc.x, sc.y); r = tgt.resolveDrop(p.x, p.y, modId); }
                root.moveToIndex(modId, e, r.sec, r.idx);
                const now = root.placeOf(modId);
            }
            Item {
                id: barStrip
                z: 20
                x: root.edge === "right" ? parent.width - width : 0
                y: root.edge === "bottom" ? parent.height - height : 0
                width: root.vertical ? root.panelThick + root.effEdge : parent.width
                height: root.vertical ? parent.height : root.panelThick + root.effEdge
                // drop hint: the edge a module would land on if released now
                Rectangle {
                    anchors.fill: parent; radius: root.barRadius
                    visible: BarBus.dragging && BarBus.hoverEdge === root.edge
                    color: Qt.alpha(Theme.accent, 0.15)
                    border.width: 1; border.color: Qt.alpha(Theme.accent, 0.7)
                }
            }
            Loader {
                z: -1; anchors.fill: parent
                active: root.fg.frameMode
                sourceComponent: ScreenFrame.Overlay {
                    geo: root.fg; screenName: bar.modelData.name
                    screenW: bar.screen.width; screenH: bar.screen.height
                    winX: bar.ox; winY: bar.oy
                }
            }
            Item {
                id: frame
                anchors {
                    fill: barStrip; topMargin: root.edgeMargin("top"); bottomMargin: root.edgeMargin("bottom")
                    leftMargin: root.edgeMargin("left"); rightMargin: root.edgeMargin("right")
                }
                readonly property real axisLen: root.vertical ? height : width
                readonly property real startBeg: root.vertical ? startPanel.y : startPanel.x
                readonly property real startEnd: startPanel.visible
                    ? (root.vertical ? startPanel.y + startPanel.height : startPanel.x + startPanel.width) : 0
                readonly property real centerBeg: clockPanel.visible
                    ? (root.vertical ? clockPanel.y : clockPanel.x) : axisLen / 2
                readonly property real centerFin: clockPanel.visible
                    ? (root.vertical ? clockPanel.y + clockPanel.height : clockPanel.x + clockPanel.width) : axisLen / 2
                readonly property real endBeg: endPanel.visible
                    ? (root.vertical ? endPanel.y : endPanel.x) : axisLen
                readonly property real endFin: root.vertical ? endPanel.y + endPanel.height : endPanel.x + endPanel.width
                readonly property real midLeftC: (startEnd + centerBeg) / 2
                readonly property real midRightC: (centerFin + endBeg) / 2
                Rectangle {
                    visible: root.joined && !root.shaped && root.hasMods
                    anchors.fill: parent; radius: root.barRadius; color: root.bgColor
                    border.width: root.borderPx; border.color: root.borderColor
                }
                Loader {
                    anchors.fill: parent
                    active: root.hasMods && root.strip && !root.stripSplit && cfg.stripCorner !== "square"
                    visible: active
                    sourceComponent: ScreenFrame.Tab { geo: root.fg }
                }
                readonly property var flipSpans: {
                    const flip = root.edge === "left" || root.edge === "bottom";
                    const out = [];
                    const panels = [[startPanel, "start"], [midLeftPanel, "midLeft"], [clockPanel, "center"],
                                    [midRightPanel, "midRight"], [endPanel, "end"]];
                    for (const [p, sec] of panels) {
                        if (!p.visible) continue;
                        const a = Math.round(root.vertical ? p.y : p.x), b = Math.round(a + (root.vertical ? p.height : p.width));
                        out.push(flip ? { a: axisLen - b, b: axisLen - a, sec: sec } : { a: a, b: b, sec: sec });
                    }
                    out.sort((u, v) => u.a - v.a);
                    return out;
                }
                Panel {
                    id: startPanel; model: root.startList; mergeSide: root.fg.mergeA ? 1 : 0
                    x: root.vertical ? 0 : root.fg.startAt
                    y: root.vertical ? root.fg.startAt : 0
                    onDropped: (modId, sx, sy) => bar.dropModule(modId, sx, sy)
                }
                Panel {
                    id: midLeftPanel; model: root.midLeftList
                    x: root.vertical ? 0
                                     : Math.max(0, Math.min(frame.axisLen - width, frame.midLeftC - width / 2))
                    y: root.vertical ? Math.max(0, Math.min(frame.axisLen - height, frame.midLeftC - height / 2))
                                     : 0
                    onDropped: (modId, sx, sy) => bar.dropModule(modId, sx, sy)
                }
                Panel {
                    id: clockPanel; model: root.centerList
                    anchors.horizontalCenter: root.vertical ? undefined : frame.horizontalCenter
                    anchors.verticalCenter: root.vertical ? frame.verticalCenter : undefined
                    anchors.top: root.vertical ? undefined : frame.top
                    anchors.left: root.vertical ? frame.left : undefined
                    onDropped: (modId, sx, sy) => bar.dropModule(modId, sx, sy)
                }
                Panel {
                    id: midRightPanel; model: root.midRightList
                    x: root.vertical ? 0
                    : Math.max(root.barInset,
                    Math.min(frame.axisLen - width - root.barInset,
                    frame.midRightC - width / 2))
                    y: root.vertical
                    ? Math.max(root.barInset,
                    Math.min(frame.axisLen - height - root.barInset,
                    frame.midRightC - height / 2))
                    : 0
                    onDropped: (modId, sx, sy) => bar.dropModule(modId, sx, sy)
                }
                Panel {
                    id: endPanel; model: root.endList; mergeSide: root.fg.mergeB ? 2 : 0; anchors.right: root.vertical ? undefined : frame.right
                    anchors.bottom: root.vertical ? frame.bottom : undefined
                    anchors.top: root.vertical ? undefined : frame.top
                    anchors.left: root.vertical ? frame.left : undefined
                    anchors.rightMargin: root.vertical ? 0 : root.fg.endAt
                    anchors.bottomMargin: root.vertical ? root.fg.endAt : 0
                    onDropped: (modId, sx, sy) => bar.dropModule(modId, sx, sy)
                }
            }
        }
    }
    // Invisible window whose only job is to reserve screen space for the bar
    Variants {
        model: root.barLive && root.barVisible && cfg.noReserve.split(",").indexOf(root.edge) < 0 && root.hasMods ? root.screenList : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors {
                top: root.edge !== "bottom"; bottom: root.edge !== "top"
                left: root.edge !== "right"; right: root.edge !== "left"
            }
            implicitWidth: root.vertical ? root.panelThick + root.effEdge : 0
            implicitHeight: root.vertical ? 0 : root.panelThick + root.effEdge
            exclusionMode: ExclusionMode.Auto
            color: "transparent"
            mask: Region {}
        }
    }
}