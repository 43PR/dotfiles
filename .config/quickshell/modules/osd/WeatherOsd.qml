import qs.modules.osd
import qs.components
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
// Layered weather card, same behaviour as DateOsd.
//
//   qs ipc call weather toggle      (also: show / hide / refresh)
//
// Card: drag to move, click to hide (optional), right-click opens the Widgets page.
// Settings: ~/.config/quickshell/state/weatherosd-state.json (watched, applies live).
// City and °C/°F come from bar-state.json (same as the bar and calendar panel).
// Hook-up: add `WeatherOsd {}` to shell.qml.
Scope {
    id: root

    // keep in sync with weatherDefaults in WidgetsPage.qml
    readonly property var defaults: ({
        clickToHide: false, onTop: false, showOnStartup: false, pinToWorkspace: false,
        tiltStrength: 0, tiltFrozen: false, tiltPosX: 0, tiltPosY: 0,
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
    property var cfg: defaults

    // ---- auto fit ----
    readonly property var rows: [["icon", "temp"], ["cond"], ["city"], ["info"], ["days"]]
    function itemHeight(k) { return cfg[k + "Size"] * (k === "days" ? 4.9 : 1.3) }
    function rowTop(r) { return Math.min(...r.map(k => cfg[k + "Y"] - itemHeight(k) / 2)) }
    // how far each element moves up because of hidden rows above it
    readonly property var shifts: {
        const out = {}
        let up = 0
        for (let i = 0; i < rows.length; i++) {
            rows[i].forEach(k => out[k] = up)
            // a hidden row gives its place to the next one, so the gap above stays the same
            if (i < rows.length - 1 && !rows[i].some(k => cfg[k + "On"]))
                up += Math.max(0, rowTop(rows[i + 1]) - rowTop(rows[i]))
        }
        return out
    }
    function posX(k) {
        // icon or temperature alone goes to the center
        if ((k === "icon" && !cfg.tempOn) || (k === "temp" && !cfg.iconOn)) return 0
        return cfg[k + "X"]
    }
    function posY(k) { return cfg[k + "Y"] - shifts[k] }

    property real iconW: 0      // lets the temperature sit right after the icon
    function itemX(k, areaW, w) {
        if (!cfg.alignLeft) return (areaW - w) / 2 + posX(k)
        return 24 + (k === "temp" && cfg.iconOn ? iconW + 16 : 0)
    }

    property bool shown: false
    property bool wasShown: false
    property bool previewing: false
    property bool initDone: false
    property bool dragging: false
    property real offsetX: 0
    property real offsetY: 0

    // ---- weather ----
    property bool useF: false
    property string city: ""
    property string geoCity: ""
    property string place: ""
    property bool haveGeo: false
    property real lat: 0
    property real lon: 0
    property var wx: null                // raw open-meteo answer
    property real fetchedAt: 0
    property bool failed: false

    function readBar() {
        try {
            const j = JSON.parse(barFile.text())
            if (typeof j.weatherF === "boolean") useF = j.weatherF
            if (typeof j.weatherCity === "string") city = j.weatherCity
        } catch (e) {}
    }
    function readCache() {
        try {
            const o = JSON.parse(cacheFile.text())
            if (!o.wx || Date.now() - o.at > 6 * 3600 * 1000) return
            wx = o.wx; fetchedAt = o.at
            geoCity = o.city; place = o.place
            lat = o.lat; lon = o.lon; haveGeo = true
        } catch (e) {}
    }
    function refresh(force) {
        if (!initDone || geoProc.running || wxProc.running) return
        if (geoCity !== city) haveGeo = false
        if (!force && haveGeo && wx && Date.now() - fetchedAt < 600000) return
        failed = false
        if (haveGeo) wxProc.running = true
        else geoProc.running = true
    }

    function fmtT(c) { return Math.round(useF ? c * 9 / 5 + 32 : c) + "°" }
    function glyphFor(c, day) {
        if (c === 0 || c === 1) return day ? "\uDB81\uDD99" : "\uDB81\uDD94"
        if (c === 2) return day ? "\uDB81\uDD95" : "\uDB83\uDF31"
        if (c === 3) return "\uDB81\uDD90"
        if (c === 45 || c === 48) return "\uDB81\uDD91"
        if (c >= 95) return "\uDB81\uDE7E"
        if (c === 56 || c === 57 || c === 66 || c === 67) return "\uDB81\uDE7F"
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "\uDB81\uDD98"
        if (c === 65 || c === 82) return "\uDB81\uDD96"
        return "\uDB81\uDD97"
    }
    function condFor(c, day) {
        if (c === 0) return day ? "Sunny" : "Clear"
        if (c === 1) return day ? "Mostly sunny" : "Mostly clear"
        if (c === 2) return "Partly cloudy"
        if (c === 3) return "Cloudy"
        if (c === 45 || c === 48) return "Fog"
        if (c >= 95) return "Thunderstorm"
        if (c >= 85) return "Snow showers"
        if (c >= 80) return "Rain showers"
        if (c >= 71) return "Snow"
        if (c >= 61) return "Rain"
        return "Drizzle"
    }

    readonly property var now: wx ? wx.current : null
    readonly property string iconText: now ? glyphFor(now.weather_code, now.is_day === 1) : "\uDB81\uDD90"
    readonly property string tempText: now ? fmtT(now.temperature_2m) : "--°"
    readonly property string condText: now ? condFor(now.weather_code, now.is_day === 1)
                                           : (failed ? "Weather unavailable" : "Loading weather…")
    readonly property string infoText: {
        if (!now) return ""
        const wind = Math.round(now.wind_speed_10m * (useF ? 0.621371 : 1)) + (useF ? " mph" : " km/h")
        const hum = Math.round(now.relative_humidity_2m) + "%"
        if (cfg.infoShort)
            return "\uDB81\uDD8E " + hum + "   \uDB81\uDD9D " + wind
        return "Humidity " + hum + "   Wind " + wind
    }
    readonly property var forecast: {
        if (!wx) return []
        const d = wx.daily
        // start at tomorrow: today is already the big reading
        return d.time.slice(1, 1 + cfg.forecastDays).map((s, i) => {
            const p = s.split("-")
            return {
                name: Qt.formatDate(new Date(+p[0], p[1] - 1, +p[2]), "ddd").toUpperCase(),
                code: d.weather_code[i + 1],
                max: d.temperature_2m_max[i + 1]
            }
        })
    }

    FileView {
        id: barFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/bar-state.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { root.readBar(); if (root.shown) root.refresh(false) }
    }
    FileView {
        id: cacheFile
        path: Quickshell.env("HOME") + "/.cache/43pr/weather-osd.json"
        blockLoading: true
        printErrors: false
    }
    Process {
        id: geoProc
        command: root.city === ""
            ? ["curl", "-sf", "-m", "10", "http://ip-api.com/json/?fields=status,city,regionName,lat,lon"]
            : ["curl", "-sf", "-m", "10",
               "https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(root.city)]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    const r = root.city === "" ? j : j.results[0]
                    root.lat = r.lat ?? r.latitude
                    root.lon = r.lon ?? r.longitude
                    root.place = root.city === "" ? (r.city || r.regionName || "") : (r.name || root.city)
                    root.geoCity = root.city
                    root.haveGeo = true
                    wxProc.running = true
                } catch (e) { root.failed = true }
            }
        }
    }
    Process {
        id: wxProc
        command: ["curl", "-sf", "-m", "15",
                  "https://api.open-meteo.com/v1/forecast?latitude=" + root.lat + "&longitude=" + root.lon
                  + "&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
                  + "&daily=weather_code,temperature_2m_max&forecast_days=8&timezone=auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    if (!j.current || !j.daily) throw new Error("bad answer")
                    root.wx = j
                    root.fetchedAt = Date.now()
                    cacheFile.setText(JSON.stringify({
                        at: root.fetchedAt, wx: j, city: root.geoCity, place: root.place, lat: root.lat, lon: root.lon
                    }))
                } catch (e) { root.failed = true }
            }
        }
    }
    Timer { interval: 600000; repeat: true; running: root.shown; onTriggered: root.refresh(false) }

    // ---- pinning ----
    property bool pinned: false          // ignores click-to-hide
    property bool windowPinned: false    // card lives in a floating window
    property Item windowHost: null
    readonly property bool pinToWorkspace: cfg.pinToWorkspace === true
    readonly property bool pinnedHere: pinned || windowPinned
    readonly property real pinW: cfg.cardW * cfg.globalScale / 100
    readonly property real pinH: cfg.cardH * cfg.globalScale / 100

    onPinToWorkspaceChanged: { pinned = false; windowPinned = false }
    onWindowPinnedChanged: if (!windowPinned) winDragging = false
    onShownChanged: {
        if (shown) refresh(false)
        else { pinned = false; windowPinned = false; dragging = false; previewing = false }
    }

    function togglePinned() {
        if (windowPinned) {
            windowPinned = false
            if (previewing) shown = wasShown
        } else if (pinToWorkspace) {
            windowPinned = true
        } else {
            pinned = !pinned
            if (!pinned && previewing) shown = wasShown
        }
    }

    // ---- dragging the pinned window ----
    property bool winDragging: false
    property bool winMoved: false
    property var gridRef: null
    property var winScreen: null
    property var cursorStart: null
    property real grabX: 0
    property real grabY: 0

    function focusedScreen() {
        var want = Hyprland.focusedMonitor?.name
        for (var i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === want) return Quickshell.screens[i]
        return Quickshell.screens[0]
    }
    function moveWindow(scr) {
        var x = Math.round(scr.x + scr.width / 2 + offsetX - Math.ceil(pinW) / 2)
        var y = Math.round(scr.y + scr.height / 2 + offsetY - Math.ceil(pinH) / 2)
        Hyprland.dispatch('hl.dsp.window.move({ x = ' + x + ', y = ' + y + ', window = "title:^weatherosd$" })')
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
        var x = cx - grabX + pinW / 2 - (winScreen.x + winScreen.width / 2)
        var y = cy - grabY + pinH / 2 - (winScreen.y + winScreen.height / 2)
        var s = gridRef.snap(x, y, pinW, pinH)
        offsetX = s.x
        offsetY = s.y
        moveWindow(winScreen)
    }

    Process {
        running: root.winDragging
        command: ["sh", "-c", "while :; do hyprctl cursorpos || exit; sleep 0.016; done"]
        stdout: SplitParser { onRead: data => root.dragWindow(data) }
    }

    function themeColor(id) {
        if (String(id).charAt(0) === "#") return id
        switch (id) {
        case "textDim": return Theme.textDim
        case "accent":  return Theme.accent
        case "accent2": return Theme.accent2 !== undefined ? Theme.accent2 : Theme.accent
        case "bg":      return Theme.bg
        case "black":   return "#000000"
        case "white":   return "#ffffff"
        }
        return Theme.text
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/weatherosd-state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: if (!root.dragging && !root.winDragging) reload()
        onLoaded: {
            try {
                var s = JSON.parse(stateFile.text())
                root.cfg = Object.assign({}, root.defaults, s)
                root.offsetX = s.offsetX || 0
                root.offsetY = s.offsetY || 0
            } catch (e) {
                console.warn("weatherosd: could not read saved state:", e)
            }
            root.start()
        }
        onLoadFailed: root.start()
    }

    function start() {
        if (initDone) return
        readBar()
        readCache()
        initDone = true
        if (cfg.showOnStartup) shown = true
        if (shown) refresh(false)
    }

    function savePosition() {
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        s.offsetX = Math.round(offsetX)
        s.offsetY = Math.round(offsetY)
        stateFile.setText(JSON.stringify(s, null, 2))
    }

    function saveTilt(frozen, px, py) {
        var t = { tiltFrozen: frozen, tiltPosX: px, tiltPosY: py }
        cfg = Object.assign({}, cfg, t)      // apply right away
        var s = {}
        try { s = JSON.parse(stateFile.text()) } catch (e) {}
        stateFile.setText(JSON.stringify(Object.assign(s, t), null, 2))
    }

    IpcHandler {
        target: "weather"
        function toggle(): void { root.shown = !root.shown }
        function show(): void { root.shown = true }
        function hide(): void { root.shown = false }
        function refresh(): void { root.refresh(true) }
        function pin(): void { if (root.shown) root.togglePinned() }
        function preview(kind: string): void {
            if (!root.previewing) root.wasShown = root.shown
            root.shown = true
            root.previewing = true
            if (root.pinToWorkspace) root.windowPinned = true
            else root.pinned = true
        }
        function previewOff(): void {
            if (!root.previewing) return
            root.windowPinned = false
            root.pinned = false
            root.previewing = false
            root.shown = root.wasShown
        }
    }

    LazyLoader {
        active: root.shown && root.windowPinned

        FloatingWindow {
            title: "weatherosd"
            color: "transparent"
            implicitWidth: Math.ceil(root.pinW)
            implicitHeight: Math.ceil(root.pinH)
            minimumSize: Qt.size(implicitWidth, implicitHeight)
            maximumSize: Qt.size(implicitWidth, implicitHeight)
            onClosed: { root.windowPinned = false; if (root.previewing) root.shown = root.wasShown }

            Timer { interval: 200; running: true; onTriggered: root.moveWindow(root.focusedScreen()) }

            Item {
                id: pinHost
                anchors.fill: parent
                Component.onCompleted: root.windowHost = pinHost
                Component.onDestruction: root.windowHost = null
            }
        }
    }

    // one text element, placed from its own settings
    component Layer: Text {
        property string el: ""
        readonly property var c: root.cfg
        color: root.themeColor(c[el + "Color"])
        opacity: c[el + "On"] ? c[el + "Op"] / 100 : 0
        rotation: c[el + "Rot"]
        font.family: c.fontFamily !== "" ? c.fontFamily : Theme.fontFamily
        font.pixelSize: c[el + "Size"]
        font.weight: c[el + "Weight"]
        font.letterSpacing: c[el + "Spacing"]
        x: root.itemX(el, parent.width, width) + (c.alignLeft ? 0 : c[el + "Spacing"] / 2)
        y: (parent.height - height) / 2 + root.posY(el)
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: root.cfg.onTop || root.dragging || root.winDragging ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "weatherosd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                Region { item: root.windowPinned ? null : card }
                Region { item: root.dragging ? scene : null }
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
                    id: card
                    readonly property real gs: root.cfg.globalScale / 100
                    width: root.cfg.cardW * gs
                    height: root.cfg.cardH * gs
                    parent: root.windowPinned && root.windowHost ? root.windowHost : scene
                    x: root.windowPinned ? 0 : (scene.width - width) / 2 + root.offsetX
                    y: root.windowPinned ? 0 : (scene.height - height) / 2 + root.offsetY

                    Rectangle {
                        anchors.fill: parent
                        radius: root.cfg.cardRadius
                        color: root.themeColor(root.cfg.bgColor)
                        opacity: root.cfg.bgOpacity / 100
                    }

                    Item {
                        id: content
                        anchors.centerIn: parent
                        width: root.cfg.cardW
                        height: root.cfg.cardH
                        scale: card.gs

                        // all elements; also the mask for the gradient
                        Item {
                            id: textSrc
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            layer.smooth: true
                            layer.textureSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))

                            Layer { el: "icon"; text: root.iconText; font.family: Theme.iconFont; onWidthChanged: root.iconW = width }
                            Layer { el: "temp"; text: root.tempText }
                            Layer { el: "cond"; text: root.condText }
                            Layer { el: "city"; text: (root.place || root.city).toUpperCase() }
                            Layer { el: "info"; text: root.infoText }

                            Row {
                                readonly property var c: root.cfg
                                readonly property string family: c.fontFamily !== "" ? c.fontFamily : Theme.fontFamily
                                opacity: c.daysOn ? c.daysOp / 100 : 0
                                rotation: c.daysRot
                                spacing: c.daysSize * 1.4
                                x: root.itemX("days", parent.width, width)
                                y: (parent.height - height) / 2 + root.posY("days")

                                Repeater {
                                    model: root.forecast
                                    delegate: Column {
                                        id: dayCol
                                        required property var modelData
                                        spacing: root.cfg.daysSize * 0.25
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: dayCol.modelData.name
                                            color: root.themeColor(root.cfg.daysColor)
                                            font.family: dayCol.parent.family
                                            font.pixelSize: root.cfg.daysSize * 0.85
                                            font.weight: root.cfg.daysWeight
                                            font.letterSpacing: root.cfg.daysSpacing
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.glyphFor(dayCol.modelData.code, true)
                                            color: root.themeColor(root.cfg.daysColor)
                                            font.family: Theme.iconFont
                                            font.pixelSize: root.cfg.daysSize * 1.6
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: root.fmtT(dayCol.modelData.max)
                                            color: root.themeColor(root.cfg.daysColor)
                                            font.family: dayCol.parent.family
                                            font.pixelSize: root.cfg.daysSize
                                            font.weight: root.cfg.daysWeight
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: gradFill
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true
                            // span the gradient over the elements, not the whole card
                            readonly property var activeKeys: ["icon", "temp", "cond", "city", "info", "days"].filter(k => root.cfg[k + "On"])
                            function half(k) { return root.cfg[k + "Size"] * (k === "days" ? 2 : 0.5) }
                            readonly property real textTop: Math.min(...activeKeys.map(k => height / 2 + root.posY(k) - half(k)))
                            readonly property real textBottom: Math.max(...activeKeys.map(k => height / 2 + root.posY(k) + half(k)))
                            function stop(pct) {
                                if (activeKeys.length === 0) return pct / 100
                                return Math.max(0, Math.min(1, (textTop + (textBottom - textTop) * pct / 100) / height))
                            }

                            gradient: Gradient {
                                GradientStop { position: gradFill.stop(Math.min(root.cfg.gradStart, root.cfg.gradEnd)); color: root.themeColor(root.cfg.gradColorA) }
                                GradientStop { position: gradFill.stop(Math.max(root.cfg.gradStart, root.cfg.gradEnd)); color: root.themeColor(root.cfg.gradColorB) }
                            }
                        }

                        MultiEffect {
                            anchors.fill: parent
                            visible: !root.cfg.gradient
                            source: textSrc
                            autoPaddingEnabled: false
                        }
                        MultiEffect {
                            anchors.fill: parent
                            visible: root.cfg.gradient
                            source: gradFill
                            maskEnabled: true
                            maskSource: textSrc
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                            autoPaddingEnabled: false
                        }
                    }

                    property real liveX: 0
                    property real liveY: 0
                    readonly property real poseX: root.cfg.tiltFrozen ? root.cfg.tiltPosX : liveX
                    readonly property real poseY: root.cfg.tiltFrozen ? root.cfg.tiltPosY : liveY
                    readonly property real strength: Math.max(0, Math.min(70, root.cfg.tiltStrength))

                    function toggleFreeze() {
                        if (root.cfg.tiltFrozen) root.saveTilt(false, root.cfg.tiltPosX, root.cfg.tiltPosY)
                        else root.saveTilt(true, liveX, liveY)
                    }

                    transform: [
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 1; y: 0; z: 0 }
                            angle: -card.poseY * card.strength
                            Behavior on angle { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
                        },
                        Rotation {
                            origin.x: card.width / 2; origin.y: card.height / 2
                            axis { x: 0; y: 1; z: 0 }
                            angle: card.poseX * card.strength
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

                    MouseArea {
                        id: da
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: root.dragging || root.winDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property point press
                        property real startX: 0
                        property real startY: 0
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
                            moved = false
                            if (mouse.button === Qt.MiddleButton) {
                                card.toggleFreeze()
                                return
                            }
                            if (mouse.button === Qt.RightButton) {
                                Quickshell.execDetached(["qs", "ipc", "call", "settings", "widgets"])
                                return
                            }
                            if (root.windowPinned) {
                                var local = da.mapToItem(null, mouse.x, mouse.y)
                                root.startWindowDrag(local.x, local.y)
                                return
                            }
                            press = da.mapToItem(scene, mouse.x, mouse.y)
                            startX = root.offsetX
                            startY = root.offsetY
                            root.dragging = true
                        }
                        onPositionChanged: mouse => {
                            if (!root.dragging) return
                            var p = da.mapToItem(scene, mouse.x, mouse.y)
                            var dx = p.x - press.x, dy = p.y - press.y
                            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return
                            moved = true
                            var s = snapGrid.snap(startX + dx, startY + dy, card.width, card.height)
                            root.offsetX = s.x
                            root.offsetY = s.y
                        }
                        onReleased: mouse => {
                            var wasClick = !moved && mouse.button === Qt.LeftButton
                            finish()
                            if (wasClick && root.cfg.clickToHide && !root.pinnedHere) root.shown = false
                        }
                        onCanceled: finish()
                    }

                    // pin button, above the drag area
                    Rectangle {
                        z: 10
                        anchors { top: parent.top; right: parent.right; margins: 6 }
                        width: 22; height: 22; radius: 7
                        color: root.pinnedHere ? Theme.alpha(Theme.accent, 0.18)
                             : pinArea.containsMouse ? Theme.alpha(Theme.text, 0.12) : "transparent"
                        opacity: cardHover.hovered ? (pinArea.containsMouse ? 1 : 0.6) : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uDB81\uDC03"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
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
}
