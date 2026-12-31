import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

// Widgets settings page: manages the OSDs (volume & brightness, media, lyrics,
// notifications, system).
//
// Each OSD keeps its own state file; this page edits those files directly (the OSDs
// watch them and update live), exactly like BarPage does with bar-state.json:
//   state/volumeosd-state.json   <- VolumeOsd.qml
//   state/mediaosd-state.json    <- MediaOsd.qml
//   state/lyricsosd-state.json   <- LyricsOsd.qml
//   state/screenshotosd-state.json <- SystemOsd.qml
Item {
    id: page

    property real marginLeft: 0
    property real marginRight: 10
    readonly property int sideMargin: 20
    property real marginTop: 0
    property real marginBottom: 0
    signal searchFocusReleased()
    signal closeRequested()
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // ------------------------------------------------------------------
    // Defaults (keep in sync with the numSpec / boolDefaults / colorDefaults of each OSD)
    // ------------------------------------------------------------------
    readonly property var volDefaults: ({
        volOsd: true, brightOsd: true, showTips: false,
        volScale: 80, volTimeout: 1200, fadeMs: 150,
        flyoutWidth: 320, flyoutHeight: 28, flyoutRadius: 40, flyoutBgOpacity: 45,
        flyoutIconSize: 20, flyoutTextSize: 12, flyoutTrack: 5, flyoutPad: 20,
        flyoutIcon: true, flyoutPercent: true, borderWidth: 0, borderOpacity: 32,
        flyoutBgColor: "bg", flyoutBorderColor: "text", flyoutIconColor: "text",
        flyoutBarColor: "text", flyoutTextColor: "text"
    })
    readonly property var mediaDefaults: ({
        mediaOsd: true, musicOnly: true, trackChangeOsd: true, showOnVolume: false,
        pinToWorkspace: false, showTips: false, showQueue: true, queueRows: 5,
        mediaScale: 60, mediaTimeout: 3000, fadeMs: 150, tiltStrength: 0, tiltFrozen: false,
        showArt: false, showTitle: true, showArtist: true, showControls: true,
        controlsBorder: true, showBar: true, showVisualizer: true,
        portrait: false, artistBelow: false, borderWidth: 1,
        mediaTextSize: 13, controlsSize: 90, artSize: 52, mediaWidth: 420,
        portraitWidth: 260, cardRadius: 24,
        bgOpacity: 45, artOpacity: 45, barOpacity: 65, barDimOpacity: 40,
        controlsOpacity: 70, borderOpacity: 0,
        barCount: 24, barSpacing: 3, barHeight: 20, barRadius: 40, barFps: 30, barSensitivity: 100,
        mediaBgColor: "bg", mediaBorderColor: "accent2", titleColor: "text",
        artistColor: "text", controlsColor: "text", barColor: "accent2"
    })

    readonly property var lyricsDefaults: ({
        showTrackInfo: false, showContext: true, borderWidth: 1, clickToHide: true, pinToWorkspace: false,
        onTop: false,
        wordSync: true, wobble: 0, fontFamily: "",
        cardWidth: 600, cardRadius: 24, textSize: 16, bottomGap: 80,
        bgOpacity: 0, borderOpacity: 0, dimOpacity: 35,
        bgColor: "bg", borderColor: "accent2", textColor: "text", dimColor: "textDim",
        animMs: 400, nextRows: 1, prevRows: 0, tiltStrength: 0, tiltFrozen: false,
        textCustom: false, textHex: "#ffffff"
    })
    readonly property var clockDefaults: ({
        showSeconds: true, use24h: true, showAmPm: false, showDate: false, dateUpper: false, bold: false,
        clickToHide: false, onTop: false, showOnStartup: false, pinToWorkspace: false,
        globalScale: 80, tiltStrength: 0, tiltFrozen: false,
        hourSize: 56, minuteSize: 72, secondsSize: 56, dateSize: 18, letterSpacing: 0, lineSpacing: 4, padding: 20,
        cardRadius: 24, bgOpacity: 0, borderOpacity: 0, borderWidth: 1,
        dateFormat: "short", dateOrder: "md", fontFamily: "",
        vertical: true, vertSpacing: -10, hourOpacity: 60, minuteOpacity: 60, secondsOpacity: 60, dateOpacity: 100,
        bgColor: "bg", borderColor: "accent2", hourColor: "text", minuteColor: "text", secondsColor: "text", dateColor: "textDim",
        clockGradient: true, gradStart: 0, gradEnd: 100, gradColorA: "textDim", gradColorB: "text"
    })
    readonly property var vizDefaults: ({
        tiltStrength: 0, tiltFrozen: false, dupTiltFrozen: false,
        style: "ring", vizRotation: 0, mirror: true, roundCaps: true,
        offsetX: 0, offsetY: 0,
        customWidth: false,
        dupOn: false, dupOffsetX: 0, dupOffsetY: 152, dupRotation: 0,
        dupCustomWidth: false, dupVizWidth: page.maxScreenW,
        ringInnerBars: true, innerBarSize: 90,
        clickToHide: false, onTop: false, showOnStartup: false, pinToWorkspace: false,
        vizWidth: page.maxScreenW, vizHeight: 100, ringSize: 500, ringInner: 45,
        barCount: 56, barSpacing: 10, barFps: 30, sensitivity: 100,
        lineWidth: 1, fillOpacity: 25,
        padding: 0, cardRadius: 24, vizOpacity: 70, bgOpacity: 0, borderOpacity: 0, borderWidth: 1,
        vizColor: "accent2", bgColor: "bg", borderColor: "accent2",
        vizCustom: false, vizHex: "#ffffff",
        dupOwnColor: false, dupColor: "accent", dupCustom: false, dupHex: "#ff66aa",
        innerOwnColor: false, innerColor: "accent", innerCustom: false, innerHex: "#66ccff"
    })
    readonly property var dateDefaults: ({
        clickToHide: false, onTop: false, showOnStartup: false, pinToWorkspace: false,
        tiltStrength: 0, tiltFrozen: false,
        globalScale: 80, cardW: 340, cardH: 240, cardRadius: 24, bgOpacity: 0, bgColor: "bg", fontFamily: "",
        gradient: true, gradStart: 0, gradEnd: 100, gradColorA: "textDim", gradColorB: "text",
        dayPad: true, dayBold: false, monBold: true, wdBold: false, wdShort: true, wdUpper: true, monShort: false, monUpper: true,
        dayOn: true, daySize: 30,  dayX: 0, dayY: 41,  dayRot: 0, dayOp: 60,  daySpacing: 0, dayWeight: 700, dayColor: "text",
        monOn: true, monSize: 40,  monX: 0, monY: 0,   monRot: 0, monOp: 60,  monSpacing: 4, monWeight: 700, monColor: "text",
        wdOn: true,  wdSize: 30,   wdX: 0,  wdY: -41,  wdRot: 0,  wdOp: 60,   wdSpacing: 6,  wdWeight: 500,  wdColor: "textDim"
    })
    readonly property var dateColors: [
        { k: "dayColor", l: "DAY NUMBER" }, { k: "monColor", l: "MONTH" }, { k: "wdColor", l: "WEEKDAY" }
    ]
    readonly property var dateGradColors: [
        { k: "gradColorA", l: "COLOR A (TOP)", dep: "gradient" },
        { k: "gradColorB", l: "COLOR B (BOTTOM)", dep: "gradient" }
    ]
    readonly property var dateGradSliders: [
        { k: "gradStart", l: "START", min: 0, max: 100, step: 5, unit: "%", dep: "gradient" },
        { k: "gradEnd", l: "END", min: 0, max: 100, step: 5, unit: "%", dep: "gradient" }
    ]
    readonly property var dateElements: [
        { p: "day", l: "DAY NUMBER", extra: [{ k: "dayPad", l: "LEADING ZERO" }, { k: "dayBold", l: "BOLD" }] },
        { p: "mon", l: "MONTH", extra: [{ k: "monShort", l: "SHORT" }, { k: "monUpper", l: "UPPERCASE" }, { k: "monBold", l: "BOLD" }] },
        { p: "wd", l: "WEEKDAY", extra: [{ k: "wdShort", l: "SHORT" }, { k: "wdUpper", l: "UPPERCASE" }, { k: "wdBold", l: "BOLD" }] }
    ]
    function dateSpecs(p) {
        const s = [
            { k: p + "Size", l: p === "line" ? "LENGTH" : "SIZE", min: 8, max: 500, step: 1, unit: " px" },
            { k: p + "X", l: "HORIZONTAL", min: -400, max: 400, step: 1, unit: " px" },
            { k: p + "Y", l: "VERTICAL", min: -300, max: 300, step: 1, unit: " px" },
            { k: p + "Rot", l: "ROTATION", min: -180, max: 180, step: 5, unit: "°" },
            { k: p + "Op", l: "OPACITY", min: 0, max: 100, step: 5, unit: "%" }
        ]
        if (p !== "line") s.push(
            { k: p + "Spacing", l: "LETTER SPACING", min: -10, max: 30, step: 1, unit: " px" },
            { k: p + "Weight", l: "WEIGHT", min: 100, max: 900, step: 100, unit: "" })
        return s
    }
    readonly property var dateCardSliders: [
        { k: "globalScale", l: "SCALE", min: 30, max: 200, step: 5, unit: "%" },
        { k: "cardW", l: "CARD WIDTH", min: 80, max: 900, step: 10, unit: " px" },
        { k: "cardH", l: "CARD HEIGHT", min: 60, max: 600, step: 10, unit: " px" },
        { k: "cardRadius", l: "CORNER RADIUS", min: 0, max: 80, step: 2, unit: " px" },
        { k: "bgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" }
    ]

    readonly property var shotDefaults: ({
        uiScale: 85, osdWidth: 320, osdHeight: 70, radius: 20, thumbSize: 60, imageRadius: 20,
        textSize: 13, bgOpacity: 60, showMs: 2200, animMs: 150,
        showThumb: true, showDetail: false, borderWidth: 0, borderOpacity: 12, hoverPause: true, kbOsd: true
    })
    readonly property var notifDefaults: ({
        popupWidth: 360, popupHeight: 56, uiScale: 85, textSize: 12, bgOpacity: 50,
        radius: 12, showMs: 5000, animMs: 150,
        showIcon: true, showBody: false, borderWidth: 1, borderOpacity: 12, hoverPause: true
    })
    // ---- shared layout lists ----
    readonly property var uiWindowToggles: [
        { k: "clickToHide", l: "CLICK TO HIDE" }, { k: "onTop", l: "ABOVE WINDOWS" },
        { k: "showOnStartup", l: "SHOW ON STARTUP" }, { k: "pinToWorkspace", l: "PIN TO WORKSPACE" }
    ]
    function uiSlider(k, l, min, max, step, unit, dep) {
        return { k: k, l: l, min: min, max: max, step: step, unit: unit, dep: dep }
    }
    function uiOpacity(k, l, dep) { return uiSlider(k, l, 0, 100, 5, "%", dep) }
    readonly property var uiRadius: uiSlider("cardRadius", "CORNER RADIUS", 0, 80, 2, " px")
    readonly property var uiBorder: uiSlider("borderWidth", "BORDER WIDTH", 0, 4, 1, " px")
    readonly property var uiBorderOp: uiSlider("borderOpacity", "BORDER", 0, 100, 1, "%", "borderWidth")

    // lyrics
    readonly property var uiLyricsGeneral: [
        { k: "clickToHide", l: "CLICK TO HIDE" }, { k: "onTop", l: "ABOVE WINDOWS" },
        { k: "pinToWorkspace", l: "PIN TO WORKSPACE" }
    ]
    readonly property var uiLyricsContent: [
        { k: "showTrackInfo", l: "TRACK INFO" }, { k: "showContext", l: "CONTEXT LINES" },
        { k: "wordSync", l: "WORD BY WORD" }
    ]
    readonly property var uiLyricsContentSliders: [
        uiSlider("prevRows", "PREVIOUS LINES", 0, 10, 1, "", "showContext"),
        uiSlider("nextRows", "FOLLOWING LINES", 0, 10, 1, "", "showContext"),
        uiSlider("wobble", "WORD WOBBLE", 0, 100, 5, "%", "wordSync")
    ]
    readonly property var uiLyricsLayout: [
        uiSlider("cardWidth", "WIDTH", 200, 1400, 10, " px"),
        uiSlider("textSize", "TEXT SIZE", 8, 48, 1, " px"),
        uiSlider("bottomGap", "DISTANCE FROM BOTTOM", 0, 1000, 10, " px"),
        uiSlider("tiltStrength", "TILT STRENGTH", 0, 70, 1, ""),
        uiRadius, uiBorder
    ]
    readonly property var uiLyricsOpacity: [
        uiOpacity("bgOpacity", "BACKGROUND"), uiOpacity("dimOpacity", "CONTEXT LINES", "showContext"), uiBorderOp
    ]

    // clock
    readonly property var uiClockContent: [
        { k: "showSeconds", l: "SECONDS" }, { k: "use24h", l: "24 HOUR" },
        { k: "showAmPm", l: "AM / PM" }, { k: "showDate", l: "DATE" },
        { k: "dateUpper", l: "UPPERCASE DATE", dep: "showDate" }
    ]
    readonly property var uiClockLayoutToggles: [ { k: "vertical", l: "VERTICAL" }, { k: "bold", l: "BOLD" } ]
    readonly property var uiClockLayout: [
        uiSlider("hourSize", "HOUR SIZE", 24, 300, 2, " px"),
        uiSlider("minuteSize", "MINUTES SIZE", 24, 300, 2, " px"),
        uiSlider("secondsSize", "SECONDS / AM PM SIZE", 8, 300, 2, " px"),
        uiSlider("dateSize", "DATE SIZE", 8, 80, 1, " px", "showDate"),
        uiSlider("letterSpacing", "LETTER SPACING", 0, 20, 1, " px"),
        uiSlider("lineSpacing", "DATE SPACING", 0, 40, 1, " px", "showDate"),
        uiSlider("vertSpacing", "VERTICAL SPACING", -80, 40, 2, " px", "vertical"),
        uiSlider("padding", "PADDING", 0, 80, 2, " px"),
        uiSlider("tiltStrength", "TILT STRENGTH", 0, 70, 1, ""),
        uiRadius, uiBorder
    ]
    readonly property var uiClockOpacity: [
        uiOpacity("hourOpacity", "HOUR"), uiOpacity("minuteOpacity", "MINUTES"),
        uiOpacity("secondsOpacity", "SECONDS / AM PM"), uiOpacity("dateOpacity", "DATE", "showDate"),
        uiOpacity("bgOpacity", "BACKGROUND"), uiBorderOp
    ]

    // date
    readonly property var uiDateContent: [
        { k: "dayOn", l: "DAY NUMBER" }, { k: "dayPad", l: "DAY LEADING ZERO", dep: "dayOn" },
        { k: "monOn", l: "MONTH" }, { k: "monShort", l: "SHORT MONTH", dep: "monOn" },
        { k: "wdOn", l: "WEEKDAY" }, { k: "wdShort", l: "SHORT WEEKDAY", dep: "wdOn" },
        { k: "monUpper", l: "UPPERCASE MONTH", dep: "monOn" }, { k: "wdUpper", l: "UPPERCASE WEEKDAY", dep: "wdOn" }
    ]
    readonly property var uiDateLayout: [
        uiSlider("cardW", "CARD WIDTH", 80, 900, 10, " px"),
        uiSlider("cardH", "CARD HEIGHT", 60, 600, 10, " px"),
        uiRadius
    ]
    readonly property var uiDateOpacity: [
        uiOpacity("dayOp", "DAY NUMBER", "dayOn"), uiOpacity("monOp", "MONTH", "monOn"),
        uiOpacity("wdOp", "WEEKDAY", "wdOn"), uiOpacity("bgOpacity", "BACKGROUND")
    ]

    // visualizer
    readonly property var uiVizGeneral: [
        uiSlider("sensitivity", "SENSITIVITY", 20, 300, 10, "%"),
        uiSlider("barFps", "FRAME RATE", 5, 144, 5, " fps")
    ]
    readonly property var uiVizShape: [
        uiSlider("padding", "PADDING", 0, 80, 2, " px"),
        uiSlider("tiltStrength", "TILT STRENGTH", 0, 70, 1, ""),
        uiRadius, uiBorder
    ]
    readonly property var colorIds: ["text", "textDim", "accent", "accent2", "bg", "black", "white"]
    readonly property var colorLabels: ({ text: "TEXT", textDim: "DIM TEXT", accent: "ACCENT", accent2: "ACCENT 2", bg: "BACKGROUND", black: "BLACK", white: "WHITE" })

    // ---- control lists (k = state key, l = label, dep = bool key that must be on) ----
    readonly property var volShowToggles: [
        { k: "volOsd", l: "VOLUME OSD" }, { k: "brightOsd", l: "BRIGHTNESS OSD" }, { k: "showTips", l: "TOOLTIPS" }
    ]
    readonly property var volSliders: [
        { k: "volScale", l: "SCALE", min: 20, max: 200, step: 5, unit: "%" },
        { k: "volTimeout", l: "HIDE AFTER", min: 100, max: 30000, step: 100, unit: " s", scale: 0.001, dec: 1 },
        { k: "fadeMs", l: "ANIMATION", min: 0, max: 1500, step: 25, unit: " ms" },
        { k: "flyoutWidth", l: "WIDTH", min: 120, max: 800, step: 10, unit: " px" },
        { k: "flyoutHeight", l: "HEIGHT", min: 20, max: 60, step: 2, unit: " px" },
        { k: "flyoutRadius", l: "CORNER RADIUS", min: 0, max: 40, step: 2, unit: " px" },
        { k: "flyoutBgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" },
        { k: "flyoutIconSize", l: "ICON SIZE", min: 10, max: 40, step: 1, unit: " px", dep: "flyoutIcon" },
        { k: "flyoutTextSize", l: "TEXT SIZE", min: 8, max: 24, step: 1, unit: " px", dep: "flyoutPercent" },
        { k: "flyoutTrack", l: "BAR THICKNESS", min: 2, max: 16, step: 1, unit: " px" },
        { k: "flyoutPad", l: "SIDE PADDING", min: 4, max: 40, step: 2, unit: " px" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" },
        { k: "borderOpacity", l: "BORDER OPACITY", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" }
    ]
    readonly property var volLookToggles: [
        { k: "flyoutIcon", l: "ICON" }, { k: "flyoutPercent", l: "PERCENTAGE" }
    ]
    readonly property var volColors: [
        { k: "flyoutBgColor", l: "BACKGROUND" }, { k: "flyoutBorderColor", l: "BORDER", dep: "borderWidth" },
        { k: "flyoutIconColor", l: "ICON", dep: "flyoutIcon" }, { k: "flyoutBarColor", l: "BAR" },
        { k: "flyoutTextColor", l: "TEXT", dep: "flyoutPercent" }
    ]

    readonly property var medGeneralToggles: [
        { k: "mediaOsd", l: "ENABLED" }, { k: "musicOnly", l: "MUSIC ONLY" },
        { k: "trackChangeOsd", l: "ON TRACK CHANGE" }, { k: "showOnVolume", l: "ON VOLUME CHANGE" },
        { k: "pinToWorkspace", l: "PIN TO WORKSPACE" }, { k: "showTips", l: "TOOLTIPS" }
    ]
    readonly property var medGeneralSliders: [
        { k: "mediaScale", l: "SCALE", min: 20, max: 200, step: 2, unit: "%" },
        { k: "mediaTimeout", l: "HIDE AFTER", min: 250, max: 60000, step: 250, unit: " s", scale: 0.001, dec: 1 },
        { k: "fadeMs", l: "ANIMATION", min: 0, max: 1500, step: 25, unit: " ms" }
    ]
    readonly property var medContentToggles: [
        { k: "showArt", l: "ALBUM ART" }, { k: "showTitle", l: "TITLE" }, { k: "showArtist", l: "ARTIST" },
        { k: "showControls", l: "CONTROLS" }, { k: "controlsBorder", l: "CONTROLS BORDER", dep: "showControls" },
        { k: "showQueue", l: "QUEUE (SPOTIFY AUR)" },
        { k: "showBar", l: "VISUALIZER & BAR" }, { k: "showVisualizer", l: "VISUALIZER", dep: "showBar" }
    ]
    readonly property var medContentSliders: [
        { k: "queueRows", l: "QUEUE SONGS", min: 1, max: 10, step: 1, unit: "", dep: "showQueue" },
        { k: "controlsSize", l: "CONTROLS SIZE", min: 50, max: 200, step: 5, unit: "%", dep: "showControls" }
    ]
    readonly property var medLayoutToggles: [
        { k: "portrait", l: "PORTRAIT" }, { k: "artistBelow", l: "ARTIST BELOW" }
    ]
    readonly property var medLayoutSliders: [
        { k: "mediaWidth", l: "WIDTH", min: 200, max: 1000, step: 10, unit: " px" },
        { k: "portraitWidth", l: "PORTRAIT WIDTH", min: 120, max: 700, step: 10, unit: " px" },
        { k: "artSize", l: "ART SIZE", min: 16, max: 200, step: 4, unit: " px", dep: "showArt" },
        { k: "cardRadius", l: "CORNER RADIUS", min: 0, max: 80, step: 2, unit: " px" },
        { k: "tiltStrength", l: "TILT STRENGTH", min: 0, max: 70, step: 1, unit: "" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" }
    ]
    readonly property var medOpacitySliders: [
        { k: "bgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" },
        { k: "artOpacity", l: "ALBUM ART", min: 0, max: 100, step: 5, unit: "%", dep: "showArt" },
        { k: "barOpacity", l: "BARS PLAYED", min: 0, max: 100, step: 5, unit: "%", dep: "showBar" },
        { k: "barDimOpacity", l: "BARS REMAINING", min: 0, max: 100, step: 5, unit: "%", dep: "showBar" },
        { k: "controlsOpacity", l: "CONTROLS", min: 0, max: 100, step: 5, unit: "%", dep: "showControls" },
        { k: "borderOpacity", l: "BORDERS", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" }
    ]
    readonly property var medVizSliders: [
        { k: "barCount", l: "BARS", min: 2, max: 128, step: 2, unit: "", dep: "showVisualizer" },
        { k: "barSpacing", l: "SPACING", min: 0, max: 30, step: 1, unit: " px", dep: "showVisualizer" },
        { k: "barHeight", l: "HEIGHT", min: 4, max: 400, step: 2, unit: " px", dep: "showBar" },
        { k: "barRadius", l: "ROUND", min: 0, max: 40, step: 2, unit: " px", dep: "showBar" },
        { k: "barFps", l: "FRAME RATE", min: 5, max: 144, step: 5, unit: " fps", dep: "showVisualizer" },
        { k: "barSensitivity", l: "SENSITIVITY", min: 20, max: 300, step: 10, unit: "%", dep: "showVisualizer" }
    ]
    readonly property var medColors: [
        { k: "mediaBgColor", l: "BACKGROUND" }, { k: "mediaBorderColor", l: "BORDER", dep: "borderWidth" },
        { k: "titleColor", l: "TITLE", dep: "showTitle" }, { k: "artistColor", l: "ARTIST", dep: "showArtist" },
        { k: "controlsColor", l: "CONTROLS", dep: "showControls" }, { k: "barColor", l: "VISUALIZER & BAR", dep: "showBar" }
    ]

    readonly property var lyricsToggles: [
        { k: "showTrackInfo", l: "TRACK INFO" }, { k: "showContext", l: "CONTEXT LINES" },
        { k: "clickToHide", l: "CLICK TO HIDE" }, { k: "pinToWorkspace", l: "PIN TO WORKSPACE" },
        { k: "wordSync", l: "WORD BY WORD" }, { k: "onTop", l: "ABOVE WINDOWS" }
    ]
    readonly property var lyricsSliders: [
        { k: "cardWidth", l: "WIDTH", min: 200, max: 1400, step: 10, unit: " px" },
        { k: "textSize", l: "TEXT SIZE", min: 8, max: 48, step: 1, unit: " px" },
        { k: "prevRows", l: "PREVIOUS LINES", min: 0, max: 10, step: 1, unit: "", dep: "showContext" },
        { k: "nextRows", l: "FOLLOWING LINES", min: 0, max: 10, step: 1, unit: "", dep: "showContext" },
        { k: "bottomGap", l: "DISTANCE FROM BOTTOM", min: 0, max: 1000, step: 10, unit: " px" },
        { k: "cardRadius", l: "CORNER RADIUS", min: 0, max: 80, step: 2, unit: " px" },
        { k: "bgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" },
        { k: "borderOpacity", l: "BORDER OPACITY", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" },
        { k: "dimOpacity", l: "CONTEXT BRIGHTNESS", min: 0, max: 100, step: 5, unit: "%", dep: "showContext" },
        { k: "wobble", l: "WORD WOBBLE", min: 0, max: 100, step: 5, unit: "%", dep: "wordSync" }
    ]
    readonly property var lyricsColors: [
        { k: "bgColor", l: "BACKGROUND" }, { k: "borderColor", l: "BORDER", dep: "borderWidth" },
        { k: "textColor", l: "LYRICS TEXT" }, { k: "dimColor", l: "TRACK INFO", dep: "showTrackInfo" }
    ]
    readonly property var clockToggles: [
        { k: "clickToHide", l: "CLICK TO HIDE" }, { k: "onTop", l: "ABOVE WINDOWS" },
        { k: "showOnStartup", l: "SHOW ON STARTUP" }, { k: "pinToWorkspace", l: "PIN TO WORKSPACE" },
        { k: "vertical", l: "VERTICAL" }, { k: "use24h", l: "24 HOUR" },
        { k: "bold", l: "BOLD" }
    ]
    readonly property var clockCardSliders: [
        { k: "globalScale", l: "SCALE", min: 30, max: 200, step: 5, unit: "%" },
        { k: "padding", l: "PADDING", min: 0, max: 80, step: 2, unit: " px" },
        { k: "letterSpacing", l: "LETTER SPACING", min: 0, max: 20, step: 1, unit: " px" },
        { k: "vertSpacing", l: "VERTICAL SPACING", min: -80, max: 40, step: 2, unit: " px", dep: "vertical" },
        { k: "cardRadius", l: "CORNER RADIUS", min: 0, max: 80, step: 2, unit: " px" },
        { k: "bgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" },
        { k: "borderOpacity", l: "BORDER OPACITY", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" }
    ]
    readonly property var clockElements: [
        { p: "hour", l: "HOUR", toggles: [], sliders: [
            { k: "hourSize", l: "SIZE", min: 24, max: 300, step: 2, unit: " px" },
            { k: "hourOpacity", l: "OPACITY", min: 0, max: 100, step: 5, unit: "%" }
        ] },
        { p: "minute", l: "MINUTES", toggles: [], sliders: [
            { k: "minuteSize", l: "SIZE", min: 24, max: 300, step: 2, unit: " px" },
            { k: "minuteOpacity", l: "OPACITY", min: 0, max: 100, step: 5, unit: "%" }
        ] },
        { p: "seconds", l: "SECONDS / AM PM",
          toggles: [{ k: "showSeconds", l: "SECONDS" }, { k: "showAmPm", l: "AM / PM" }],
          sliders: [
            { k: "secondsSize", l: "SIZE", min: 8, max: 300, step: 2, unit: " px" },
            { k: "secondsOpacity", l: "OPACITY", min: 0, max: 100, step: 5, unit: "%" }
        ] },
        { p: "date", l: "DATE",
          toggles: [{ k: "showDate", l: "SHOW" }, { k: "dateUpper", l: "UPPERCASE", dep: "showDate" }],
          sliders: [
            { k: "dateSize", l: "SIZE", min: 8, max: 80, step: 1, unit: " px", dep: "showDate" },
            { k: "dateOpacity", l: "OPACITY", min: 0, max: 100, step: 5, unit: "%", dep: "showDate" },
            { k: "lineSpacing", l: "DATE SPACING", min: 0, max: 40, step: 1, unit: " px", dep: "showDate" }
        ] }
    ]
    readonly property var clockColors: [
        { k: "bgColor", l: "BACKGROUND" }, { k: "borderColor", l: "BORDER", dep: "borderWidth" },
        { k: "hourColor", l: "HOUR" }, { k: "minuteColor", l: "MINUTES" },
        { k: "secondsColor", l: "SECONDS / AM PM" }, { k: "dateColor", l: "DATE", dep: "showDate" }
    ]
    readonly property var clockGradToggles: [
        { k: "clockGradient", l: "GRADIENT" }
    ]
    readonly property var clockGradSliders: [
        { k: "gradStart", l: "START", min: 0, max: 100, step: 5, unit: "%", dep: "clockGradient" },
        { k: "gradEnd", l: "END", min: 0, max: 100, step: 5, unit: "%", dep: "clockGradient" }
    ]
    readonly property var clockGradColors: [
        { k: "gradColorA", l: "COLOR A (TOP)", dep: "clockGradient" },
        { k: "gradColorB", l: "COLOR B (BOTTOM)", dep: "clockGradient" }
    ]
    readonly property var vizToggles: [
        { k: "mirror", l: "MIRROR" }, { k: "roundCaps", l: "ROUND ENDS" },
        { k: "clickToHide", l: "CLICK TO HIDE" }, { k: "onTop", l: "ABOVE WINDOWS" },
        { k: "showOnStartup", l: "SHOW ON STARTUP" }, { k: "pinToWorkspace", l: "PIN TO WORKSPACE" }
    ]
    // shown for bars + wave
    readonly property var vizDupToggles: [
        { k: "dupOn", l: "DUPLICATE" }, { k: "customWidth", l: "CUSTOM WIDTH" },
        { k: "dupCustomWidth", l: "DUPLICATE CUSTOM WIDTH", dep: "dupOn" }
    ]
    readonly property int maxScreenDiag: {
        var d = 1000
        for (var i = 0; i < Quickshell.screens.length; i++)
            d = Math.max(d, Math.ceil(Math.hypot(Quickshell.screens[i].width, Quickshell.screens[i].height)))
        return d
    }
    readonly property string vizStyle: viz.val("style")
    readonly property bool vizIsRing: vizStyle === "ring" || vizStyle === "ringwave"
    // shown for ring
    readonly property var vizRingToggles: [
        { k: "ringInnerBars", l: "INNER BARS" }
    ]
    // widest screen of this setup (logical px), so the WIDTH slider can reach the screen corners
    readonly property int maxScreenW: {
        var w = 800
        for (var i = 0; i < Quickshell.screens.length; i++)
            w = Math.max(w, Quickshell.screens[i].width)
        return w
    }
    // shown for bars + wave
    readonly property var vizRectSliders: [
        { k: "vizWidth", l: "WIDTH", min: 60, max: page.maxScreenDiag, step: 10, unit: " px", dep: "customWidth" },
        { k: "dupVizWidth", l: "DUPLICATE WIDTH", min: 60, max: page.maxScreenDiag, step: 10, unit: " px", dep: "dupCustomWidth" },
        { k: "vizHeight", l: "HEIGHT", min: 20, max: 600, step: 5, unit: " px" }
    ]
    // shown for ring
    readonly property var vizRingSliders: [
        { k: "ringSize", l: "DIAMETER", min: 80, max: 800, step: 10, unit: " px" },
        { k: "ringInner", l: "INNER RADIUS", min: 10, max: 90, step: 1, unit: "%" },
        { k: "innerBarSize", l: "INNER BAR LENGTH", min: 10, max: 90, step: 1, unit: "%", dep: "ringInnerBars" }
    ]
    // shown for bars + ring
    readonly property var vizBarSliders: [
        { k: "barSpacing", l: "BAR SPACING", min: 0, max: 30, step: 1, unit: " px" }
    ]
    // shown for wave
    readonly property var vizWaveSliders: [
        { k: "lineWidth", l: "LINE THICKNESS", min: 1, max: 12, step: 1, unit: " px" },
        { k: "fillOpacity", l: "FILL", min: 0, max: 100, step: 5, unit: "%" }
    ]
    readonly property var vizCommonSliders: [
        { k: "sensitivity", l: "SENSITIVITY", min: 20, max: 300, step: 10, unit: "%" },
        { k: "barFps", l: "FRAME RATE", min: 5, max: 144, step: 5, unit: " fps" },
        { k: "barCount", l: "BARS / POINTS", min: 4, max: 128, step: 2, unit: "" },
        { k: "padding", l: "PADDING", min: 0, max: 80, step: 2, unit: " px" },
        { k: "cardRadius", l: "CORNER RADIUS", min: 0, max: 80, step: 2, unit: " px" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" }
    ]
    readonly property var vizOpacitySliders: [
        { k: "vizOpacity", l: "VISUALIZER", min: 0, max: 100, step: 5, unit: "%" },
        { k: "bgOpacity", l: "BACKGROUND", min: 0, max: 100, step: 5, unit: "%" },
        { k: "borderOpacity", l: "BORDER", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" }
    ]
    readonly property var vizColors: [
        { k: "vizColor", l: "VISUALIZER" }, { k: "bgColor", l: "BACKGROUND" },
        { k: "borderColor", l: "BORDER", dep: "borderWidth" }
    ]
    // Clock font choices (exact family names, see: fc-list : family | sort -u).
    // "" = follow the global font. Add or remove entries as you like.
    // all fonts we would like to offer; only the installed ones are shown
    readonly property var clockFontCandidates: [
        "JetBrains Mono", "JetBrainsMono Nerd Font", "Iosevka Nerd Font", "Roboto Mono",
        "Fira Code", "Hack", "Inter", "Ubuntu", "Verdana", "Inter Variable", "Inter Display"
    ]
    property var installedFonts: ({})
    // same families as the "MORE FONTS" catalog on the Appearance page
    readonly property var catalogFonts: [
        "Fira Code", "Cascadia Code", "Hack", "Source Code Pro", "IBM Plex Mono",
        "Inter", "Roboto", "Ubuntu", "FiraCode Nerd Font", "Hack Nerd Font",
        "CaskaydiaCove Nerd Font", "Noto Sans"
    ]
    readonly property var clockFontOptions: {
        const all = clockFontCandidates.slice()
        catalogFonts.forEach(f => { if (all.indexOf(f) < 0) all.push(f) })
        return [""].concat(all.filter(f => installedFonts[f] === true))
    }

    // fc-list prints one line per face, e.g. "JetBrains Mono,JetBrains Mono NL"
    Process {
        id: pFonts
        command: ["sh", "-c", "fc-list : family"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                const lines = text.split("\n")
                for (let i = 0; i < lines.length; i++) {
                    const names = lines[i].split(",")
                    for (let j = 0; j < names.length; j++) {
                        const n = names[j].trim()
                        if (n !== "") found[n] = true
                    }
                }
                page.installedFonts = found
            }
        }
    }
    readonly property var clockFontLabels: ({ "": "SAME AS GLOBAL" })

    readonly property var notifToggles: [
        { k: "showBody", l: "MESSAGE TEXT" }, { k: "showIcon", l: "ICON / IMAGE" },
        { k: "hoverPause", l: "STAY OPEN ON HOVER" }
    ]
    readonly property var notifSliders: [
        { k: "popupWidth", l: "WIDTH", min: 240, max: 600, step: 10, unit: " px" },
        { k: "popupHeight", l: "HEIGHT", min: 56, max: 240, step: 2, unit: " px" },
        { k: "uiScale", l: "SCALE", min: 70, max: 160, step: 5, unit: "%" },
        { k: "radius", l: "CORNER RADIUS", min: 0, max: 60, step: 1, unit: " px" },
        { k: "textSize", l: "TEXT SIZE", min: 9, max: 28, step: 1, unit: " px" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" },
        { k: "borderOpacity", l: "BORDER OPACITY", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" },
        { k: "showMs", l: "HIDE AFTER", min: 1000, max: 15000, step: 500, unit: " s", scale: 0.001, dec: 1 },
        { k: "animMs", l: "ANIMATION", min: 0, max: 500, step: 25, unit: " ms" }
    ]
    readonly property var shotToggles: [
        { k: "showThumb", l: "THUMBNAIL" }, { k: "showDetail", l: "FILE NAME / TEXT" },
        { k: "hoverPause", l: "STAY OPEN ON HOVER" }, { k: "kbOsd", l: "ON LAYOUT CHANGE" }
    ]
    readonly property var shotSliders: [
        { k: "uiScale", l: "SCALE", min: 50, max: 200, step: 5, unit: "%" },
        { k: "osdWidth", l: "WIDTH", min: 240, max: 600, step: 10, unit: " px" },
        { k: "osdHeight", l: "HEIGHT", min: 56, max: 200, step: 2, unit: " px" },
        { k: "radius", l: "CORNER RADIUS", min: 0, max: 100, step: 1, unit: " px" },
        { k: "thumbSize", l: "THUMBNAIL SIZE", min: 24, max: 150, step: 2, unit: " px", dep: "showThumb" },
        { k: "imageRadius", l: "IMAGE CORNER RADIUS", min: 0, max: 75, step: 1, unit: " px", dep: "showThumb" },
        { k: "textSize", l: "TEXT SIZE", min: 9, max: 28, step: 1, unit: " px" },
        { k: "borderWidth", l: "BORDER WIDTH", min: 0, max: 4, step: 1, unit: " px" },
        { k: "borderOpacity", l: "BORDER OPACITY", min: 0, max: 100, step: 1, unit: "%", dep: "borderWidth" },
        { k: "showMs", l: "HIDE AFTER", min: 1000, max: 8000, step: 200, unit: " s", scale: 0.001, dec: 1 },
        { k: "animMs", l: "ANIMATION", min: 0, max: 500, step: 25, unit: " ms" }
    ]

    // ------------------------------------------------------------------
    // State stores: one per OSD state file
    // ------------------------------------------------------------------
    Store { id: vol;   path: page.stateDir + "/volumeosd-state.json"; defaults: page.volDefaults }
    Store { id: media; path: page.stateDir + "/mediaosd-state.json";  defaults: page.mediaDefaults }
    Store { id: lyrics; path: page.stateDir + "/lyricsosd-state.json"; defaults: page.lyricsDefaults }
    Store { id: clock; path: page.stateDir + "/clockosd-state.json"; defaults: page.clockDefaults }
    Store { id: viz; path: page.stateDir + "/visualizerosd-state.json"; defaults: page.vizDefaults }
    Store { id: shot; path: page.stateDir + "/screenshotosd-state.json"; defaults: page.shotDefaults }
    Store { id: notif; path: page.stateDir + "/notifications-state.json"; defaults: page.notifDefaults }
    Store { id: quick; path: page.stateDir + "/widgets-quick-state.json"; defaults: page.quickDefaults }

    // tells SidePanel to keep popups on screen while you adjust them
    property bool notifPinned: false
    FileView {
        id: notifUi
        path: page.stateDir + "/notifications-ui.json"
        printErrors: false
    }
    function setNotifPinned(on) {
        notifPinned = on
        notifUi.setText(on ? '{"open":true}' : '{"open":false}')
    }
    function notifTest() {
        Quickshell.execDetached(["notify-send", "Test notification", "Body message"])
    }
    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
        onExited: page.setNotifPinned(false)     // clears a stale flag after a crash/reload
    }

    // ---- live preview: pins an OSD on screen while you edit it ----
    property string previewing: ""          // "target:kind" or "" (volume, system)
    property bool mediaPreviewOn: false     // media and lyrics are independent pins
    property bool lyricsPreviewOn: false
    property bool clockPreviewOn: false
    property bool vizPreviewOn: false

    // ---- quick toggle: show/hide the selected widgets with one button ----
    // !! Set this to the folder of your wallpaper picker (the one that has
    // !! settings.json, reactive.sh and commands.sh in it)
    readonly property string pickerDir: Quickshell.env("HOME") + "/.config/quickshell/modules/wallpapers"

    readonly property var quickDefaults: ({ clock: true, date: true, visualizer: true, lyrics: true, reactive: true, weather: true})
    // persisted in state/widgets-quick-state.json so it survives page navigation
    readonly property var quickSel: ({
        clock: quick.val("clock"), date: quick.val("date"), visualizer: quick.val("visualizer"), weather: quick.val("weather"),
        lyrics: quick.val("lyrics"), reactive: quick.val("reactive")
    })
    function quickSelect(t, on) { quick.set(t, on) }

    // The picker's settings file. Only the "reactiveEnabled" key is touched; everything else is kept.
    FileView {
        id: pickerSettings
        path: page.pickerDir + "/settings.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    Process {
        id: reactiveProc
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim()
                if (out === "") return
                console.warn("REACTIVE:", out)
                const on = out.split("\n").pop() === "on"
                // keep the picker's settings.json in sync with what really happened
                let s = {}
                try { s = JSON.parse(pickerSettings.text()) } catch (error) {}
                if (on) s.reactiveEnabled = true
                else delete s.reactiveEnabled
                try { pickerSettings.setText(JSON.stringify(s)) } catch (error) {}
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("REACTIVE ERROR:", text.trim())
        }
    }
    function toggleReactive() {
        reactiveProc.running = false
        reactiveProc.command = ["bash", "-c",
            'd="$1"\n' +
            '[ -f "$d/reactive.sh" ] || { echo "reactive.sh not found in $d" >&2; exit 1; }\n' +
            'if pgrep -f "quickshell.*[r]eactive.qml" >/dev/null; then\n' +
            '  bash "$d/reactive.sh" stop; echo off\n' +
            'else\n' +
            '  bash "$d/reactive.sh" start; echo on\n' +
            'fi',
            "_", page.pickerDir]
        reactiveProc.running = true
    }

    function quickToggle() {
        const targets = ["clock", "date", "visualizer", "lyrics", "weather"]
        for (let i = 0; i < targets.length; i++)
            if (quickSel[targets[i]])
                Quickshell.execDetached(["qs", "ipc", "call", targets[i], "toggle"])
        if (quickSel.reactive) toggleReactive()
    }
    readonly property var weatherDefaults: ({
        clickToHide: false, onTop: false, showOnStartup: false, pinToWorkspace: false,
        tiltStrength: 0, tiltFrozen: false,
        globalScale: 75, cardW: 340, cardH: 280, cardRadius: 24, bgOpacity: 0, bgColor: "bg", fontFamily: "",
        gradient: true, gradStart: 0, gradEnd: 100, gradColorA: "textDim", gradColorB: "text",
        forecastDays: 5, alignLeft: true, infoShort: true,
        iconOn: true,  iconSize: 64, iconX: -62, iconY: -74, iconRot: 0, iconOp: 70, iconSpacing: 0, iconWeight: 400, iconColor: "text",
        tempOn: true,  tempSize: 64, tempX: 48,  tempY: -74, tempRot: 0, tempOp: 70, tempSpacing: 0, tempWeight: 500, tempColor: "text",
        condOn: false, condSize: 20, condX: 0,   condY: -18, condRot: 0, condOp: 70, condSpacing: 2, condWeight: 600, condColor: "text",
        cityOn: false, citySize: 13, cityX: 0,   cityY: 8,   cityRot: 0, cityOp: 60, citySpacing: 3, cityWeight: 500, cityColor: "textDim",
        infoOn: true,  infoSize: 16, infoX: 0,   infoY: 40,  infoRot: 0, infoOp: 60, infoSpacing: 0, infoWeight: 500, infoColor: "textDim",
        daysOn: false, daysSize: 13, daysX: 0,   daysY: 96,  daysRot: 0, daysOp: 70, daysSpacing: 0, daysWeight: 600, daysColor: "text"
    })
    readonly property var weatherElements: [
        { p: "icon", l: "ICON" }, { p: "temp", l: "TEMPERATURE" }, { p: "cond", l: "CONDITION" },
        { p: "city", l: "CITY" }, { p: "info", l: "DETAILS" }, { p: "days", l: "FORECAST" }
    ]
    Store { id: weather; path: page.stateDir + "/weatherosd-state.json"; defaults: page.weatherDefaults }
    property bool weatherPreviewOn: false
    function toggleWeatherPreview() {
        weatherPreviewOn = !weatherPreviewOn
        Quickshell.execDetached(weatherPreviewOn ? ["qs", "ipc", "call", "weather", "preview", "weather"]
                                                 : ["qs", "ipc", "call", "weather", "previewOff"])
    }
    Store { id: dateW; path: page.stateDir + "/dateosd-state.json"; defaults: page.dateDefaults }
    property bool datePreviewOn: false
    function toggleDatePreview() {
        datePreviewOn = !datePreviewOn
        Quickshell.execDetached(datePreviewOn ? ["qs", "ipc", "call", "date", "preview", "date"]
                                              : ["qs", "ipc", "call", "date", "previewOff"])
    }
    function stopPreview() {
        if (previewing === "") return
        const t = previewing.split(":")[0]
        previewing = ""
        Quickshell.execDetached(["qs", "ipc", "call", t, "previewOff"])
    }
    function togglePreview(target, kind) {
        if (target === "mediaosd" || target === "lyrics" || target === "clock" || target === "visualizer") {
            const on = target === "mediaosd" ? !mediaPreviewOn
                     : target === "lyrics" ? !lyricsPreviewOn
                     : target === "clock" ? !clockPreviewOn : !vizPreviewOn
            if (target === "mediaosd") mediaPreviewOn = on
            else if (target === "lyrics") lyricsPreviewOn = on
            else if (target === "clock") clockPreviewOn = on
            else vizPreviewOn = on
            Quickshell.execDetached(on ? ["qs", "ipc", "call", target, "preview", kind]
                                       : ["qs", "ipc", "call", target, "previewOff"])
            return
        }
        const id = target + ":" + kind
        if (previewing === id) { stopPreview(); return }
        if (previewing !== "" && previewing.split(":")[0] !== target) stopPreview()
        previewing = id
        Quickshell.execDetached(["qs", "ipc", "call", target, "preview", kind])
    }
    onVisibleChanged: if (!visible) { stopPreview(); if (notifPinned) setNotifPinned(false) }
    Component.onDestruction: { stopPreview(); if (notifPinned) setNotifPinned(false) }
    // ---- shared kit (SettingsKit.qml) ----
    // the saved flag means "opened by the user", so anything never touched stays closed
    SettingsKit.FoldState { id: foldState; file: "widgets-page-open.json" }
    function isCollapsed(k) { return !foldState.isCollapsed(k) }
    function toggleSection(k) { foldState.toggle(k) }

    // ------------------------------------------------------------------
    // Reusable inline components (same look as BarPage)
    // ------------------------------------------------------------------

    // Reads / writes one OSD state file. The whole file is kept (positions, window
    // position, collapsed sections ...); only the keys edited here change.
    component Store: Item {
        id: st
        property string path: ""
        property var defaults: ({})
        property var raw: ({})
        property bool selfWrite: false

        function val(k) {
            const v = raw[k]
            return (v !== undefined && typeof v === typeof defaults[k]) ? v : defaults[k]
        }
        function set(k, v) { const o = {}; o[k] = v; setMany(o) }
        function setMany(o) {
            raw = Object.assign({}, raw, o)
            saveTimer.restart()
        }
        // The OSDs only apply keys they find in the file, so reset writes the defaults out.
        function resetAll() { setMany(defaults) }
        readonly property bool modified: Object.keys(defaults).some(k => val(k) !== defaults[k])

        FileView {
            id: file
            path: st.path
            blockLoading: true
            printErrors: false
            watchChanges: true
            onFileChanged: reload()
            onLoaded: {
                if (st.selfWrite) return
                try {
                    const j = JSON.parse(file.text())
                    if (j && typeof j === "object") st.raw = j
                } catch (error) {}
            }
        }
        Timer {
            id: saveTimer
            interval: 150
            onTriggered: {
                st.selfWrite = true
                selfTimer.restart()
                try { file.setText(JSON.stringify(st.raw, null, 2)) } catch (error) {}
            }
        }
        // ignore the file-change echo of our own write
        Timer { id: selfTimer; interval: 600; onTriggered: st.selfWrite = false }
    }
    // ---- shared kit aliases ----
    component PageScroll: SettingsKit.PageScroll {
        marginLeft: page.marginLeft; marginTop: page.marginTop
        marginBottom: page.marginBottom; sideMargin: page.sideMargin
    }
    component Section: SettingsKit.Section { host: page }
    component SectionHeader: SettingsKit.SectionHeader { host: page }
    component SubHeader: SettingsKit.SubHeader { host: page }
    component Card: SettingsKit.Card {}
    component FoldBody: SettingsKit.FoldBody {}
    component Cols: SettingsKit.Cols {}
    component SectionTitle: SettingsKit.SectionTitle {}
    component GroupLabel: SettingsKit.GroupLabel {}
    component Note: SettingsKit.Note {}
    component Divider: SettingsKit.Divider {}
    component SmallButton: SettingsKit.SmallButton {}
    component ToggleRow: SettingsKit.ToggleRow {}
    component CycleChoice: SettingsKit.CycleChoice {}
    component SettingGroup: Column {
        id: sg
        property string title: ""
        property string key: ""
        default property alias content: body.data
        width: parent.width; spacing: 8
        Divider {}
        SubHeader { title: sg.title; key: sg.key }
        Column {
            id: body
            width: parent.width; spacing: 8
            visible: !page.isCollapsed(sg.key)
        }
    }
    component BarSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }
    // Text field for a #RRGGBB colour. Only a complete, valid value is emitted (the "#" is optional when typing).
    component HexField: Item {
        id: hx
        property string label: ""
        property string value: "#ffffff"
        signal accepted(string v)
        readonly property string normalized: field.text.startsWith("#") ? field.text : "#" + field.text
        readonly property bool valid: /^#[0-9a-fA-F]{6}$/.test(normalized)

        width: parent.cellWidth ?? parent.width
        height: hxLabel.implicitHeight + 3 + 26
        opacity: enabled ? 1.0 : 0.4

        Binding { target: field; property: "text"; value: hx.value; when: !field.activeFocus }

        Text {
            id: hxLabel
            text: hx.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }
        Rectangle {
            y: hxLabel.implicitHeight + 3
            width: hx.width; height: 26; radius: Theme.radius
            color: "#00000000"
            border.width: 1
            border.color: !hx.valid ? Theme.danger : field.activeFocus ? Theme.accent : Theme.border

            Rectangle {
                id: swatch
                anchors.left: parent.left; anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 14; height: 14; radius: 3
                color: hx.valid ? hx.normalized : "transparent"
                border.width: 1; border.color: Theme.border
            }
            TextInput {
                id: field
                anchors.left: swatch.right; anchors.leftMargin: 8
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
                selectionColor: Theme.accent
                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true
                maximumLength: 7
                clip: true
                selectByMouse: true
                validator: RegularExpressionValidator { regularExpression: /^#?[0-9a-fA-F]{0,6}$/ }
                onTextEdited: if (hx.valid) hx.accepted(hx.normalized.toLowerCase())
                onAccepted: page.searchFocusReleased()
                onEditingFinished: { if (!hx.valid) text = hx.value }
                Keys.onEscapePressed: page.closeRequested()
            }
        }
    }

    // ---- data-driven groups: build a whole block of controls from a spec list ----
    component ToggleGrid: Grid {
        id: tgr
        property var store
        property var specs: []
        property int cols: 2
        readonly property real cellWidth: Math.floor((width - (cols - 1) * columnSpacing) / cols)
        width: parent.width; columns: cols; columnSpacing: 12; rowSpacing: 6

        Repeater {
            model: tgr.specs
            delegate: ToggleRow {
                required property var modelData
                label: modelData.l
                checked: !!tgr.store.val(modelData.k)
                enabled: !modelData.dep || !!tgr.store.val(modelData.dep)
                Component.onCompleted: if (tgr.store.defaults[modelData.k] === undefined)
                    console.warn("missing default for toggle:", modelData.k)
                onToggled: v => tgr.store.set(modelData.k, v)
            }
        }
    }
    component SliderGrid: Grid {
        id: sgr
        property var store
        property var specs: []
        readonly property real cellWidth: Math.floor((width - columnSpacing) / 2)
        width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 6

        Repeater {
            model: sgr.specs
            delegate: BarSlider {
                required property var modelData
                label: modelData.l
                enabled: !modelData.dep || sgr.store.val(modelData.dep)
                from: modelData.min; to: modelData.max; step: modelData.step
                unit: modelData.unit
                decimals: modelData.dec ?? 0
                displayScale: modelData.scale ?? 1
                value: sgr.store.val(modelData.k)
                defaultValue: sgr.store.defaults[modelData.k] ?? NaN
                onMoved: v => sgr.store.set(modelData.k, v)
            }
        }
    }
    component ColorGrid: Grid {
        id: cgr
        property var store
        property var specs: []
        readonly property real cellWidth: Math.floor((width - columnSpacing) / 2)
        width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 6

        Repeater {
            model: cgr.specs
            delegate: CycleChoice {
                required property var modelData
                label: modelData.l
                enabled: !modelData.dep || cgr.store.val(modelData.dep)
                options: page.colorIds; labels: page.colorLabels
                current: cgr.store.val(modelData.k)
                onPicked: v => cgr.store.set(modelData.k, v)
            }
        }
    }

    // UI
    PageScroll {
        id: flick
        title: "WIDGETS"
            // ---------------- QUICK TOGGLE ----------------
            Card {
                SmallButton {
                    width: parent.width
                    label: "⏻ TOGGLE SELECTED WIDGETS"
                    buttonEnabled: page.quickSel.clock || page.quickSel.date || page.quickSel.visualizer
                                   || page.quickSel.lyrics || page.quickSel.weather || page.quickSel.reactive 
                    onClicked: page.quickToggle()
                }
                Cols {
                    cols: 2
                    ToggleRow {
                        label: "CLOCK"
                        checked: page.quickSel.clock
                        onToggled: v => page.quickSelect("clock", v)
                    }
                    ToggleRow {
                        label: "DATE"
                        checked: page.quickSel.date
                        onToggled: v => page.quickSelect("date", v)
                    }
                    ToggleRow {
                        label: "VISUALIZER"
                        checked: page.quickSel.visualizer
                        onToggled: v => page.quickSelect("visualizer", v)
                    }
                    ToggleRow {
                        label: "LYRICS"
                        checked: page.quickSel.lyrics
                        onToggled: v => page.quickSelect("lyrics", v)
                    }
                    ToggleRow {
                        label: "WEATHER"
                        checked: page.quickSel.weather
                        onToggled: v => page.quickSelect("weather", v)
                    }
                    ToggleRow {
                        label: "AUDIO REACTIVE WALLPAPER"
                        checked: page.quickSel.reactive
                        onToggled: v => page.quickSelect("reactive", v)
                    }
                }
            }

            // ---------------- MEDIA ----------------
            Section {
                id: secMedia
                title: "MEDIA"; key: "media" 

                Card {
                    SmallButton {
                        width: parent.width
                        label: page.mediaPreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.mediaPreviewOn
                        onClicked: page.togglePreview("mediaosd", "media")
                    }

                    SubHeader { title: "GENERAL"; key: "mediaGeneral" }
                    Column {
                        width: parent.width; spacing: 8
                        visible: !page.isCollapsed("mediaGeneral")
                        ToggleGrid { store: media; specs: page.medGeneralToggles }
                        SliderGrid { store: media; specs: page.medGeneralSliders }
                    }

                    Divider {}
                    SubHeader { title: "CONTENT"; key: "mediaContent" }
                    Column {
                        width: parent.width; spacing: 8
                        visible: !page.isCollapsed("mediaContent")
                        ToggleGrid { store: media; specs: page.medContentToggles }
                        SliderGrid { store: media; specs: page.medContentSliders }
                    }

                    Divider {}
                    SubHeader { title: "LAYOUT"; key: "mediaLayout" }
                    Column {
                        width: parent.width; spacing: 8
                        visible: !page.isCollapsed("mediaLayout")
                        ToggleGrid { cols: 2; store: media; specs: page.medLayoutToggles }
                        SliderGrid { store: media; specs: page.medLayoutSliders }
                    }

                    Divider {}
                    SubHeader { title: "OPACITY"; key: "mediaOpacity" }
                    SliderGrid { visible: !page.isCollapsed("mediaOpacity"); store: media; specs: page.medOpacitySliders }

                    Divider {}
                    SubHeader { title: "VISUALIZER"; key: "mediaViz" }
                    SliderGrid { visible: !page.isCollapsed("mediaViz"); store: media; specs: page.medVizSliders }

                    Divider {}
                    SubHeader { title: "COLORS"; key: "mediaColors" }
                    ColorGrid { visible: !page.isCollapsed("mediaColors"); store: media; specs: page.medColors }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: media.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: media.modified
                            onClicked: media.resetAll()
                        }
                    }
                }
            }

            // ---------------- LYRICS ----------------
            Section {
                title: "LYRICS"; key: "lyrics"
                Card {
                    SmallButton {
                        width: parent.width
                        label: page.lyricsPreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.lyricsPreviewOn
                        onClicked: page.togglePreview("lyrics", "lyrics")
                    }
                    SettingGroup {
                        title: "GENERAL"; key: "lyricsGeneral"
                        ToggleGrid { store: lyrics; specs: page.uiLyricsGeneral }
                        BarSlider {
                            width: parent.width
                            label: "FADE LENGTH"
                            from: 0; to: 1000; step: 25; unit: " ms"
                            value: lyrics.val("animMs")
                            defaultValue: page.lyricsDefaults["animMs"]
                            onMoved: v => lyrics.set("animMs", v)
                        }
                    }
                    SettingGroup {
                        title: "CONTENT"; key: "lyricsContent"
                        ToggleGrid { store: lyrics; specs: page.uiLyricsContent }
                        SliderGrid { store: lyrics; specs: page.uiLyricsContentSliders }
                    }
                    SettingGroup {
                        title: "LAYOUT"; key: "lyricsLayout"
                        CycleChoice {
                            width: parent.width; label: "FONT"
                            options: page.clockFontOptions; labels: page.clockFontLabels
                            current: lyrics.val("fontFamily")
                            onPicked: v => lyrics.set("fontFamily", v)
                        }
                        SliderGrid { store: lyrics; specs: page.uiLyricsLayout }
                    }
                    SettingGroup {
                        title: "OPACITY"; key: "lyricsOpacity"
                        SliderGrid { store: lyrics; specs: page.uiLyricsOpacity }
                    }
                    SettingGroup {
                        title: "COLORS"; key: "lyricsColors"
                        ColorGrid { store: lyrics; specs: page.lyricsColors }
                        ToggleGrid { cols: 1; store: lyrics; specs: [{ k: "textCustom", l: "CUSTOM LYRICS COLOR (HEX)" }] }
                        HexField {
                            label: "HEX COLOR"
                            enabled: lyrics.val("textCustom")
                            value: lyrics.val("textHex")
                            onAccepted: v => lyrics.set("textHex", v)
                        }
                    }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: lyrics.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: lyrics.modified
                            onClicked: lyrics.resetAll()
                        }
                    }
                }
            }

            // ---------------- CLOCK ----------------
            Section {
                title: "CLOCK"; key: "clock"
                Card {
                    SmallButton {
                        width: parent.width
                        label: page.clockPreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.clockPreviewOn
                        onClicked: page.togglePreview("clock", "clock")
                    }
                    SettingGroup {
                        title: "GENERAL"; key: "clockGeneral"
                        ToggleGrid { store: clock; specs: page.uiWindowToggles }
                        SliderGrid { store: clock; specs: [page.uiSlider("globalScale", "SCALE", 30, 200, 5, "%")] }
                    }
                    SettingGroup {
                        title: "CONTENT"; key: "clockContent"
                        ToggleGrid { store: clock; specs: page.uiClockContent }
                        CycleChoice {
                            width: parent.width; label: "DATE FORMAT"
                            enabled: clock.val("showDate")
                            options: ["long", "short", "numeric"]
                            labels: ({ long: "LONG", short: "SHORT", numeric: "NUMERIC" })
                            current: clock.val("dateFormat")
                            onPicked: v => clock.set("dateFormat", v)
                        }
                        CycleChoice {
                            width: parent.width; label: "DATE ORDER"
                            enabled: clock.val("showDate")
                            options: ["dm", "md"]
                            labels: ({ dm: "DAY / MONTH", md: "MONTH / DAY" })
                            current: clock.val("dateOrder")
                            onPicked: v => clock.set("dateOrder", v)
                        }
                    }
                    SettingGroup {
                        title: "LAYOUT"; key: "clockLayout"
                        ToggleGrid { store: clock; specs: page.uiClockLayoutToggles }
                        CycleChoice {
                            width: parent.width; label: "FONT"
                            options: page.clockFontOptions; labels: page.clockFontLabels
                            current: clock.val("fontFamily")
                            onPicked: v => clock.set("fontFamily", v)
                        }
                        SliderGrid { store: clock; specs: page.uiClockLayout }
                    }
                    SettingGroup {
                        title: "OPACITY"; key: "clockOpacity"
                        SliderGrid { store: clock; specs: page.uiClockOpacity }
                    }
                    SettingGroup {
                        title: "COLORS"; key: "clockColors"
                        ColorGrid { store: clock; specs: page.clockColors }
                        ToggleGrid { cols: 1; store: clock; specs: page.clockGradToggles }
                        ColorGrid { store: clock; specs: page.clockGradColors }
                        SliderGrid { store: clock; specs: page.clockGradSliders }
                    }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: clock.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: clock.modified
                            onClicked: clock.resetAll()
                        }
                    }
                }
            }

            // ---------------- DATE ----------------
            Section {
                title: "DATE"; key: "datewidget"
                Card {
                    SmallButton {
                        width: parent.width
                        label: page.datePreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.datePreviewOn
                        onClicked: page.toggleDatePreview()
                    }
                    SettingGroup {
                        title: "GENERAL"; key: "dateGeneral"
                        ToggleGrid { store: dateW; specs: page.uiWindowToggles }
                        SliderGrid { store: dateW; specs: [page.uiSlider("globalScale", "SCALE", 30, 200, 5, "%")] }
                    }
                    SettingGroup {
                        title: "CONTENT"; key: "dateContent"
                        ToggleGrid { store: dateW; specs: page.uiDateContent }
                    }
                    SettingGroup {
                        title: "LAYOUT"; key: "dateLayout"
                        CycleChoice {
                            width: parent.width; label: "FONT"
                            options: page.clockFontOptions; labels: page.clockFontLabels
                            current: dateW.val("fontFamily")
                            onPicked: v => dateW.set("fontFamily", v)
                        }
                        SliderGrid {
                            store: dateW
                            specs: page.uiDateLayout.concat([page.uiSlider("tiltStrength", "TILT STRENGTH", 0, 70, 1, "")])
                        }
                    }
                    Repeater {
                        model: page.dateElements
                        delegate: SettingGroup {
                            id: elBox
                            required property var modelData
                            title: modelData.l; key: "date_" + modelData.p
                            ToggleGrid { store: dateW; specs: [{ k: elBox.modelData.p + "Bold", l: "BOLD" }] }
                            SliderGrid {
                                store: dateW
                                specs: page.dateSpecs(elBox.modelData.p).filter(s => s.k !== elBox.modelData.p + "Op")
                            }
                        }
                    }
                    SettingGroup {
                        title: "OPACITY"; key: "dateOpacityGroup"
                        SliderGrid { store: dateW; specs: page.uiDateOpacity }
                    }
                    SettingGroup {
                        title: "COLORS"; key: "dateColors"
                        ColorGrid { store: dateW; specs: page.dateColors }
                        ToggleGrid { cols: 1; store: dateW; specs: [{ k: "gradient", l: "GRADIENT" }] }
                        ColorGrid { store: dateW; specs: page.dateGradColors }
                        SliderGrid { store: dateW; specs: page.dateGradSliders }
                    }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: dateW.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: dateW.modified
                            onClicked: dateW.resetAll()
                        }
                    }
                }
            }
            // ---------------- WEATHER ----------------
            Section {
                title: "WEATHER"; key: "weatherwidget"
                Card {
                    SmallButton {
                        width: parent.width
                        label: page.weatherPreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.weatherPreviewOn
                        onClicked: page.toggleWeatherPreview()
                    }
                    Note { text: "A weather card (needs curl). Toggle it with: qs ipc call weather toggle" }

                    SettingGroup {
                        title: "GENERAL"; key: "weatherGeneral"
                        ToggleGrid { store: weather; specs: page.uiWindowToggles }
                        SliderGrid { store: weather; specs: [page.uiSlider("globalScale", "SCALE", 30, 200, 5, "%")] }
                    }
                    SettingGroup {
                        title: "CONTENT"; key: "weatherContent"
                        ToggleGrid { store: weather; specs: page.weatherElements.map(e => ({ k: e.p + "On", l: e.l })) }
                        ToggleGrid { store: weather; specs: [{ k: "infoShort", l: "SHORT DETAILS", dep: "infoOn" }] }
                        SliderGrid { store: weather; specs: [page.uiSlider("forecastDays", "FORECAST DAYS", 1, 7, 1, "", "daysOn")] }
                    }
                    SettingGroup {
                        title: "LAYOUT"; key: "weatherLayout"
                        ToggleGrid { store: weather; specs: [{ k: "alignLeft", l: "ALIGN LEFT" }] }
                        CycleChoice {
                            width: parent.width; label: "FONT"
                            options: page.clockFontOptions; labels: page.clockFontLabels
                            current: weather.val("fontFamily")
                            onPicked: v => weather.set("fontFamily", v)
                        }
                        SliderGrid {
                            store: weather
                            specs: page.uiDateLayout.concat([page.uiSlider("tiltStrength", "TILT STRENGTH", 0, 70, 1, "")])
                        }
                    }
                    Repeater {
                        model: page.weatherElements
                        delegate: SettingGroup {
                            id: wxBox
                            required property var modelData
                            title: modelData.l; key: "weather_" + modelData.p
                            SliderGrid {
                                store: weather
                                specs: page.dateSpecs(wxBox.modelData.p).filter(s => {
                                    const n = s.k.slice(wxBox.modelData.p.length)
                                    if (n === "Op") return false
                                    return wxBox.modelData.p !== "icon" || (n !== "Spacing" && n !== "Weight")
                                })
                            }
                        }
                    }
                    SettingGroup {
                        title: "OPACITY"; key: "weatherOpacity"
                        SliderGrid {
                            store: weather
                            specs: page.weatherElements.map(e => page.uiOpacity(e.p + "Op", e.l, e.p + "On"))
                                   .concat([page.uiOpacity("bgOpacity", "BACKGROUND")])
                        }
                    }
                    SettingGroup {
                        title: "COLORS"; key: "weatherColors"
                        ColorGrid { store: weather; specs: page.weatherElements.map(e => ({ k: e.p + "Color", l: e.l })) }
                        ToggleGrid { cols: 1; store: weather; specs: [{ k: "gradient", l: "GRADIENT" }] }
                        ColorGrid { store: weather; specs: page.dateGradColors }
                        SliderGrid { store: weather; specs: page.dateGradSliders }
                    }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: weather.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: weather.modified
                            onClicked: weather.resetAll()
                        }
                    }
                }
            }
            // ---------------- VISUALIZER ----------------
            Section {
                title: "VISUALIZER"; key: "visualizer"
                Card {
                    SmallButton {
                        width: parent.width
                        label: page.vizPreviewOn ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.vizPreviewOn
                        onClicked: page.togglePreview("visualizer", "viz")
                    }
                    SettingGroup {
                        title: "GENERAL"; key: "vizGeneral"
                        ToggleGrid { store: viz; specs: page.uiWindowToggles }
                        SliderGrid { store: viz; specs: page.uiVizGeneral }
                    }
                    SettingGroup {
                        title: "CONTENT"; key: "vizContent"
                        CycleChoice {
                            width: parent.width; label: "STYLE"
                            options: ["bars", "wave", "ring", "ringwave"]
                            labels: ({ bars: "BARS", wave: "WAVE", ring: "RING", ringwave: "RADIAL" })
                            current: viz.val("style")
                            onPicked: v => viz.set("style", v)
                        }
                        ToggleGrid { store: viz; specs: [{ k: "mirror", l: "MIRROR" }, { k: "roundCaps", l: "ROUND ENDS" }] }
                        ToggleGrid { visible: !page.vizIsRing; store: viz; specs: [{ k: "dupOn", l: "DUPLICATE" }] }
                        ToggleGrid { visible: page.vizIsRing; store: viz; specs: page.vizRingToggles }
                        SliderGrid { store: viz; specs: [page.uiSlider("barCount", "BARS / POINTS", 4, 128, 2, "")] }
                    }
                    SettingGroup {
                        title: "LAYOUT"; key: "vizLayout"
                        ToggleGrid {
                            visible: !page.vizIsRing; store: viz
                            specs: [{ k: "customWidth", l: "CUSTOM WIDTH" },
                                    { k: "dupCustomWidth", l: "DUPLICATE CUSTOM WIDTH", dep: "dupOn" }]
                        }
                        SliderGrid { visible: !page.vizIsRing; store: viz; specs: page.vizRectSliders }
                        SliderGrid { visible: page.vizIsRing; store: viz; specs: page.vizRingSliders }
                        SliderGrid { visible: page.vizStyle === "bars" || page.vizStyle === "ring"; store: viz; specs: page.vizBarSliders }
                        SliderGrid {
                            visible: page.vizStyle === "wave" || page.vizStyle === "ringwave"; store: viz
                            specs: [page.uiSlider("lineWidth", "LINE THICKNESS", 1, 12, 1, " px")]
                        }
                        SliderGrid { store: viz; specs: page.uiVizShape }
                    }
                    SettingGroup {
                        title: "OPACITY"; key: "vizOpacity"
                        SliderGrid { store: viz; specs: page.vizOpacitySliders }
                        SliderGrid {
                            visible: page.vizStyle === "wave" || page.vizStyle === "ringwave"; store: viz
                            specs: [page.uiOpacity("fillOpacity", "FILL")]
                        }
                    }
                    SettingGroup {
                        title: "COLORS"; key: "vizColors"
                        ColorGrid { store: viz; specs: page.vizColors }
                        ToggleGrid { cols: 1; store: viz; specs: [{ k: "vizCustom", l: "CUSTOM VISUALIZER COLOR (HEX)" }] }
                        HexField {
                            label: "HEX COLOR"
                            enabled: viz.val("vizCustom")
                            value: viz.val("vizHex")
                            onAccepted: v => viz.set("vizHex", v)
                        }
                        Column {
                            width: parent.width; spacing: 8
                            visible: !page.vizIsRing && viz.val("dupOn")
                            ToggleGrid { cols: 1; store: viz; specs: [{ k: "dupOwnColor", l: "SEPARATE DUPLICATE COLOR" }] }
                            CycleChoice {
                                width: parent.width; label: "DUPLICATE"
                                enabled: viz.val("dupOwnColor") && !viz.val("dupCustom")
                                options: page.colorIds; labels: page.colorLabels
                                current: viz.val("dupColor")
                                onPicked: v => viz.set("dupColor", v)
                            }
                            ToggleGrid { cols: 1; store: viz; specs: [{ k: "dupCustom", l: "CUSTOM DUPLICATE COLOR (HEX)", dep: "dupOwnColor" }] }
                            HexField {
                                label: "DUPLICATE HEX COLOR"
                                enabled: viz.val("dupOwnColor") && viz.val("dupCustom")
                                value: viz.val("dupHex")
                                onAccepted: v => viz.set("dupHex", v)
                            }
                        }
                        Column {
                            width: parent.width; spacing: 8
                            visible: page.vizIsRing && viz.val("ringInnerBars")
                            ToggleGrid { cols: 1; store: viz; specs: [{ k: "innerOwnColor", l: "SEPARATE INNER BARS COLOR" }] }
                            CycleChoice {
                                width: parent.width; label: "INNER BARS"
                                enabled: viz.val("innerOwnColor") && !viz.val("innerCustom")
                                options: page.colorIds; labels: page.colorLabels
                                current: viz.val("innerColor")
                                onPicked: v => viz.set("innerColor", v)
                            }
                            ToggleGrid { cols: 1; store: viz; specs: [{ k: "innerCustom", l: "CUSTOM INNER BARS COLOR (HEX)", dep: "innerOwnColor" }] }
                            HexField {
                                label: "INNER BARS HEX COLOR"
                                enabled: viz.val("innerOwnColor") && viz.val("innerCustom")
                                value: viz.val("innerHex")
                                onAccepted: v => viz.set("innerHex", v)
                            }
                        }
                    }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: viz.setMany({ offsetX: 0, offsetY: 0, vizRotation: 0,
                                dupOffsetX: 0, dupOffsetY: 152, dupRotation: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: viz.modified
                            onClicked: viz.resetAll()
                        }
                    }
                }
            }

            // ---------------- OSDs (group) ----------------
            Section {
                id: secOsds
                spacing: 8
                title: "OSDs"; key: "osds"

                Column {
                    width: parent.width; spacing: 8
                    visible: !page.isCollapsed("osds")

            // ---------------- SYSTEM OSD ----------------
            Section {
                id: secShot
                title: "SYSTEM"; key: "screenshot"; small: true 

                Card {
                    SmallButton {
                        width: parent.width
                        label: page.previewing === "screenshot:osd" ? "■ STOP PREVIEW" : "▶ PREVIEW"
                        current: page.previewing === "screenshot:osd"
                        onClicked: page.togglePreview("screenshot", "osd")
                    }

                    Note { text: "Popups for screenshots, OCR, keyboard layout and microphone. Drag it to move it, right-click for live-preview settings." }

                    GroupLabel { text: "CONTENT" }
                    ToggleGrid { store: shot; specs: page.shotToggles }

                    Divider {}
                    GroupLabel { text: "SIZE, TIMING & OPACITY" }
                    SliderGrid { store: shot; specs: page.shotSliders }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITION"
                            onClicked: shot.setMany({ offsetX: 0, offsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: shot.modified
                            onClicked: shot.resetAll()
                        }
                    }
                }
            }

            // ---------------- NOTIFICATIONS ----------------
            Section {
                id: secNotif
                title: "NOTIFICATIONS"; key: "notifications"; small: true 

                Card {
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth
                            label: page.notifPinned ? "■ STOP PREVIEW" : "▶ PREVIEW"
                            current: page.notifPinned
                            onClicked: {
                                if (page.notifPinned) page.setNotifPinned(false)
                                else { page.setNotifPinned(true); page.notifTest() }
                            }
                        }
                        SmallButton {
                            width: parent.cellWidth
                            label: "SEND TEST"
                            onClicked: page.notifTest()
                        }
                    }

                    Note { text: "Changes apply to the notification popup live. Preview keeps popups on screen while you adjust them." }

                    GroupLabel { text: "CONTENT" }
                    ToggleGrid { store: notif; specs: page.notifToggles }

                    Divider {}
                    GroupLabel { text: "SIZE, TIMING & OPACITY" }
                    SliderGrid { store: notif; specs: page.notifSliders }

                    Divider {}
                    Cols {
                        cols: 1
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: notif.modified
                            onClicked: notif.resetAll()
                        }
                    }
                }
            }
    
            // ---------------- VOLUME & BRIGHTNESS ----------------
            Section {
                id: secVolume
                title: "VOLUME & BRIGHTNESS"; key: "volume"; small: true 

                Card {
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth
                            label: page.previewing === "volumeosd:vol" ? "■ STOP PREVIEW" : "▶ PREVIEW VOLUME"
                            current: page.previewing === "volumeosd:vol"
                            onClicked: page.togglePreview("volumeosd", "vol")
                        }
                        SmallButton {
                            width: parent.cellWidth
                            label: page.previewing === "volumeosd:bright" ? "■ STOP PREVIEW" : "▶ PREVIEW BRIGHTNESS"
                            current: page.previewing === "volumeosd:bright"
                            onClicked: page.togglePreview("volumeosd", "bright")
                        }
                    }

                    Note { text: "The two popups share one look. Position is changed by dragging the popup itself (right-click it for its own live-preview settings)." }

                    GroupLabel { text: "SHOW" }
                    ToggleGrid { cols: 3; store: vol; specs: page.volShowToggles }

                    Divider {}
                    GroupLabel { text: "SIZE, TIMING & OPACITY" }
                    SliderGrid { store: vol; specs: page.volSliders }

                    Divider {}
                    GroupLabel { text: "LOOK" }
                    ToggleGrid { cols: 2; store: vol; specs: page.volLookToggles }

                    Divider {}
                    SubHeader { title: "COLORS"; key: "volColors" }
                    ColorGrid { visible: !page.isCollapsed("volColors"); store: vol; specs: page.volColors }

                    Divider {}
                    Cols {
                        cols: 2
                        SmallButton {
                            width: parent.cellWidth; label: "RESET POSITIONS"
                            onClicked: vol.setMany({ volOffsetX: 0, volOffsetY: 0, brightOffsetX: 0, brightOffsetY: 0 })
                        }
                        SmallButton {
                            width: parent.cellWidth; label: "RESET ALL"
                            buttonEnabled: vol.modified
                            onClicked: vol.resetAll()
                        }
                    }
                }
            }
                }   // inner Column
            }       // secOsds
    }

    Component.onCompleted: {
        stateDirProcess.running = true; pFonts.running = true
    }
}