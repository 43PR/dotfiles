pragma ComponentBehavior: Bound

import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    // ---- user settings ----
    // Max height of the notes list before it scrolls (px at 100% scale)
    property int maxListHeight: 4000
    // Max height of one note's body text before the note itself scrolls (px at 100% scale)
    property int maxNoteBody: 300

    // ---- lifecycle -------------------------------------------------------
    property bool showing: false      // logical "panel is open"
    property bool mounted: false      // window exists
    property var targetScreen: Quickshell.screens[0]
    property real winW: 0             // reported by the window while mounted
    property real winH: 0
    property real panelH: 0           // MINIMUM panel height (notes list hidden), used for clamping

    onShowingChanged: {
        if (showing) {
            unmountTimer.stop()
            mounted = true
        } else {
            unmountTimer.restart()
        }
    }

    // must be longer than the fade-out (panel opacity = 180ms)
    Timer {
        id: unmountTimer
        interval: 300
        onTriggered: {
            root.mounted = false
            root.winW = 0
            root.winH = 0
            root.panelH = 0
        }
    }

    // ---- layout / state ---------------------------------------------------
    property int topGap: 4
    property int sideGap: 16
    property int baseWidth: 440
    property int baseRow: 48
    property int maxItems: 200

    // Multi-column overflow:
    //   When the notes no longer fit below the input box (panel dragged down),
    //   the notes that touch the bottom of the screen move into a new column
    //   beside the list (to the right if there is room, otherwise to the left).
    property int maxCols: 4
    // true : the overflowing notes fill the next column in reverse order
    //        (5 notes: note 5 goes beside note 1, then note 4 goes beside note 2)
    // false: the overflowing notes keep their order
    //        (note 4 goes beside note 1, then note 5 beside note 2)
    property bool overflowReversed: false

    property bool ready: false
    property bool dragging: false     // moving the panel
    property int menuSize: 100        // COMPONENT scale (%): panel, spacing, text
    property int textSize: 100        // TEXT size (%): fonts only, on top of the component scale
    property real offsetX: 0
    property real offsetY: 0

    // wheel accumulators so touchpads / smooth wheels step once per notch
    property real wheelAccText: 0
    property real wheelAccScale: 0

    readonly property int defaultSize: 100
    readonly property int defaultText: 100
    readonly property real ui: menuSize / 100
    readonly property real tx: textSize / 100
    readonly property int cardWidth: Math.round(baseWidth * ui)
    readonly property int rowHeight: Math.round(baseRow * ui)

    readonly property string statePath: Quickshell.env("HOME") + "/.config/quickshell/state/todo-state.json"

    onMenuSizeChanged: if (root.showing) root.setPosition(root.offsetX, root.offsetY)
    onCardWidthChanged: if (root.showing) root.setPosition(root.offsetX, root.offsetY)

    // Each note has:
    //   heading   - the note's title (optional, single line)
    //   title     - the note's body text (name kept for compatibility with old saved state)
    //   done, remindAt, notified, collapsed
    // dynamicRoles: remindAt can be 0 (int) or a big epoch-ms value (double)
    ListModel { id: todos; dynamicRoles: true }

    // layout size: follows the component scale only
    function px(n) { return Math.round(n * ui) }
    // font size: follows the component scale AND the text size
    function fpx(n) { return Math.round(n * ui * tx) }

    // component scale
    function setSize(v) {
        root.menuSize = Math.max(60, Math.min(200, Math.round(v)))
        saveTimer.restart()
    }

    // text size
    function setTextSize(v) {
        root.textSize = Math.max(60, Math.min(200, Math.round(v)))
        saveTimer.restart()
    }

    // Ctrl + wheel -> text size. One 5% step per 120 units of angleDelta (one wheel notch)
    function wheelText(delta) {
        root.wheelAccText += delta
        while (root.wheelAccText >= 120) {
            root.wheelAccText -= 120
            root.setTextSize(root.textSize + 5)
        }
        while (root.wheelAccText <= -120) {
            root.wheelAccText += 120
            root.setTextSize(root.textSize - 5)
        }
    }

    // Shift + wheel -> component scale
    function wheelScale(delta) {
        root.wheelAccScale += delta
        while (root.wheelAccScale >= 120) {
            root.wheelAccScale -= 120
            root.setSize(root.menuSize + 5)
        }
        while (root.wheelAccScale <= -120) {
            root.wheelAccScale += 120
            root.setSize(root.menuSize - 5)
        }
    }

    // Shared wheel-shortcut handler (used by the input panel AND the notes list):
    //   Ctrl  + scroll -> text size only
    //   Shift + scroll -> component scale
    // Plain scroll is not accepted, so it falls through.
    function handleWheel(wheel) {
        var dy = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
        if (wheel.modifiers & Qt.ControlModifier) {
            root.wheelText(dy)
            wheel.accepted = true
        } else if (wheel.modifiers & Qt.ShiftModifier) {
            root.wheelScale(dy)
            wheel.accepted = true
        } else {
            wheel.accepted = false
        }
    }

    // The panel can go anywhere on screen: right edge .. left edge, top edge .. bottom edge.
    // offsetX: rightMargin = sideGap - offsetX, so offsetX = sideGap puts the panel flush right.
    // offsetY: topMargin = topGap + offsetY, so offsetY = -topGap puts the panel flush top.
    function setPosition(x, y) {
        if (root.winW <= 0 || root.winH <= 0) {
            root.offsetX = x
            root.offsetY = y
            return
        }
        var maxX = root.sideGap
        var minX = Math.min(maxX, root.cardWidth + root.sideGap - root.winW)
        var minY = -root.topGap
        var maxY = Math.max(minY, root.winH - root.panelH - root.topGap)
        root.offsetX = Math.max(minX, Math.min(maxX, x))
        root.offsetY = Math.max(minY, Math.min(maxY, y))
    }

    function saveNow() {
        if (!root.ready) return
        var out = []
        for (var i = 0; i < todos.count; i++) {
            var e = todos.get(i)
            out.push({
                heading: e.heading,
                title: e.title,
                done: e.done,
                remindAt: e.remindAt,
                notified: e.notified,
                collapsed: e.collapsed,
                category: e.category
            })
        }
        store.setText(JSON.stringify({
            menuSize: root.menuSize,
            textSize: root.textSize,
            categories: root.categories,
            activeCat: root.activeCat,
            offsetX: root.offsetX,
            offsetY: root.offsetY,
            items: out
        }))
    }

    // returns true when a note was actually added
    function addTodo(t) {
        t = t.trim()
        if (t === "" || todos.count >= root.maxItems) return false
        if (root.searchText !== "") root.closeSearch()
        todos.insert(0, {
            heading: "",
            title: t,
            done: false,
            remindAt: 0,
            notified: false,
            collapsed: false,
            category: root.activeCat
        })
        saveTimer.restart()
        return true
    }

    // add a note that already has a reminder (called from the side panel's calendar)
    function addReminderNote(t, ts) {
        t = t.trim()
        if (t === "") t = "Reminder"
        if (!(ts > 0) || todos.count >= root.maxItems) return false
        todos.insert(0, {
            heading: "",
            title: t,
            done: false,
            remindAt: ts,
            notified: false,
            collapsed: false,
            category: ""
        })
        saveTimer.restart()
        root.checkReminders()
        return true
    }

    // body text
    function editTodo(i, t) {
        if (i < 0 || i >= todos.count) return
        todos.setProperty(i, "title", t)
        saveTimer.restart()
    }

    // note title
    function editHeading(i, h) {
        if (i < 0 || i >= todos.count) return
        todos.setProperty(i, "heading", h)
        saveTimer.restart()
    }

    function toggleTodo(i) {
        todos.setProperty(i, "done", !todos.get(i).done)
        saveTimer.restart()
    }

    function toggleCollapsed(i) {
        if (i < 0 || i >= todos.count) return
        todos.setProperty(i, "collapsed", !todos.get(i).collapsed)
        saveTimer.restart()
    }
    // ---- categories ----
    property var categories: []       // ["Work", "Home", ...]
    property string activeCat: ""     // "" = All

    // ---- search (Ctrl+F) ----
    property bool searchOpen: false
    property string searchText: ""

    function closeSearch() {
        root.searchOpen = false
        root.searchText = ""
    }

    // true when the note passes both the category filter and the search text
    function noteMatches(e) {
        if (root.activeCat !== "" && e.category !== root.activeCat) return false
        var q = root.searchText.trim().toLowerCase()
        if (q === "") return true
        return (e.heading || "").toLowerCase().indexOf(q) >= 0
            || (e.title || "").toLowerCase().indexOf(q) >= 0
            || (e.category || "").toLowerCase().indexOf(q) >= 0
    }
    // rectangles (in the item's own coordinates) covering every occurrence of q
    // in a TextEdit / TextInput. Matches that wrap onto a second line are split in two.
    function matchRects(item, q) {
        var out = []
        q = (q || "").trim().toLowerCase()
        if (q === "" || !item || item.width <= 0) return out

        // read these so the binding re-runs whenever the text layout changes
        var dep = item.contentWidth + item.contentHeight + item.font.pixelSize

        var s = item.text.toLowerCase()
        var from = 0
        var idx
        while ((idx = s.indexOf(q, from)) >= 0 && out.length < 200) {
            var a = item.positionToRectangle(idx)
            var b = item.positionToRectangle(idx + q.length)
            if (Math.abs(a.y - b.y) < 1) {
                out.push({ x: a.x, y: a.y, w: Math.max(1, b.x - a.x), h: a.height })
            } else {
                out.push({ x: a.x, y: a.y, w: Math.max(1, item.width - a.x), h: a.height })
                out.push({ x: 0, y: b.y, w: Math.max(1, b.x), h: b.height })
            }
            from = idx + q.length
        }
        return out
    }
    function visibleCount() {
        var c = 0
        for (var i = 0; i < todos.count; i++)
            if (root.noteMatches(todos.get(i))) c++
        return c
    }

    function setActiveCat(c) {
        root.activeCat = c
        saveTimer.restart()
    }

    function addCategory(name) {
        name = name.trim()
        if (name === "") return false
        if (root.categories.indexOf(name) < 0) {
            if (root.categories.length >= 12) return false
            root.categories = root.categories.concat([name])
        }
        root.activeCat = name
        saveTimer.restart()
        return true
    }

    // notes in the deleted category are kept (they become uncategorized)
    function removeCategory(name) {
        for (var i = 0; i < todos.count; i++)
            if (todos.get(i).category === name) todos.setProperty(i, "category", "")
        root.categories = root.categories.filter(function (c) { return c !== name })
        if (root.activeCat === name) root.activeCat = ""
        saveTimer.restart()
    }

    function setCategory(i, c) {
        if (i < 0 || i >= todos.count) return
        todos.setProperty(i, "category", c)
        saveTimer.restart()
    }
    function removeTodo(i) {
        todos.remove(i)
        saveTimer.restart()
    }

    // right-click drag: move a note to another position in the list
    function moveTodo(from, to) {
        if (from === to || from < 0 || to < 0 || from >= todos.count || to >= todos.count) return
        todos.move(from, to, 1)
        saveTimer.restart()
    }

    // ---- timer / stopwatch -------------------------------------------------
    // State lives here (not in the window), so it keeps running while the panel is closed.
    property string tMode: "timer"        // "timer" | "stopwatch"
    property bool tRunning: false
    property real tDur: 300000            // timer length (ms), default 5 min
    property real tLeft: 300000           // timer: remaining while idle / paused
    property real tEndAt: 0               // timer: epoch ms when it ends
    property real tAccum: 0               // stopwatch: elapsed ms while paused
    property real tStartAt: 0             // stopwatch: epoch ms of the last start
    property real tNow: 0                 // updated by the ticker while running

    // value shown on the display (ms)
    readonly property real tShown: tMode === "timer"
        ? (tRunning ? Math.max(0, tEndAt - tNow) : tLeft)
        : tAccum + (tRunning ? tNow - tStartAt : 0)

    function fmtDur(ms, roundUp) {
        var t = Math.max(0, roundUp ? Math.ceil(ms / 1000) : Math.floor(ms / 1000))
        var h = Math.floor(t / 3600)
        var m = Math.floor((t % 3600) / 60)
        var s = t % 60
        var p = function (n) { return (n < 10 ? "0" : "") + n }
        return h > 0 ? h + ":" + p(m) + ":" + p(s) : p(m) + ":" + p(s)
    }

    // "5" (min) "25m" "90s" "1h" "1:30" (mm:ss) "1:02:03" -> ms, or 0 if invalid
    function parseDur(s) {
        s = s.trim().toLowerCase()
        var m = s.match(/^(\d+)\s*(s|sec|m|min|h|hr)?$/)
        if (m) {
            var u = m[2] || "m"
            var f = u.charAt(0) === "s" ? 1000 : (u.charAt(0) === "h" ? 3600000 : 60000)
            return parseInt(m[1]) * f
        }
        m = s.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?$/)
        if (m) {
            if (m[3] !== undefined)
                return ((parseInt(m[1]) * 60 + parseInt(m[2])) * 60 + parseInt(m[3])) * 1000
            return (parseInt(m[1]) * 60 + parseInt(m[2])) * 1000
        }
        return 0
    }

    function tSetDur(ms) {
        root.tDur = Math.max(1000, Math.min(99 * 3600000, ms))
        if (!root.tRunning) root.tLeft = root.tDur
    }

    function tStart() {
        var n = Date.now()
        root.tNow = n
        if (root.tMode === "timer") {
            if (root.tLeft <= 0) root.tLeft = root.tDur
            root.tEndAt = n + root.tLeft
        } else {
            root.tStartAt = n
        }
        root.tRunning = true
    }

    function tPause() {
        var n = Date.now()
        if (root.tMode === "timer") root.tLeft = Math.max(0, root.tEndAt - n)
        else root.tAccum += n - root.tStartAt
        root.tRunning = false
    }

    function tToggle() { if (root.tRunning) root.tPause(); else root.tStart() }

    function tReset() {
        root.tRunning = false
        root.tAccum = 0
        root.tLeft = root.tDur
    }

    function tSetMode(m) {
        if (m === root.tMode) return
        root.tReset()
        root.tMode = m
    }

    Timer {
        id: clockTicker
        interval: 200
        repeat: true
        running: root.tRunning
        onTriggered: {
            root.tNow = Date.now()
            if (root.tMode === "timer" && root.tNow >= root.tEndAt) {
                root.tRunning = false
                root.tLeft = root.tDur
                root.notify("Timer finished")
            }
        }
    }

    // ---- reminders ---------------------------------------------------------
    function setReminder(i, ts) {
        if (i < 0 || i >= todos.count) return
        todos.setProperty(i, "remindAt", ts)
        todos.setProperty(i, "notified", false)
        saveTimer.restart()
        root.checkReminders()   // fires immediately if already due
    }

    function clearReminder(i) { root.setReminder(i, 0) }

    // Accepted:
    //   relative:   "30s" "45m" "2h" "1d" (a bare number = minutes)
    //   time:       "14:30" "14:30:15" "2pm" "2:30pm" "2:30 pm"  (next occurrence)
    //   day + time: "tmr 9am" "tomorrow 14:30" "fri 2:30pm" "2d 1pm" "today 6pm"
    // Returns epoch ms, or 0 if invalid.
    function parseTime(s) {
        var m = s.match(/^(\d{1,2})(?::(\d{2}))?(?::(\d{2}))?\s*(am|pm)?$/)
        if (!m) return null
        // a bare number is not a time (it is handled as relative minutes)
        if (m[2] === undefined && m[4] === undefined) return null
        var hh = parseInt(m[1])
        var mm = m[2] !== undefined ? parseInt(m[2]) : 0
        var ss = m[3] !== undefined ? parseInt(m[3]) : 0
        if (mm > 59 || ss > 59) return null
        if (m[4] !== undefined) {
            if (hh < 1 || hh > 12) return null
            if (m[4] === "am") hh = (hh === 12) ? 0 : hh
            else hh = (hh === 12) ? 12 : hh + 12
        } else if (hh > 23) {
            return null
        }
        return { h: hh, m: mm, s: ss }
    }

    function parseWhen(s) {
        s = s.trim().toLowerCase()

        // relative: 30s / 45m / 2h / 1d
        var m = s.match(/^(\d+)\s*(s|sec|m|min|h|hr|d)?$/)
        if (m) {
            var n = parseInt(m[1])
            var u = m[2] || "m"
            var ms
            if (u === "s" || u === "sec") ms = 1000
            else if (u.charAt(0) === "h") ms = 3600000
            else if (u === "d") ms = 86400000
            else ms = 60000
            return n > 0 ? Date.now() + n * ms : 0
        }

        // optional day word in front: today / tmr / tomorrow / fri / 2d
        var dayOffset = -1          // -1 = no day given
        var weekday = -1
        var rest = s
        var dm = s.match(/^(\S+)\s+(.+)$/)
        if (dm) {
            var tok = dm[1]
            var dd
            if (tok === "today") dayOffset = 0
            else if (tok === "tomorrow" || tok === "tmr" || tok === "tom") dayOffset = 1
            else if ((dd = tok.match(/^(\d+)d$/))) dayOffset = parseInt(dd[1])
            else if (/^(sun|mon|tue|wed|thu|fri|sat)[a-z]*$/.test(tok))
                weekday = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"].indexOf(tok.slice(0, 3))
            if (dayOffset >= 0 || weekday >= 0) rest = dm[2]
        }

        var t = root.parseTime(rest)
        if (!t) return 0

        var d = new Date()
        d.setHours(t.h, t.m, t.s, 0)

        if (weekday >= 0) {
            var diff = (weekday - new Date().getDay() + 7) % 7
            d.setDate(d.getDate() + diff)
            if (d.getTime() <= Date.now()) d.setDate(d.getDate() + 7)   // same weekday, time passed -> next week
        } else if (dayOffset >= 0) {
            d.setDate(d.getDate() + dayOffset)
            if (d.getTime() <= Date.now()) return 0                      // explicit day, but already in the past
        } else if (d.getTime() <= Date.now()) {
            d.setDate(d.getDate() + 1)                                   // plain time: next occurrence
        }
        return d.getTime()
    }

    function formatWhen(ts) {
        var d = new Date(ts)
        var now = new Date()
        var tom = new Date()
        tom.setDate(now.getDate() + 1)
        var hm = Qt.formatTime(d, d.getSeconds() !== 0 ? "HH:mm:ss" : "HH:mm")
        if (d.toDateString() === now.toDateString()) return "Today " + hm
        if (d.toDateString() === tom.toDateString()) return "Tomorrow " + hm
        return Qt.formatDate(d, "d MMM") + " " + hm
    }

    function notify(title) {
        Quickshell.execDetached([
            "notify-send",
            "-a", "Todo",
            "-u", "critical",
            "--",
            "Reminder",
            title
        ])
    }

    function checkReminders() {
        if (!root.ready) return
        var now = Date.now()
        var fired = false
        for (var i = 0; i < todos.count; i++) {
            var e = todos.get(i)
            if (!e.done && e.remindAt > 0 && !e.notified && e.remindAt <= now) {
                // prefer the note's title; fall back to its body text
                root.notify(e.heading !== "" ? e.heading : e.title)
                todos.setProperty(i, "notified", true)
                fired = true
            }
        }
        if (fired) saveTimer.restart()
    }

    // lives on the Scope, so reminders fire even while the panel is closed.
    // 1 s so second-level reminders are accurate.
    Timer {
        id: reminderTimer
        interval: 1000
        repeat: true
        running: root.ready
        triggeredOnStart: true
        onTriggered: root.checkReminders()
    }

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.saveNow()
    }

    FileView {
        id: store
        path: root.statePath
        printErrors: false

        onLoaded: {
            try {
                var data = JSON.parse(store.text())
                var arr = Array.isArray(data) ? data : (data.items || [])
                if (!Array.isArray(data)) {
                    if (typeof data.menuSize === "number")
                        root.menuSize = Math.max(60, Math.min(200, Math.round(data.menuSize)))
                    if (typeof data.textSize === "number")
                        root.textSize = Math.max(60, Math.min(200, Math.round(data.textSize)))
                    if (Array.isArray(data.categories))
                        root.categories = data.categories.filter(function (c) { return typeof c === "string" && c !== "" })
                    if (typeof data.activeCat === "string" && root.categories.indexOf(data.activeCat) >= 0)
                        root.activeCat = data.activeCat
                    if (typeof data.offsetX === "number") root.offsetX = data.offsetX
                    if (typeof data.offsetY === "number") root.offsetY = data.offsetY
                }
                for (var i = 0; i < arr.length; i++) {
                    if (typeof arr[i].title === "string")
                        todos.append({
                            heading: typeof arr[i].heading === "string" ? arr[i].heading : "",
                            title: arr[i].title,
                            done: arr[i].done === true,
                            remindAt: typeof arr[i].remindAt === "number" ? arr[i].remindAt : 0,
                            notified: arr[i].notified === true,
                            collapsed: arr[i].collapsed === true,
                            category: typeof arr[i].category === "string" ? arr[i].category : ""
                        })
                }
            } catch (e) {
                console.warn("todo: could not read saved state:", e)
            }
            root.ready = true
        }
        onLoadFailed: root.ready = true
    }

    function openMenu() {
        var mon = Hyprland.focusedMonitor
        if (mon) {
            var scr = Quickshell.screens.find(function (s) { return s.name === mon.name })
            if (scr) root.targetScreen = scr
        }
        dragging = false
        showing = true   // onShowingChanged mounts the window
    }

    function closeMenu() { showing = false; dragging = false }
    function toggleMenu() { showing ? closeMenu() : openMenu() }

    IpcHandler {
        target: "todo"
        function toggle(): void { root.toggleMenu() }
        // epoch ms is passed as a string because IPC ints are 32-bit
        function remind(text: string, whenMs: string): void { root.addReminderNote(text, parseFloat(whenMs)) }
        function show(): void { root.openMenu() }
        function hide(): void { root.closeMenu() }
    }

    // ---- small reusable components ---------------------------------------
    component ChipBtn: Rectangle {
        id: chip
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        property real ui: 1
        property real tx: 1
        property string label: ""
        property bool active: false
        property bool solid: false      // true = same background as the input / timer boxes
        property bool square: false     // true = width equals height (icon buttons)
        property bool danger: false     // red outline + red text (confirm actions)
        property string fontFamily: ""  // optional, e.g. the Nerd Font for icons
        property real glyphScale: 1     // < 1 makes the label smaller without changing the button size
        signal clicked()

        // square chips ignore the glyph's own size, so "+" and the icons are always identical
        height: chip.square
                ? Math.max(Math.round(24 * ui), Math.round(11 * ui * tx) + Math.round(12 * ui))
                : Math.max(Math.round(24 * ui), chipText.implicitHeight + Math.round(8 * ui))
        width: chip.square ? height : chipText.implicitWidth + Math.round(20 * ui)
        radius: Math.round(8 * ui)
        color: chip.solid ? Theme.bg
             : chip.active ? Theme.alpha(Theme.accent, 0.35)
             : chipArea.containsMouse ? Theme.alpha(Theme.text, 0.18) : Theme.alpha(Theme.text, 0.08)
        // solid chips can't change shade, so they show state with a border instead
        border.width: (chip.solid && (chip.active || chip.danger || chipArea.containsMouse)) ? 1 : 0
        border.color: chip.danger ? Theme.danger
                    : chip.active ? Theme.accent : Theme.alpha(Theme.text, 0.3)
        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            font.family: chip.fontFamily !== "" ? chip.fontFamily : Qt.application.font.family
            font.pixelSize: Math.round(11 * chip.ui * chip.tx * chip.glyphScale)
            color: chip.danger ? Theme.danger : Theme.text
        }

        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // ---- the window: only exists while mounted ---------------------------
    LazyLoader {
        active: root.mounted

        PanelWindow {
            id: win
            screen: root.targetScreen

            // The window is created with `showing` already true, so a plain
            // `opacity: root.showing ? 1 : 0` would pop in with no fade.
            // `reveal` starts false and is bound to `showing` one tick later.
            property bool reveal: false

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "todo"
            WlrLayershell.keyboardFocus: root.showing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            // Input regions (combined): the input panel plus one rectangle per
            // note column (so empty space around short columns stays click-through).
            mask: Region {
                item: root.showing ? panel : null
                Region { item: (root.showing && listBox.visible && listBox.nCols > 0) ? colRect0 : null }
                Region { item: (root.showing && listBox.visible && listBox.nCols > 1) ? colRect1 : null }
                Region { item: (root.showing && listBox.visible && listBox.nCols > 2) ? colRect2 : null }
                Region { item: (root.showing && listBox.visible && listBox.nCols > 3) ? colRect3 : null }
            }

            onWidthChanged: {
                root.winW = width
                if (root.showing) root.setPosition(root.offsetX, root.offsetY)
            }
            onHeightChanged: {
                root.winH = height
                if (root.showing) root.setPosition(root.offsetX, root.offsetY)
            }

            Component.onCompleted: {
                root.setPosition(root.offsetX, root.offsetY)
                Qt.callLater(function () {
                    win.reveal = Qt.binding(function () { return root.showing })
                })
            }

            Item {
                id: menuRoot
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.closeMenu()
                Keys.onPressed: function (e) {
                    if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_F) {
                        e.accepted = true
                        root.searchOpen = true
                        Qt.callLater(function () {
                            searchIn.forceActiveFocus()
                            searchIn.selectAll()
                        })
                    }
                }

                SnapGrid {
                    id: snapGrid
                    rows: 0
                    active: root.dragging && dragArea.moved
                    color: Theme.text
                }

                // ---- input panel (the part you drag) -----------------------
                Rectangle {
                    id: panel
                    width: root.cardWidth
                    // no padding: the content touches the panel's edges
                    height: panelCol.height
                    radius: root.px(20)
                    color: "transparent"

                    anchors.top: parent.top
                    anchors.topMargin: root.topGap + root.offsetY
                    anchors.right: parent.right
                    anchors.rightMargin: root.sideGap - root.offsetX

                    opacity: win.reveal ? 1 : 0
                    visible: opacity > 0

                    // Height of the input box plus the gap below it.
                    readonly property real chromeH: inputBox.height + panelCol.spacing + timerBox.height + panelCol.spacing
                                    + catBar.height + panelCol.spacing
                                    + (searchBox.visible ? searchBox.height + panelCol.spacing : 0)
                    // Where the panel's top / left edge will be once margin animations settle.
                    readonly property real targetTop: root.topGap + root.offsetY
                    readonly property real targetX: root.winW - (root.sideGap - root.offsetX) - root.cardWidth

                    // Smallest the panel can ever be. Used to clamp dragging so the
                    // panel can reach the very bottom of the screen.
                    readonly property real minH: panelCol.height

                    onMinHChanged: {
                        root.panelH = minH
                        if (root.showing) root.setPosition(root.offsetX, root.offsetY)
                    }

                    // the panel starts invisible (fade-in), so focus the input
                    // as soon as it actually becomes visible
                    onVisibleChanged: if (visible && root.showing) input.forceActiveFocus()

                    Component.onCompleted: root.panelH = panel.minH

                    Behavior on anchors.rightMargin {
                        enabled: !root.dragging && root.showing
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on anchors.topMargin {
                        enabled: !root.dragging && root.showing
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    MouseArea { anchors.fill: parent }

                    Column {
                        id: panelCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 0
                        anchors.leftMargin: 0
                        anchors.rightMargin: 0
                        spacing: root.px(10)

                        Rectangle {
                            id: inputBox
                            width: parent.width
                            // the placeholder can wrap to two lines, so it counts toward the height
                            height: Math.max(root.rowHeight,
                                             Math.max(input.contentHeight,
                                                      input.text === "" ? hint.implicitHeight : 0)
                                             + root.px(24))
                            radius: root.px(12)
                            color: Theme.bg
                            border.width: input.activeFocus ? 1 : 0
                            border.color: Theme.accent
                            Behavior on color { ColorAnimation { duration: 120 } }

                            // click anywhere in the box (not just on the text) to focus the input
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.IBeamCursor
                                onClicked: {
                                    input.forceActiveFocus()
                                    input.cursorPosition = input.length
                                }
                            }

                            TextEdit {
                                id: input
                                anchors.left: parent.left
                                anchors.leftMargin: root.px(14)
                                anchors.right: parent.right
                                anchors.rightMargin: root.px(34)
                                anchors.top: parent.top
                                anchors.topMargin: root.px(12)
                                font.pixelSize: root.fpx(12)
                                color: Theme.text
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.text
                                wrapMode: TextEdit.Wrap
                                selectByMouse: true
                                textFormat: TextEdit.PlainText

                                Keys.onPressed: function (e) {
                                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                        e.accepted = true
                                        if (e.modifiers & Qt.ShiftModifier) {
                                            input.insert(input.cursorPosition, "\n")
                                        } else if (root.addTodo(input.text)) {
                                            input.text = ""
                                            listBox.scrollY = 0
                                        }
                                    } else if (e.key === Qt.Key_Escape) {
                                        e.accepted = true
                                        root.closeMenu()
                                    }
                                }

                                Text {
                                    id: hint
                                    visible: input.text === "" && !input.inputMethodComposing
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: "Enter | Shift+Enter | Ctrl+Scroll | Shift+Scroll"
                                    font.pixelSize: root.fpx(11)
                                    color: Theme.textDim
                                    opacity: 0.7
                                }
                            }

                            // close button, top right of the input box
                            Item {
                                id: closeBtn
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                width: root.px(22)
                                height: width
                                anchors.top: parent.top
                                anchors.topMargin: root.px(6)
                                anchors.right: parent.right
                                anchors.rightMargin: root.px(8)
                                z: 5

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: root.fpx(12)
                                    color: closeArea.containsMouse ? Theme.danger : Theme.textDim
                                    opacity: closeArea.containsMouse ? 1 : 0.6
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                }

                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.closeMenu()
                                }
                            }
                        }

                        // ---- timer / stopwatch (same height as the input box) ----
                        Rectangle {
                            id: timerBox
                            width: parent.width
                            height: root.rowHeight
                            radius: root.px(12)
                            color: Theme.bg
                            border.width: tIn.activeFocus ? 1 : 0
                            border.color: Theme.accent

                            ChipBtn {
                                id: modeBtn
                                ui: root.ui
                                tx: root.tx
                                anchors.left: parent.left
                                anchors.leftMargin: root.px(12)
                                anchors.verticalCenter: parent.verticalCenter
                                label: root.tMode === "timer" ? "Timer" : "Stopwatch"
                                onClicked: root.tSetMode(root.tMode === "timer" ? "stopwatch" : "timer")
                            }

                            Row {
                                id: tBtns
                                anchors.right: parent.right
                                anchors.rightMargin: root.px(12)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: root.px(6)

                                ChipBtn {
                                    ui: root.ui
                                    tx: root.tx
                                    visible: root.tRunning || root.tAccum > 0 || root.tLeft !== root.tDur
                                    label: "Reset"
                                    onClicked: root.tReset()
                                }
                                ChipBtn {
                                    ui: root.ui
                                    tx: root.tx
                                    label: root.tRunning ? "Pause" : "Start"
                                    onClicked: {
                                        tIn.apply()        // take any typed duration first
                                        root.tToggle()
                                    }
                                }
                            }

                            TextInput {
                                id: tIn
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(root.px(110), implicitWidth + root.px(20))
                                horizontalAlignment: TextInput.AlignHCenter
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: root.fpx(17)
                                font.bold: true
                                color: Theme.text
                                opacity: 0.8
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.bg
                                selectByMouse: false
                                clip: true
                                // only the idle timer is editable
                                readOnly: root.tRunning || root.tMode !== "timer"

                                readonly property string shown: root.fmtDur(root.tShown, root.tMode === "timer")

                                Component.onCompleted: text = shown
                                onShownChanged: if (!activeFocus || readOnly) text = shown
                                onReadOnlyChanged: text = shown

                                function apply() {
                                    if (readOnly) return
                                    var ms = root.parseDur(text)
                                    if (ms > 0) root.tSetDur(ms)
                                    text = shown
                                }

                                onActiveFocusChanged: {
                                    if (activeFocus) { if (!readOnly) selectAll() }
                                    else apply()
                                }

                                Keys.onPressed: function (e) {
                                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                        e.accepted = true
                                        apply()
                                        if (!root.tRunning) root.tStart()
                                        input.forceActiveFocus()
                                    } else if (e.key === Qt.Key_Escape) {
                                        e.accepted = true
                                        root.closeMenu()
                                    }
                                }
                            }

                            // click the time to edit it (selects everything so you can just type)
                            MouseArea {
                                anchors.fill: tIn
                                cursorShape: tIn.readOnly ? Qt.ArrowCursor : Qt.IBeamCursor
                                onClicked: if (!tIn.readOnly) { tIn.forceActiveFocus(); tIn.selectAll() }
                            }
                        }
                        // ---- category chips ----
                        Flow {
                            id: catBar
                            width: parent.width
                            spacing: root.px(6)
                            property bool adding: false
                            property bool confirmDel: false

                            // cancel the confirmation after 3 s, or when another category is selected
                            Timer {
                                id: confirmTimer
                                interval: 3000
                                onTriggered: catBar.confirmDel = false
                            }
                            Connections {
                                target: root
                                function onActiveCatChanged() { catBar.confirmDel = false }
                            }

                            ChipBtn {
                                solid: true
                                ui: root.ui
                                tx: root.tx
                                label: "All"
                                active: root.activeCat === ""
                                onClicked: root.setActiveCat("")
                            }

                            Repeater {
                                model: root.categories
                                delegate: ChipBtn {
                                    solid: true
                                    required property var modelData
                                    ui: root.ui
                                    tx: root.tx
                                    label: modelData
                                    active: root.activeCat === modelData
                                    onClicked: root.setActiveCat(root.activeCat === modelData ? "" : modelData)
                                }
                            }

                            Rectangle {
                                visible: catBar.adding
                                width: root.px(120)
                                height: root.px(24)
                                radius: root.px(8)
                                color: Theme.bg
                                border.width: 1
                                border.color: Theme.accent

                                TextInput {
                                    id: catIn
                                    anchors.fill: parent
                                    anchors.leftMargin: root.px(8)
                                    anchors.rightMargin: root.px(8)
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.pixelSize: root.fpx(11)
                                    color: Theme.text
                                    selectionColor: Theme.accent
                                    selectedTextColor: Theme.bg
                                    maximumLength: 24
                                    clip: true

                                    onActiveFocusChanged: if (!activeFocus && text === "") catBar.adding = false

                                    Keys.onPressed: function (e) {
                                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                            e.accepted = true
                                            root.addCategory(catIn.text)
                                            catIn.text = ""
                                            catBar.adding = false
                                            input.forceActiveFocus()
                                        } else if (e.key === Qt.Key_Escape) {
                                            e.accepted = true
                                            catIn.text = ""
                                            catBar.adding = false
                                            input.forceActiveFocus()
                                        }
                                    }

                                    Text {
                                        visible: catIn.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Name…"
                                        font.pixelSize: root.fpx(11)
                                        color: Theme.textDim
                                        opacity: 0.7
                                    }
                                }
                            }

                            ChipBtn {
                                solid: true
                                square: true
                                ui: root.ui
                                tx: root.tx
                                label: "+"
                                onClicked: {
                                    catBar.adding = !catBar.adding
                                    if (catBar.adding) Qt.callLater(function () { catIn.forceActiveFocus() })
                                }
                            }

                            // delete (first click asks for confirmation)
                            ChipBtn {
                                visible: root.activeCat !== "" && !catBar.confirmDel
                                solid: true
                                square: true
                                fontFamily: "JetBrainsMono Nerd Font"
                                glyphScale: 0.9
                                ui: root.ui
                                tx: root.tx
                                label: "\uea81"
                                onClicked: { catBar.confirmDel = true; confirmTimer.restart() }
                            }

                            // confirm
                            ChipBtn {
                                visible: root.activeCat !== "" && catBar.confirmDel
                                solid: true
                                square: true
                                danger: true
                                ui: root.ui
                                tx: root.tx
                                label: "✓"
                                onClicked: {
                                    catBar.confirmDel = false
                                    root.removeCategory(root.activeCat)
                                }
                            }

                            // cancel
                            ChipBtn {
                                visible: root.activeCat !== "" && catBar.confirmDel
                                solid: true
                                square: true
                                ui: root.ui
                                tx: root.tx
                                label: "✕"
                                onClicked: catBar.confirmDel = false
                            }
                        }
                        // ---- search bar (Ctrl+F) ----
                        Rectangle {
                            id: searchBox
                            visible: root.searchOpen
                            width: parent.width
                            height: root.px(32)
                            radius: root.px(12)
                            color: Theme.bg
                            border.width: searchIn.activeFocus ? 1 : 0
                            border.color: Theme.accent

                            onVisibleChanged: if (!visible) searchIn.text = ""

                            TextInput {
                                id: searchIn
                                anchors.fill: parent
                                anchors.leftMargin: root.px(14)
                                anchors.rightMargin: root.px(34)
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: root.fpx(11)
                                color: Theme.text
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.bg
                                selectByMouse: true
                                clip: true

                                onTextChanged: root.searchText = text

                                Keys.onPressed: function (e) {
                                    if (e.key === Qt.Key_Escape) {
                                        e.accepted = true
                                        root.closeSearch()
                                        input.forceActiveFocus()
                                    } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                        e.accepted = true
                                        input.forceActiveFocus()
                                    }
                                }

                                Text {
                                    visible: searchIn.text === "" && !searchIn.inputMethodComposing
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Search…"
                                    font.pixelSize: root.fpx(11)
                                    color: Theme.textDim
                                    opacity: 0.7
                                }
                            }

                            // close search
                            Item {
                                width: root.px(22)
                                height: width
                                anchors.right: parent.right
                                anchors.rightMargin: root.px(8)
                                anchors.verticalCenter: parent.verticalCenter
                                HoverHandler { cursorShape: Qt.PointingHandCursor }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: root.fpx(11)
                                    color: sClose.containsMouse ? Theme.danger : Theme.textDim
                                    opacity: sClose.containsMouse ? 1 : 0.6
                                }
                                MouseArea {
                                    id: sClose
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: { root.closeSearch(); input.forceActiveFocus() }
                                }
                            }
                        }
                        Text {
                            visible: todos.count === 0
                            width: parent.width
                            height: root.px(40)
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "Nothing to do"
                            font.pixelSize: root.fpx(11)
                            color: Theme.textDim
                        }
                    }

                    // drag strip: invisible, runs along the whole top edge of the panel.
                    MouseArea {
                        id: dragArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: root.px(10)
                        z: 50
                        acceptedButtons: Qt.LeftButton
                        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        property real pressX: 0
                        property real pressY: 0
                        property real startX: 0
                        property real startY: 0
                        property bool moved: false

                        onPressed: function (mouse) {
                            moved = false
                            var p = dragArea.mapToItem(menuRoot, mouse.x, mouse.y)
                            pressX = p.x
                            pressY = p.y
                            startX = root.offsetX
                            startY = root.offsetY
                            root.dragging = true
                        }

                        onPositionChanged: function (mouse) {
                            if (!root.dragging) return
                            moved = true
                            var p = dragArea.mapToItem(menuRoot, mouse.x, mouse.y)
                            // offsets are from the top-right; the grid wants them from the screen centre
                            var baseX = root.winW / 2 - root.sideGap - panel.width / 2
                            var baseY = root.topGap + panel.height / 2 - root.winH / 2
                            var snapped = snapGrid.snap(baseX + startX + (p.x - pressX),
                                                        baseY + startY + (p.y - pressY),
                                                        panel.width, panel.height)
                            root.setPosition(snapped.x - baseX, snapped.y - baseY)
                        }

                        onReleased: {
                            if (!root.dragging) return
                            root.dragging = false
                            saveTimer.restart()
                        }

                        onCanceled: {
                            if (!root.dragging) return
                            root.dragging = false
                            saveTimer.restart()
                        }
                    }

                    // Topmost overlay for wheel shortcuts (see root.handleWheel).
                    // Plain scroll passes through. Starts below the drag strip so
                    // the strip keeps its cursor.
                    MouseArea {
                        anchors.fill: parent
                        z: 40
                        acceptedButtons: Qt.NoButton
                        onWheel: wheel => root.handleWheel(wheel)
                    }
                }

                // ---- notes: under the panel (columns grow sideways), or beside it ----
                //
                // listBox is the ORIGIN of the first notes column (zero-height
                // anchor is not needed: it simply has the first column's size).
                // Notes are laid out by relayout():
                //   * column 1 takes as many notes as fit between the input box and
                //     the bottom of the screen
                //   * the notes that touch the bottom move into column 2, 3, 4
                //     (max root.maxCols), to the right of the list if there is room,
                //     otherwise to the left
                //   * if even the last column is full, the list scrolls with the wheel
                //
                // sideT: 0 = list directly under the input box, 1 = beside the panel
                // (used when there is no room for even one row under the input box).
                Item {
                    id: listBox

                    // ---- results of relayout() ----
                    property var slots: []                    // per note index: { x, y, col } (relative to the column origin)
                    property int nCols: 0
                    property var colXs: [0, 0, 0, 0]          // left edge of each column, relative to listBox
                    property var colHs: [0, 0, 0, 0]          // height of each column
                    property real blockH: 0                   // target height of the whole block
                    property real shownH: blockH              // animated height actually shown
                    Behavior on shownH {
                        enabled: listBox.animOn
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }
                    property real scrollY: 0
                    property real maxScroll: 0
                    property bool sideMode: false
                    property bool goRight: false

                    property real sideT: sideMode ? 1 : 0
                    // horizontal distance from the panel's left edge when beside it
                    // (+ = right of the panel, - = left of the panel)
                    property real sideOff: goRight ? (root.cardWidth + root.px(10))
                                                   : -(root.cardWidth + root.px(10))
                    // no animation on the first frames after the window opens
                    readonly property bool animOn: root.showing && win.reveal && root.winH > 0

                    Behavior on sideT {
                        enabled: listBox.animOn
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }
                    Behavior on sideOff {
                        enabled: listBox.animOn
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }

                    visible: todos.count > 0 && panel.visible
                    opacity: panel.opacity

                    width: root.cardWidth
                    height: shownH

                    x: panel.x + sideT * sideOff
                    // under: right below the input box. beside: level with the panel's top,
                    // but pushed up as needed so the whole block stays on screen.
                    y: (1 - sideT) * (panel.y + panel.chromeH)
                       + sideT * Math.max(root.topGap,
                                          Math.min(panel.y, root.winH - root.topGap - listBox.shownH))

                    // ---- layout engine ----------------------------------------
                    // Anything that can change the layout changes this string,
                    // which schedules one relayout.
                    readonly property string layoutKey: [
                        panel.targetX, panel.targetTop, panel.chromeH,
                        root.winW, root.winH, root.cardWidth, root.rowHeight,
                        root.ui, root.tx, root.maxCols, root.overflowReversed, root.maxListHeight,
                        todos.count, root.activeCat, root.searchText
                    ].join("|")
                    onLayoutKeyChanged: scheduleLayout()

                    function scheduleLayout() { layoutTimer.restart() }

                    Timer {
                        id: layoutTimer
                        interval: 0
                        onTriggered: listBox.relayout()
                    }

                    // lets freshly created notes snap to their slot first and only
                    // animate on later moves
                    Timer {
                        id: placeTimer
                        interval: 30
                        onTriggered: {
                            for (var i = 0; i < todos.count; i++) {
                                var it = rep.itemAt(i)
                                if (it) it.placed = true
                            }
                        }
                    }

                    // Distribute notes (by height) into columns.
                    // Column 1 is filled in order. The notes that do not fit go into
                    // the next columns: reversed order if root.overflowReversed.
                    function fill(hs, availH, gap, cap) {
                        var n = hs.length
                        var cols = [[]]
                        var y = 0
                        var k = 0
                        while (k < n) {
                            var need = (cols[0].length > 0 ? gap : 0) + hs[k]
                            if (cap > 1 && cols[0].length > 0 && y + need > availH) break
                            y += need
                            cols[0].push(k)
                            k++
                        }
                        if (k < n) {
                            var order = []
                            var j
                            if (root.overflowReversed) { for (j = n - 1; j >= k; j--) order.push(j) }
                            else { for (j = k; j < n; j++) order.push(j) }

                            cols.push([])
                            y = 0
                            for (var o = 0; o < order.length; o++) {
                                var idx = order[o]
                                var col = cols[cols.length - 1]
                                var add = (col.length > 0 ? gap : 0) + hs[idx]
                                if (col.length > 0 && y + add > availH && cols.length < cap) {
                                    cols.push([])
                                    col = cols[cols.length - 1]
                                    y = 0
                                    add = hs[idx]
                                }
                                y += add
                                col.push(idx)
                            }
                        }
                        return cols
                    }

                    function relayout() {
                        var n = todos.count
                        if (n === 0 || root.visibleCount() === 0 || root.winH <= 0 || root.winW <= 0) {
                            slots = []
                            nCols = 0
                            blockH = 0
                            maxScroll = 0
                            scrollY = 0
                            colXs = [0, 0, 0, 0]
                            colHs = [0, 0, 0, 0]
                            return
                        }

                        var gap = root.px(8)          // vertical gap between notes
                        var colGap = root.px(10)      // horizontal gap between columns
                        var cw = root.cardWidth
                        var step = cw + colGap

                        var vis = []      // model indices of the notes shown in this category
                        var hs = []       // their heights (same order as vis)
                        for (var i = 0; i < n; i++) {
                            if (!root.noteMatches(todos.get(i))) continue
                            var it = rep.itemAt(i)
                            vis.push(i)
                            hs.push(it ? it.height : root.rowHeight)
                        }

                        // room under the input box, down to the bottom of the screen
                        var hUnder = root.winH - panel.targetTop - panel.chromeH - root.topGap
                        var side = hUnder < root.rowHeight
                        var availH = Math.max(0, side ? root.winH - 2 * root.topGap : hUnder)
                        availH = Math.min(availH, root.px(root.maxListHeight))

                        // how many columns fit on each side of the panel's left edge
                        var tx = panel.targetX
                        var extra = side ? 1 : 0      // beside the panel, the panel itself uses one column
                        var colsR = Math.floor((root.winW - root.topGap - tx + colGap) / step) - extra
                        var colsL = Math.floor((tx + cw - root.topGap + colGap) / step) - extra
                        colsR = Math.max(1, Math.min(root.maxCols, colsR))
                        colsL = Math.max(1, Math.min(root.maxCols, colsL))

                        // prefer the right; go left when the right has no room
                        var need = listBox.fill(hs, availH, gap, Math.max(colsR, colsL)).length
                        var goR = (colsR >= need) || (colsR >= colsL)
                        var cap = goR ? colsR : colsL
                        var cols = listBox.fill(hs, availH, gap, cap)

                        var dir = goR ? 1 : -1
                        var sl = new Array(n)
                        var cx = [0, 0, 0, 0]
                        var chs = [0, 0, 0, 0]
                        var maxH = 0
                        for (var c = 0; c < cols.length; c++) {
                            var yy = 0
                            for (var r = 0; r < cols[c].length; r++) {
                                var k = cols[c][r]
                                sl[vis[k]] = { x: dir * c * step, y: yy, col: c }
                                yy += hs[k] + gap
                            }
                            var h = Math.max(0, yy - gap)
                            if (c < 4) { cx[c] = dir * c * step; chs[c] = h }
                            maxH = Math.max(maxH, h)
                        }

                        listBox.goRight = goR
                        listBox.sideMode = side
                        listBox.nCols = Math.min(4, cols.length)
                        listBox.colXs = cx
                        listBox.colHs = chs
                        listBox.blockH = Math.min(maxH, availH)
                        listBox.maxScroll = Math.max(0, maxH - availH)
                        listBox.scrollY = Math.max(0, Math.min(listBox.maxScroll, listBox.scrollY))
                        listBox.slots = sl

                        placeTimer.restart()
                    }

                    function scrollBy(d) {
                        listBox.scrollY = Math.max(0, Math.min(listBox.maxScroll, listBox.scrollY - d / 2))
                    }

                    // input-region helpers, one per column (see `mask` above)
                    Item { id: colRect0; x: listBox.colXs[0]; y: 0; width: root.cardWidth; height: Math.min(listBox.colHs[0], listBox.shownH) }
                    Item { id: colRect1; x: listBox.colXs[1]; y: 0; width: root.cardWidth; height: Math.min(listBox.colHs[1], listBox.shownH) }
                    Item { id: colRect2; x: listBox.colXs[2]; y: 0; width: root.cardWidth; height: Math.min(listBox.colHs[2], listBox.shownH) }
                    Item { id: colRect3; x: listBox.colXs[3]; y: 0; width: root.cardWidth; height: Math.min(listBox.colHs[3], listBox.shownH) }
                    // scroll position indicator
                    Rectangle {
                        visible: listBox.maxScroll > 0
                        z: 5
                        width: root.px(3)
                        radius: width / 2
                        color: Theme.alpha(Theme.text, 0.35)
                        x: listBox.colXs[Math.max(0, listBox.nCols - 1)] + root.cardWidth - width - root.px(2)
                        height: Math.max(root.px(24),
                                         listBox.blockH * listBox.blockH / (listBox.blockH + listBox.maxScroll))
                        y: listBox.maxScroll > 0
                           ? (listBox.blockH - height) * listBox.scrollY / listBox.maxScroll
                           : 0
                    }
                    // Clipping window for all columns. It is very wide (so it never
                    // clips sideways) and as tall as the block (so overflow in the
                    // last column is clipped and can be scrolled).
                    Item {
                        id: viewport
                        readonly property real padX: root.winW
                        x: -padX
                        y: 0
                        width: 2 * padX + root.cardWidth
                        height: listBox.shownH
                        clip: true

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                root.handleWheel(event)
                                if (!event.accepted && listBox.maxScroll > 0) {
                                    listBox.scrollBy(event.angleDelta.y)
                                    event.accepted = true
                                }
                            }
                        }

                        Item {
                            id: scroller
                            y: -listBox.scrollY

                            Repeater {
                                id: rep
                                model: todos
                                onItemAdded: listBox.scheduleLayout()
                                onItemRemoved: listBox.scheduleLayout()

                                delegate: Rectangle {
                                    id: entry
                                    required property int index
                                    required property string heading
                                    required property string title
                                    required property bool done
                                    required property real remindAt
                                    required property bool notified
                                    required property bool collapsed
                                    required property string category
                                    property bool tagging: false

                                    // reminder picker open?
                                    property bool picking: false
                                    // being dragged with right-click
                                    property bool reordering: false
                                    // becomes true shortly after the note got its first slot
                                    property bool placed: false

                                    // a collapsed note never shows the reminder picker
                                    onCollapsedChanged: if (entry.collapsed) { entry.picking = false; entry.tagging = false }
                                    onCategoryChanged: listBox.scheduleLayout()

                                    // position comes from the layout engine
                                    readonly property var slot: (entry.index >= 0 && entry.index < listBox.slots.length)
                                                                ? listBox.slots[entry.index] : null
                                    // remember the last slot so a note that gets filtered out
                                    // fades where it was instead of jumping to the corner
                                    property var lastSlot: null
                                    onSlotChanged: if (slot) lastSlot = slot
                                    readonly property var pos: slot ? slot : lastSlot

                                    opacity: slot ? 1 : 0
                                    visible: opacity > 0
                                    Behavior on opacity {
                                        enabled: listBox.animOn
                                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                    }
                                    x: viewport.padX + (pos ? pos.x : 0)
                                    y: pos ? pos.y : 0

                                    Behavior on x {
                                        enabled: entry.placed && listBox.animOn
                                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on y {
                                        enabled: entry.placed && listBox.animOn
                                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                    }

                                    onHeightChanged: listBox.scheduleLayout()
                                    onIndexChanged: listBox.scheduleLayout()
                                    Component.onCompleted: listBox.scheduleLayout()

                                    width: root.cardWidth
                                    height: Math.max(root.rowHeight,
                                                     content.height + root.px(22),
                                                     btnCol.height + root.px(16))
                                    radius: root.px(12)
                                    color: Theme.bg
                                    border.width: (edit.activeFocus || titleEdit.activeFocus || entry.reordering) ? 1 : 0
                                    border.color: Theme.accent
                                    z: entry.reordering ? 2 : 1
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    MouseArea {
                                        id: hoverArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton
                                        onClicked: {
                                            // clicking a collapsed note expands it
                                            if (entry.collapsed) {
                                                root.toggleCollapsed(entry.index)
                                            } else {
                                                edit.forceActiveFocus()
                                                edit.cursorPosition = edit.length
                                            }
                                        }
                                    }

                                    Rectangle {
                                        id: check
                                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                                        width: root.px(15)
                                        height: width
                                        radius: root.px(8)
                                        anchors.left: parent.left
                                        anchors.leftMargin: root.px(14)
                                        anchors.top: parent.top
                                        anchors.topMargin: root.px(12)
                                        color: entry.done ? Theme.accent : "transparent"
                                        border.width: 1
                                        border.color: entry.done ? Theme.accent : Theme.alpha(Theme.text, 0.3)
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: entry.done
                                            text: "✓"
                                            font.pixelSize: root.fpx(13)
                                            font.bold: true
                                            color: Theme.bg
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleTodo(entry.index)
                                        }
                                    }

                                    // title + body + reminder stuff, stacked
                                    Column {
                                        id: content
                                        anchors.left: check.right
                                        anchors.leftMargin: root.px(11)
                                        anchors.right: btnCol.left
                                        anchors.rightMargin: root.px(6)
                                        anchors.top: parent.top
                                        anchors.topMargin: root.px(11)
                                        spacing: root.px(4)

                                        // note title (single line)
                                        TextInput {
                                            id: titleEdit
                                            width: content.width
                                            visible: entry.heading !== "" || !entry.collapsed
                                            enabled: !entry.collapsed 
                                            font.pixelSize: root.fpx(12)
                                            font.bold: true
                                            font.strikeout: entry.done
                                            color: entry.done ? Theme.textDim : Theme.text
                                            opacity: entry.done ? 0.7 : 1
                                            selectionColor: Theme.accent
                                            selectedTextColor: Theme.bg
                                            selectByMouse: true
                                            clip: true

                                            Component.onCompleted: titleEdit.text = entry.heading
                                            Repeater {
                                                model: root.matchRects(titleEdit, root.searchText)
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    x: modelData.x
                                                    y: modelData.y
                                                    width: modelData.w
                                                    height: modelData.h
                                                    radius: 2
                                                    color: Theme.alpha(Theme.accent, 0.45)
                                                    z: -1
                                                }
                                            }
                                            HoverHandler { cursorShape: Qt.IBeamCursor }
                                            onTextChanged: {
                                                if (titleEdit.activeFocus)
                                                    root.editHeading(entry.index, titleEdit.text)
                                            }

                                            Keys.onPressed: function (e) {
                                                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                                                        || e.key === Qt.Key_Tab) {
                                                    e.accepted = true
                                                    if (entry.collapsed) input.forceActiveFocus()
                                                    else edit.forceActiveFocus()
                                                } else if (e.key === Qt.Key_Escape) {
                                                    e.accepted = true
                                                    root.closeMenu()
                                                }
                                            }

                                            Text {
                                                visible: titleEdit.text === "" && !entry.collapsed
                                                         && !titleEdit.inputMethodComposing
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Title"
                                                font.pixelSize: root.fpx(11)
                                                font.bold: false
                                                color: Theme.textDim
                                                opacity: 0.5
                                            }
                                        }

                                        // collapsed + no title: show the first line of the body instead
                                        Text {
                                            visible: entry.collapsed && entry.heading === ""
                                            width: content.width
                                            text: entry.title.split("\n")[0] !== "" ? entry.title.split("\n")[0] : "(empty)"
                                            elide: Text.ElideRight
                                            maximumLineCount: 1
                                            font.pixelSize: root.fpx(11)
                                            font.strikeout: entry.done
                                            color: entry.done ? Theme.textDim : Theme.text
                                            opacity: entry.done ? 0.7 : 1
                                        }

                                        // note body (scrolls inside the note once it reaches maxNoteBody)
                                        Flickable {
                                            id: bodyFlick
                                            width: content.width
                                            height: Math.min(edit.contentHeight, root.px(root.maxNoteBody))
                                            visible: !entry.collapsed
                                            contentWidth: width
                                            contentHeight: edit.contentHeight
                                            clip: true
                                            interactive: false      // wheel is handled below, so mouse selection still works
                                            boundsBehavior: Flickable.StopAtBounds

                                            // per-note scroll bar (only when this note overflows)
                                            Rectangle {
                                                id: noteTrack
                                                visible: bodyFlick.contentHeight > bodyFlick.height + 1
                                                z: 20
                                                width: root.px(4)
                                                radius: width / 2
                                                x: bodyFlick.width - width
                                                y: bodyFlick.contentY
                                                height: bodyFlick.height
                                                color: Theme.alpha(Theme.text, 0.12)

                                                Rectangle {
                                                    width: parent.width
                                                    radius: width / 2
                                                    color: Theme.alpha(Theme.text, 0.6)
                                                    height: Math.max(root.px(16),
                                                                     noteTrack.height * bodyFlick.height / bodyFlick.contentHeight)
                                                    y: (noteTrack.height - height) * bodyFlick.contentY
                                                       / Math.max(1, bodyFlick.contentHeight - bodyFlick.height)
                                                }
                                            }

                                            WheelHandler {
                                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                                onWheel: event => {
                                                    // Ctrl / Shift shortcuts first
                                                    root.handleWheel(event)
                                                    if (event.accepted) return
                                                    var maxY = bodyFlick.contentHeight - bodyFlick.height
                                                    var dy = event.angleDelta.y
                                                    if (maxY > 0 && ((dy > 0 && bodyFlick.contentY > 0)
                                                                     || (dy < 0 && bodyFlick.contentY < maxY))) {
                                                        bodyFlick.contentY = Math.max(0, Math.min(maxY, bodyFlick.contentY - dy / 2))
                                                        event.accepted = true
                                                    } else {
                                                        event.accepted = false
                                                    }
                                                }
                                            }

                                            TextEdit {
                                                id: edit
                                                width: bodyFlick.width - root.px(8)
                                                font.pixelSize: root.fpx(11)
                                                font.strikeout: entry.done
                                                color: entry.done ? Theme.textDim : Theme.text
                                                opacity: entry.done ? 0.7 : 1
                                                selectionColor: Theme.accent
                                                selectedTextColor: Theme.bg
                                                wrapMode: TextEdit.Wrap
                                                selectByMouse: true
                                                textFormat: TextEdit.PlainText

                                                Component.onCompleted: edit.text = entry.title

                                                // keep the cursor visible while typing
                                                onCursorRectangleChanged: {
                                                    var r = edit.cursorRectangle
                                                    if (r.y < bodyFlick.contentY)
                                                        bodyFlick.contentY = r.y
                                                    else if (r.y + r.height > bodyFlick.contentY + bodyFlick.height)
                                                        bodyFlick.contentY = r.y + r.height - bodyFlick.height
                                                }

                                                Repeater {
                                                    model: root.matchRects(edit, root.searchText)
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        x: modelData.x
                                                        y: modelData.y
                                                        width: modelData.w
                                                        height: modelData.h
                                                        radius: 2
                                                        color: Theme.alpha(Theme.accent, 0.45)
                                                        z: -1
                                                    }
                                                }
                                                HoverHandler { cursorShape: Qt.IBeamCursor }
                                                onTextChanged: {
                                                    if (edit.activeFocus)
                                                        root.editTodo(entry.index, edit.text)
                                                }

                                                Keys.onPressed: function (e) {
                                                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                                        e.accepted = true
                                                        if (e.modifiers & Qt.ShiftModifier) {
                                                            edit.insert(edit.cursorPosition, "\n")
                                                        } else {
                                                            input.forceActiveFocus()
                                                        }
                                                    } else if (e.key === Qt.Key_Escape) {
                                                        e.accepted = true
                                                        root.closeMenu()
                                                    }
                                                }
                                            }
                                        }

                                        // reminder label + picker, below the text
                                        Column {
                                            id: extras
                                            width: content.width
                                            // an empty Column would still add spacing to `content`
                                            visible: entry.remindAt > 0 || entry.picking || entry.tagging
                                                     || (entry.category !== "" && root.activeCat === "")
                                            spacing: root.px(6)
                                            Text {
                                                visible: entry.category !== "" && root.activeCat === ""
                                                text: "#" + entry.category
                                                font.pixelSize: root.fpx(10)
                                                color: Theme.textDim
                                            }

                                            Flow {
                                                visible: entry.tagging
                                                width: parent.width
                                                spacing: root.px(6)

                                                ChipBtn {
                                                    ui: root.ui
                                                    tx: root.tx
                                                    label: "None"
                                                    active: entry.category === ""
                                                    onClicked: { root.setCategory(entry.index, ""); entry.tagging = false }
                                                }
                                                Repeater {
                                                    model: root.categories
                                                    delegate: ChipBtn {
                                                        required property var modelData
                                                        ui: root.ui
                                                        tx: root.tx
                                                        label: modelData
                                                        active: entry.category === modelData
                                                        onClicked: { root.setCategory(entry.index, modelData); entry.tagging = false }
                                                    }
                                                }
                                            }
                                            Text {
                                                font.family: "JetBrainsMono Nerd Font"
                                                visible: entry.remindAt > 0
                                                text: "\uf017  " + root.formatWhen(entry.remindAt)
                                                      + (entry.notified ? "  ·  sent" : "")
                                                font.pixelSize: root.fpx(10)
                                                color: entry.notified ? Theme.textDim : Theme.accent
                                            }

                                            Flow {
                                                visible: entry.picking
                                                width: parent.width
                                                spacing: root.px(6)

                                                Repeater {
                                                    // s = seconds
                                                    model: [
                                                        { l: "5m",  s: 300 },
                                                        { l: "25m", s: 1500 },
                                                        { l: "1h",  s: 3600 },
                                                    ]

                                                    delegate: ChipBtn {
                                                        required property var modelData
                                                        ui: root.ui
                                                        tx: root.tx
                                                        label: modelData.l
                                                        onClicked: {
                                                            root.setReminder(entry.index, Date.now() + modelData.s * 1000)
                                                            entry.picking = false
                                                        }
                                                    }
                                                }

                                                ChipBtn {
                                                    visible: entry.remindAt > 0
                                                    ui: root.ui
                                                    tx: root.tx
                                                    label: "Clear"
                                                    onClicked: {
                                                        root.clearReminder(entry.index)
                                                        entry.picking = false
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                id: customBox
                                                visible: entry.picking
                                                property bool bad: false
                                                width: parent.width
                                                height: Math.max(root.px(26), customInput.contentHeight + root.px(10))
                                                radius: root.px(8)
                                                color: Theme.alpha(Theme.text, 0.08)
                                                border.width: (customInput.activeFocus || bad) ? 1 : 0
                                                border.color: bad ? Theme.danger : Theme.accent

                                                TextInput {
                                                    id: customInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: root.px(8)
                                                    anchors.rightMargin: root.px(8)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    font.pixelSize: root.fpx(11)
                                                    color: Theme.text
                                                    selectionColor: Theme.accent
                                                    selectedTextColor: Theme.bg
                                                    clip: true

                                                    onTextChanged: customBox.bad = false
                                                    HoverHandler { cursorShape: Qt.IBeamCursor }
                                                    Keys.onPressed: function (e) {
                                                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                                                            e.accepted = true
                                                            var ts = root.parseWhen(customInput.text)
                                                            if (ts > 0) {
                                                                root.setReminder(entry.index, ts)
                                                                customInput.text = ""
                                                                entry.picking = false
                                                                input.forceActiveFocus()
                                                            } else {
                                                                customBox.bad = true
                                                            }
                                                        } else if (e.key === Qt.Key_Escape) {
                                                            e.accepted = true
                                                            entry.picking = false
                                                            input.forceActiveFocus()
                                                        }
                                                    }

                                                    Text {
                                                        visible: customInput.text === ""
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "e.g. 15m · 20:10 · 9am · 2:30pm · fri 14:30"
                                                        font.pixelSize: root.fpx(11)
                                                        color: Theme.textDim
                                                        opacity: 0.7
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Right-hand button stack, top to bottom:
                                    //   ▾/▸ collapse / expand
                                    //   ⏰ reminder   (hidden while the note is collapsed)
                                    //   ✕ delete
                                    Column {
                                        id: btnCol
                                        anchors.right: parent.right
                                        anchors.rightMargin: root.px(10)
                                        anchors.top: parent.top
                                        anchors.topMargin: root.px(8)
                                        spacing: 5
                                        Item {
                                            id: collapseBtn
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            width: root.px(22)
                                            height: width

                                            Text {
                                                anchors.centerIn: parent
                                                text: entry.collapsed ? "⌵" : "⌃"
                                                font.pixelSize: root.fpx(12)
                                                color: collapseArea.containsMouse ? Theme.accent : Theme.textDim
                                                opacity: collapseArea.containsMouse ? 1 : 0.4
                                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                            }

                                            MouseArea {
                                                id: collapseArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.toggleCollapsed(entry.index)
                                            }
                                        }
                                        Item {
                                            id: bellBtn
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            width: root.px(22)
                                            height: width
                                            visible: !entry.collapsed

                                            Text {
                                                anchors.centerIn: parent
                                                text: "\ueaa2"
                                                font.family: Theme.iconFont
                                                font.pixelSize: root.fpx(12)
                                                color: Theme.textDim
                                                opacity: (bellArea.containsMouse || entry.picking) ? 1 : 0.4
                                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                            }

                                            MouseArea {
                                                id: bellArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    entry.picking = !entry.picking
                                                    if (entry.picking)
                                                        Qt.callLater(function () { customInput.forceActiveFocus() })
                                                }
                                            }
                                        }
                                        Item {
                                            id: tagBtn
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            width: root.px(22)
                                            height: width
                                            visible: !entry.collapsed

                                            Text {
                                                anchors.centerIn: parent
                                                text: "#"
                                                font.pixelSize: root.fpx(12)
                                                color: Theme.textDim
                                                opacity: (tagArea.containsMouse || entry.tagging) ? 1 : 0.4
                                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                            }

                                            MouseArea {
                                                id: tagArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: entry.tagging = !entry.tagging
                                            }
                                        }
                                        Item {
                                            id: delBtn
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            width: root.px(22)
                                            height: width
                                            visible: !entry.collapsed   
                                            Text {
                                                anchors.centerIn: parent
                                                text: "✕"
                                                font.pixelSize: root.fpx(12)
                                                color: delArea.containsMouse ? Theme.danger : Theme.textDim
                                                opacity: delArea.containsMouse ? 1 : 0.4
                                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                            }

                                            MouseArea {
                                                id: delArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.removeTodo(entry.index)
                                            }
                                        }
                                    }

                                    // Right-click + drag: reorder this note (works across columns).
                                    MouseArea {
                                        id: reorderArea
                                        anchors.fill: parent
                                        acceptedButtons: Qt.RightButton
                                        preventStealing: true

                                        onPressed: entry.reordering = true
                                        onReleased: entry.reordering = false
                                        onCanceled: entry.reordering = false

                                        onPositionChanged: function (mouse) {
                                            if (!pressed) return
                                            // cursor position in the notes' coordinates
                                            var p = reorderArea.mapToItem(scroller, mouse.x, mouse.y)

                                            // which other note is under the cursor?
                                            var hit = -1
                                            for (var i = 0; i < todos.count; i++) {
                                                if (i === entry.index) continue
                                                var o = rep.itemAt(i)
                                                if (!o || !o.visible) continue
                                                if (p.x >= o.x && p.x <= o.x + o.width
                                                        && p.y >= o.y && p.y <= o.y + o.height) {
                                                    hit = i
                                                    break
                                                }
                                            }
                                            if (hit < 0) return

                                            var other = rep.itemAt(hit)
                                            var sameCol = other.slot && entry.slot && other.slot.col === entry.slot.col
                                            if (sameCol) {
                                                // swap only after crossing the middle of the other note, so notes
                                                // of different heights don't flip back and forth
                                                var mid = other.y + other.height / 2
                                                var ok = (other.y < entry.y && p.y < mid)
                                                         || (other.y > entry.y && p.y > mid)
                                                if (!ok) return
                                            }
                                            root.moveTodo(entry.index, hit)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}