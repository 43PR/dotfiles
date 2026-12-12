import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.modules.bar

// Replacement for rofi: app search (+ open windows), clipboard history (cliphist) and opacity control.
//
//   qs ipc call launcher apps         open / toggle the app + window search
//   qs ipc call launcher clipboard    open / toggle clipboard history
//   qs ipc call launcher opacity      open / toggle the opacity picker
//   qs ipc call launcher hide
//
// Settings live in state/launcher-state.json (edited from AppLauncherPage.qml).
// Needs: cliphist + wl-clipboard (clipboard mode), the opacity script (opacity mode).
Scope {
    id: root

    // Keep in sync with `defaults` in AppLauncherPage.qml
    readonly property var defaults: ({
        width: 420, lines: 3, typingLines: 4, inputAlpha: 0, iconAlpha: 1, iconColor: "accent", dragEnabled: true, syncOpacity: false, offX: 0, offY: 0, itemH: 44, iconSize: 24, radius: 10, inputH: 38, scale: 1, borderWidth: 1, dim: 0,
        startMode: "apps", matching: "prefix", sortMode: "recent",
        showWindows: true, showIcons: true, showTabs: false, centerInput: false,
        hoverSelect: true, clickToExit: true, wrapNav: true, animate: true, placeholder: "",
        clipMax: 200, opacityMin: 20, opacityStep: 10,
        appsCols: 1, clipCols: 1, opacityCols: 1,
        opacityScript: "~/.config/hypr/scripts/opacity.sh"
    })
    readonly property var modes: ["apps", "clipboard", "opacity"]
    readonly property var modeLabels: ({ apps: "APPS", clipboard: "CLIPBOARD", opacity: "OPACITY" })
    readonly property var modeGlyphs: ({ apps: "\uf002", clipboard: "\uf0ea", opacity: "\uf042" })
    readonly property var config: cfg

    FileView {
        id: cfgFile; path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-state.json"; printErrors: false
        watchChanges: true; onFileChanged: reload()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }
        adapter: JsonAdapter {
            id: cfg
            property int width: root.defaults.width; property int lines: root.defaults.lines
            property int typingLines: root.defaults.typingLines
            property real inputAlpha: root.defaults.inputAlpha; property real iconAlpha: root.defaults.iconAlpha
            property string iconColor: root.defaults.iconColor
            property bool dragEnabled: root.defaults.dragEnabled
            property bool syncOpacity: root.defaults.syncOpacity
            property int offX: root.defaults.offX; property int offY: root.defaults.offY
            property int itemH: root.defaults.itemH; property int iconSize: root.defaults.iconSize
            property int radius: root.defaults.radius; property int inputH: root.defaults.inputH
            property real scale: root.defaults.scale; property real borderWidth: root.defaults.borderWidth
            property real dim: root.defaults.dim
            property string startMode: root.defaults.startMode; property string matching: root.defaults.matching
            property string sortMode: root.defaults.sortMode
            property bool showWindows: root.defaults.showWindows; property bool showIcons: root.defaults.showIcons
            property bool showTabs: root.defaults.showTabs
            property bool centerInput: root.defaults.centerInput; property bool hoverSelect: root.defaults.hoverSelect
            property bool clickToExit: root.defaults.clickToExit; property bool wrapNav: root.defaults.wrapNav
            property bool animate: root.defaults.animate; property string placeholder: root.defaults.placeholder
            property int clipMax: root.defaults.clipMax; property int opacityMin: root.defaults.opacityMin
            property int opacityStep: root.defaults.opacityStep
            property int appsCols: root.defaults.appsCols
            property int clipCols: root.defaults.clipCols
            property int opacityCols: root.defaults.opacityCols
            property string opacityScript: root.defaults.opacityScript
        }
    }

    // ------------------------------------------------------------------
    // State
    // ------------------------------------------------------------------
    property bool open: false
    property string mode: "apps"
    property string query: ""
    property string screenName: ""
    property int sel: 0
    readonly property int cols: Math.max(1, Math.min(3,
        mode === "clipboard" ? cfg.clipCols : mode === "opacity" ? cfg.opacityCols : cfg.appsCols))
    readonly property int visibleRows: {
        const base = query.trim() === "" ? cfg.lines : cfg.typingLines;
        const needed = Math.ceil(results.length / cols);
        return base <= 0 ? 0 : Math.max(1, Math.min(base, needed));
    }

    function s(n) { return Math.round(n * cfg.scale); }

    function show(m) {
        const fm = Hyprland.focusedMonitor;
        screenName = fm ? fm.name : (Quickshell.screens[0] ? Quickshell.screens[0].name : "");
        query = "";
        mode = modes.indexOf(m) >= 0 ? m : cfg.startMode;
        if (mode === "clipboard") refreshClip();
        open = true;
    }
    function hide() { open = false; }
    function toggle(m) {
        const want = modes.indexOf(m) >= 0 ? m : cfg.startMode;
        if (open && mode === want) hide(); else show(want);
    }
    function setMode(m) {
        if (modes.indexOf(m) < 0) return;
        mode = m; query = "";
        if (m === "clipboard") refreshClip();
    }
    function cycleMode(d) { setMode(modes[(modes.indexOf(mode) + d + modes.length) % modes.length]); }
    function move(d) {
        const n = results.length;
        if (n === 0) return;
        const j = sel + d;
        sel = cfg.wrapNav ? (j % n + n) % n : Math.max(0, Math.min(n - 1, j));
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle(""); }
        function apps(): void { root.toggle("apps"); }
        function clipboard(): void { root.toggle("clipboard"); }
        function opacity(): void { root.toggle("opacity"); }
        function show(mode: string): void { root.show(mode); }
        function hide(): void { root.hide(); }
    }

    // ------------------------------------------------------------------
    // Icons / app names (same lookup idea as the bar's open-apps module)
    // ------------------------------------------------------------------
    function desktopEntry(appId) {
        const id = appId ?? "";
        try { return DesktopEntries.heuristicLookup(id) ?? DesktopEntries.byId(id) ?? null; }
        catch (e) { return null; }
    }
    function iconPath(name) {
        const n = name ?? "";
        if (n.startsWith("/")) return "file://" + n;
        const p = n !== "" ? Quickshell.iconPath(n, true) : "";
        return p !== "" ? p : (Quickshell.iconPath("application-x-executable", true) || Quickshell.iconPath("image-missing"));
    }
    function iconFor(appId) {
        const e = desktopEntry(appId);
        return iconPath(e && e.icon ? e.icon : (appId ?? "").toLowerCase());
    }
    function appName(appId) {
        const e = desktopEntry(appId);
        return e && e.name ? e.name : (appId ?? "");
    }

    // ------------------------------------------------------------------
    // Matching: -1 = no match, lower = better
    // ------------------------------------------------------------------
    function rank(title, q) {
        if (q === "") return 0;
        const t = title;
        if (t.startsWith(q)) return 0;
        if (cfg.matching === "prefix") return -1;
        if (t.split(/[\s\-_.\u00b7]+/).some(w => w.startsWith(q))) return 1;
        if (cfg.matching === "words") return -1;
        if (t.indexOf(q) >= 0) return 2;
        if (cfg.matching === "contains") return -1;
        let i = 0;
        for (let k = 0; k < t.length && i < q.length; k++) if (t[k] === q[i]) i++;
        return i === q.length ? 3 : -1;
    }

    // ------------------------------------------------------------------
    // Result lists
    // ------------------------------------------------------------------
    function appResults(raw) {
        if (raw.startsWith(">")) {
            const c = raw.slice(1).trim();
            return c === "" ? [] : [{ kind: "run", title: "Run: " + c, sub: "", payload: c }];
        }
        const q = raw.toLowerCase();
        const out = [];
        for (const a of appIndex) {
            const r = rank(a.lower, q);
            if (r >= 0) out.push({ kind: "app", g: 1, r: r, title: a.title, lower: a.lower, sub: "", icon: a.icon, iconSrc: a.iconSrc, payload: a.payload });
        }
        if (cfg.sortMode === "recent")
            return out.sort((x, y) => x.g - y.g || x.r - y.r
                || (history[y.payload.id] ?? 0) - (history[x.payload.id] ?? 0)
                || (x.lower < y.lower ? -1 : x.lower > y.lower ? 1 : 0));
        if (cfg.sortMode === "none") return out.sort((x, y) => x.g - y.g || x.r - y.r);
        return out.sort((x, y) => x.g - y.g || x.r - y.r || (x.lower < y.lower ? -1 : x.lower > y.lower ? 1 : 0));
    }

    readonly property var appIndex: {
        const out = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue;
            out.push({ title: e.name, lower: e.name.toLowerCase(), icon: e.icon, iconSrc: iconPath(e.icon), payload: e });
        }
        return out;
    }
    property var history: ({})
    FileView {
        id: histFile
        path: Quickshell.env("HOME") + "/.config/quickshell/state/launcher-history.json"; printErrors: false
        onLoaded: { try { root.history = JSON.parse(text()); } catch (e) {} }
    }
    property var clipItems: []
    property bool clipOk: true
    function refreshClip() { if (!clipProc.running) clipProc.running = true; }
    Process {
        id: clipProc; command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const l of text.split("\n")) {
                    const i = l.indexOf("\t");
                    if (i <= 0) continue;
                    out.push({ id: l.slice(0, i), text: l.slice(i + 1) });
                    if (out.length >= cfg.clipMax) break;
                }
                root.clipItems = out;
            }
        }
        onExited: code => root.clipOk = code === 0
    }
    function clipResults(raw) {
        const q = raw.toLowerCase(), out = [];
        for (const c of clipItems) {
            if (q !== "" && c.text.toLowerCase().indexOf(q) < 0) continue;
            const img = c.text.startsWith("[[ binary data");
            out.push({
                kind: "clip", glyph: img ? "\uf03e" : "\uf0ea", payload: c.id, sub: "",
                title: img ? "Image  \u00b7  " + c.text.replace(/^\[\[ binary data\s*/, "").replace(/\s*\]\]$/, "")
                           : c.text.replace(/\s+/g, " ").trim().slice(0, 200)
            });
        }
        return out;
    }

    property real curAlpha: -1
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/state/hub.json"; printErrors: false
        watchChanges: true; onFileChanged: reload()
        onLoaded: {
            try { const a = JSON.parse(text()).bgAlpha; if (typeof a === "number") root.curAlpha = a; }
            catch (e) {}
        }
    }
    function opacityResults(raw) {
        const out = [], step = Math.max(1, cfg.opacityStep), min = Math.max(1, cfg.opacityMin);
        for (let v = 100; v >= min; v -= step) {
            if (raw !== "" && String(v).indexOf(raw.replace("%", "")) < 0) continue;
            const cur = curAlpha >= 0 && Math.abs(v / 100 - curAlpha) < 0.005;
            out.push({ kind: "opacity", title: v + "%", sub: cur ? "current" : "", current: cur, payload: v });
        }
        return out;
    }

    readonly property var results: {
        const raw = query.trim();
        return mode === "clipboard" ? clipResults(raw) : mode === "opacity" ? opacityResults(raw) : appResults(raw);
    }
    onResultsChanged: sel = 0

    // ------------------------------------------------------------------
    // Actions
    // ------------------------------------------------------------------
    function expand(p) { return p.startsWith("~") ? Quickshell.env("HOME") + p.slice(1) : p; }
    function activate(it) {
        if (!it) return;
        hide();
        switch (it.kind) {
        case "app": {
            const h = Object.assign({}, history);
            h[it.payload.id] = Date.now();
            history = h;
            histFile.setText(JSON.stringify(h));
            if (it.payload.runInTerminal) {
                // Terminal=true apps (btop, htop, ncdu...) need a terminal to run in
                Quickshell.execDetached(["sh", "-c",
                    'for t in "$TERMINAL" kitty foot alacritty ghostty konsole xterm; do '
                    + 'command -v "$t" >/dev/null 2>&1 && exec "$t" -e "$@"; done',
                    "sh"].concat(it.payload.command));
            } else {
                it.payload.execute();
            }
            break;
        }
        case "window": it.payload.activate(); break;
        case "run": Quickshell.execDetached(["sh", "-c", it.payload]); break;
        case "clip":
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", it.payload]);
            break;
        case "opacity": Quickshell.execDetached(["bash", expand(cfg.opacityScript), String(it.payload)]); break;
        }
    }
    function openSettings() { Quickshell.execDetached(["qs", "ipc", "call", "settings", "launcher"]); }
    function removeClip(it) {
        if (!it || it.kind !== "clip") return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete', "sh", it.payload]);
        clipItems = clipItems.filter(c => c.id !== it.payload);
    }
    function wipeClip() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        clipItems = [];
    }

    // ------------------------------------------------------------------
    // UI
    // ------------------------------------------------------------------
    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: Quickshell.screens.find(sc => sc.name === root.screenName) ?? Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            mask: Region { item: win.dragging ? win.contentItem : card }

            property bool dragging: false
            property real dragPx: 0
            property real dragPy: 0
            property real dragSx: 0
            property real dragSy: 0
            function dragBegin(item, mx, my) {
                const p = item.mapToItem(win.contentItem, mx, my);
                dragPx = p.x; dragPy = p.y; dragSx = cfg.offX; dragSy = cfg.offY;
                dragging = true;
            }
            function dragMove(item, mx, my) {
                if (!dragging) return;
                const p = item.mapToItem(win.contentItem, mx, my);
                cfg.offX = Math.round(dragSx + p.x - dragPx);
                cfg.offY = Math.round(dragSy + p.y - dragPy);
            }
            function dragEnd() {
                if (!dragging) return;
                dragging = false;
                if (cfg.offX === dragSx && cfg.offY === dragSy) return;
                cfg.offX = Math.round(card.x - card.baseX);
                cfg.offY = Math.round(card.y - card.baseY);
                cfgFile.writeAdapter();
            }
            function dragReset() {
                dragging = false; cfg.offX = 0; cfg.offY = 0; cfgFile.writeAdapter();
            }

            Rectangle {
                id: card
                readonly property int pad: root.s(10)
                readonly property int gap: root.s(6)
                readonly property int maxRows: Math.max(cfg.lines, cfg.typingLines)
                // tallest the card can get, counting only the parts that are actually shown
                readonly property real fullH: pad * 2 + root.s(cfg.inputH)
                    + (cfg.showTabs ? root.s(12) + root.s(24) : 0)
                    + (maxRows > 0 ? root.s(12) + maxRows * root.s(cfg.itemH) + (maxRows - 1) * gap : 0)
                readonly property real baseX: (win.width - width) / 2
                readonly property real baseY: (win.height - fullH) / 2
                x: Math.max(0, Math.min(win.width - width, baseX + cfg.offX))
                y: Math.max(0, Math.min(win.height - height, baseY + cfg.offY))
                property real t: cfg.animate ? 0 : 1
                Behavior on t { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutQuad } }
                Component.onCompleted: { t = 1; input.forceActiveFocus(); }
                opacity: t
                width: root.s(cfg.width)
                height: col.implicitHeight + pad * 2
                radius: root.s(cfg.radius)
                color: cfg.syncOpacity ? Qt.alpha(Theme.bg, Theme.bgAlpha) : Theme.bg
                border.width: cfg.borderWidth; border.color: Theme.border

                // drag from the card's padding and gaps; double-click resets to center
                MouseArea {
                    anchors.fill: parent; enabled: cfg.dragEnabled
                    acceptedButtons: Qt.LeftButton
                    cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    onPressed: mouse => win.dragBegin(this, mouse.x, mouse.y)
                    onPositionChanged: mouse => win.dragMove(this, mouse.x, mouse.y)
                    onReleased: win.dragEnd()
                    onCanceled: win.dragEnd()
                    onDoubleClicked: win.dragReset()
                }
                ColumnLayout {
                    id: col
                    x: card.pad; y: card.pad; width: card.width - card.pad * 2
                    spacing: root.s(12)

                    // ---- input bar ----
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: root.s(cfg.inputH)
                        radius: root.s(cfg.radius); color: Theme.alpha(Theme.accent, cfg.inputAlpha)
                        border.width: 1; border.color: "transparent"
                        MouseArea {
                            id: inputDrag
                            anchors.fill: parent; z: 10
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.IBeamCursor
                            property real downX: 0
                            property real downY: 0
                            property bool moved: false
                            onPressed: mouse => {
                                moved = false;
                                if (mouse.button !== Qt.LeftButton || !cfg.dragEnabled) return;
                                downX = mouse.x; downY = mouse.y;
                                win.dragBegin(inputDrag, mouse.x, mouse.y);
                            }
                            onPositionChanged: mouse => {
                                if (!win.dragging) return;
                                if (Math.abs(mouse.x - downX) + Math.abs(mouse.y - downY) > 4) moved = true;
                                if (moved) win.dragMove(inputDrag, mouse.x, mouse.y);
                            }
                            onReleased: mouse => {
                                win.dragEnd();
                                if (!moved && mouse.button === Qt.LeftButton) {
                                    input.forceActiveFocus();
                                    input.cursorPosition = input.positionAt(inputDrag.mapToItem(input, mouse.x, mouse.y).x);
                                }
                            }
                            onCanceled: win.dragEnd()
                            onClicked: mouse => { if (mouse.button === Qt.RightButton) root.openSettings(); }
                        }
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: root.s(15); anchors.rightMargin: root.s(15)
                            spacing: root.s(12)
                            Text {
                                text: root.modeGlyphs[root.mode]; color: Theme.accent; opacity: cfg.iconAlpha
                                font.family: Theme.iconFont; font.pixelSize: root.s(14)
                                Layout.alignment: Qt.AlignVCenter
                            }
                            Item {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                TextInput {
                                    id: input
                                    anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter
                                    horizontalAlignment: cfg.centerInput ? TextInput.AlignHCenter : TextInput.AlignLeft
                                    color: Theme.accent; selectionColor: Theme.accent; selectedTextColor: Theme.bg
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                    clip: true; focus: true
                                    onTextChanged: root.query = text
                                    Keys.onPressed: e => {
                                        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
                                        const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
                                        e.accepted = true;
                                        if (e.key === Qt.Key_Escape) root.hide();
                                        else if (e.key === Qt.Key_Down || (ctrl && (e.key === Qt.Key_J || e.key === Qt.Key_N))) root.move(root.cols);
                                        else if (e.key === Qt.Key_Up || (ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_P))) root.move(-root.cols);
                                        else if (e.key === Qt.Key_Right && root.cols > 1) root.move(1);
                                        else if (e.key === Qt.Key_Left && root.cols > 1) root.move(-1);
                                        else if (ctrl && e.key === Qt.Key_L) root.move(1);
                                        else if (ctrl && e.key === Qt.Key_H) root.move(-1);
                                        else if (e.key === Qt.Key_PageDown) root.move(Math.max(1, root.visibleRows) * root.cols);
                                        else if (e.key === Qt.Key_PageUp) root.move(-Math.max(1, root.visibleRows) * root.cols);
                                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.activate(root.results[root.sel]);
                                        else if (e.key === Qt.Key_Tab) root.cycleMode(1);
                                        else if (e.key === Qt.Key_Backtab) root.cycleMode(-1);
                                        else if (e.key === Qt.Key_Delete && root.mode === "clipboard")
                                            shift && ctrl ? root.wipeClip() : root.removeClip(root.results[root.sel]);
                                        else e.accepted = false;
                                    }
                                }
                                Text {
                                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: cfg.centerInput ? Text.AlignHCenter : Text.AlignLeft
                                    visible: input.text === "" && cfg.placeholder !== ""
                                    text: cfg.placeholder; color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                }
                                Connections {
                                    target: root
                                    function onQueryChanged() { if (input.text !== root.query) input.text = root.query; }
                                }
                            }
                        }
                    }

                    // ---- mode tabs (optional) ----
                    RowLayout {
                        Layout.fillWidth: true; visible: cfg.showTabs; spacing: card.gap
                        Repeater {
                            model: root.modes
                            delegate: Rectangle {
                                id: tab
                                required property string modelData
                                readonly property bool cur: modelData === root.mode
                                Layout.fillWidth: true; Layout.preferredHeight: root.s(24)
                                radius: root.s(cfg.radius); color: cur ? Theme.alpha(Theme.accent, 0.10) : "transparent"
                                border.width: 1; border.color: cur || tabMa.containsMouse ? Theme.accent : Theme.border
                                Text {
                                    anchors.centerIn: parent; text: root.modeLabels[tab.modelData]
                                    color: tab.cur ? Theme.accent : Theme.text
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(11)
                                    font.bold: true; font.letterSpacing: 1
                                }
                                MouseArea {
                                    id: tabMa; anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.setMode(tab.modelData); input.forceActiveFocus(); }
                                }
                            }
                        }
                    }

                    // ---- results ----
                    GridView {
                        id: list
                        Layout.fillWidth: true
                        visible: root.visibleRows > 0
                        Layout.rightMargin: -card.gap
                        cellWidth: Math.floor(width / root.cols)
                        cellHeight: root.s(cfg.itemH) + card.gap
                        Layout.preferredHeight: root.visibleRows * cellHeight - card.gap
                        Behavior on Layout.preferredHeight {
                            enabled: cfg.animate
                            NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutQuad }
                        }
                        model: root.results; clip: true
                        boundsBehavior: Flickable.StopAtBounds; highlightMoveDuration: 0; reuseItems: true
                        Connections {
                            target: root
                            function onSelChanged() { list.positionViewAtIndex(root.sel, GridView.Contain); }
                        }
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.sel
                            readonly property bool iconKind: modelData.kind === "app" || modelData.kind === "window"
                            width: list.cellWidth - card.gap; height: root.s(cfg.itemH)
                            radius: root.s(cfg.radius)
                            color: selected ? Theme.alpha(Theme.accent, 0.10) : "transparent"
                            border.width: selected ? 1 : 0; border.color: Theme.alpha(Theme.accent, 0.5)
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: root.s(14); anchors.rightMargin: root.s(14)
                                spacing: root.s(14)
                                Item {
                                    visible: cfg.showIcons && (row.iconKind || row.modelData.glyph !== undefined)
                                    opacity: cfg.iconAlpha
                                    Layout.preferredWidth: root.s(cfg.iconSize); Layout.preferredHeight: root.s(cfg.iconSize)
                                    Layout.alignment: Qt.AlignVCenter
                                    Image {
                                        id: iconImg
                                        anchors.fill: parent; visible: row.iconKind && cfg.iconColor !== "accent"
                                        asynchronous: true; cache: true; smooth: true; fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(root.s(cfg.iconSize), root.s(cfg.iconSize))
                                        source: row.iconKind ? row.modelData.iconSrc : ""
                                    }
                                    MultiEffect {
                                        anchors.fill: parent; source: iconImg
                                        visible: row.iconKind && cfg.iconColor === "accent"
                                        colorization: 1.0
                                        colorizationColor: IconTune.color("tasks", row.selected ? "taskActive" : "normal")
                                        opacity: row.selected ? 1 : 0.5
                                    }
                                    Text {
                                        anchors.centerIn: parent; visible: !row.iconKind
                                        text: row.modelData.glyph ?? ""; color: row.selected ? Theme.accent : Theme.textDim
                                        font.family: Theme.iconFont; font.pixelSize: root.s(cfg.iconSize * 0.6)
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
                                    text: row.modelData.title; elide: Text.ElideRight
                                    color: row.selected || row.modelData.current ? Theme.accent : Theme.text
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(13)
                                    font.bold: row.modelData.current === true
                                }
                                Text {
                                    visible: (row.modelData.sub ?? "") !== ""
                                    text: row.modelData.sub; color: Theme.textDim
                                    Layout.maximumWidth: parent.width * 0.4; elide: Text.ElideRight
                                    font.family: Theme.fontFamily; font.pixelSize: root.s(11)
                                }
                            }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onEntered: if (cfg.hoverSelect) root.sel = row.index
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (row.modelData.kind === "clip") root.removeClip(row.modelData);
                                        else root.openSettings();
                                    }
                                    else root.activate(row.modelData);
                                }
                            }
                        }
                        Text {
                            anchors.centerIn: parent; visible: root.results.length === 0
                            color: Theme.textDim; font.family: Theme.fontFamily; font.pixelSize: root.s(12)
                            text: root.mode === "clipboard"
                                  ? (root.clipOk ? "Clipboard history is empty" : "cliphist not found")
                                  : root.mode === "opacity" ? "No matching value" : "No results"
                        }
                    }
                }
            }
        }
    }
}
