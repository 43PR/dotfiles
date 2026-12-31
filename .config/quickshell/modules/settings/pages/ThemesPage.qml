import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell.Io
import Quickshell

Item {
    id: page
    property real marginLeft: 0
    property real marginRight: 10
    readonly property int sideMargin: 20
    property real marginTop: 0
    property real marginBottom: 0
    property real sectionSpacing: 6
    property real buttonHeight: 26      // height of every toggle / action button

    // ── Color picker hook ─────────────────────────────────────────────
    // Option A: connect your own picker to this signal and call
    //           page.setColor(key, "#rrggbb") when the user confirms.
    signal colorPickRequested(string key, string current)

    // Handled by the settings shell: hands keyboard focus back to the window
    // so Esc (close) and Tab (next page) keep working after text fields.
    signal searchFocusReleased()

    // Option B: a CLI picker that prints the chosen color to stdout,
    //           e.g. ["hyprpicker"]  (leave empty to use only Option A).
    property var pickerCommand: []

    // ── Editor state ──────────────────────────────────────────────────
    property bool editing: false
    property string editId: ""
    property string editText: ""        // original toml text (comments preserved on save)
    property bool editOverride: false
    property string loadError: ""
    property string pickingKey: ""
    property int palRev: 0              // bumps when preview palettes change
    property var palOverrides: ({})     // preset id -> palette array, built from saved toml
    property bool hexTabbing: false     // true while focus is moving between hex fields

    // ── New-theme (duplicate) state ───────────────────────────────────
    property bool naming: false         // true while the name prompt is open
    property string createMsg: ""       // error / status line under the prompt

    // ── Delete state ──────────────────────────────────────────────────
    property bool confirmDelete: false  // true after the first click on DELETE
    // Only user-created themes can be deleted (never "default" or a built-in preset)
    readonly property bool editIsCustom: page.editId !== ""
                                         && page.editId !== "default"
                                         && page.palettes[page.editId] === undefined

    // ── Profiles (saved wallpaper + theme) ────────────────────────────
    // ADJUST: path to the wallpaper picker's commands.sh
    property string wallpaperScript: Quickshell.env("HOME") + "/.config/quickshell/modules/wallpapers/commands.sh"
    readonly property string profilesDir: Quickshell.env("HOME") + "/.config/43pr/profiles"
    // Shell state folder, and the files in it that every profile snapshots.
    // Add / remove names here to change what a profile stores.
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"
    // ADJUST: the wallpaper picker's settings file (same folder as its commands.sh)
    readonly property string pickerSettingsFile: Quickshell.env("HOME") + "/.config/quickshell/modules/wallpapers/settings.json"
    // Palette theme.py generated from the wallpaper (copied into a profile saved with color generation on)
    readonly property string paletteFile: Quickshell.env("HOME") + "/.cache/43pr/palette.json"
    // What a profile can save: [key, button label, state files]. All on by default.
    readonly property var profileGroups: [
        ["wallpaper", "WALLPAPER / THEME", []],                       // no state file: handled separately
        ["look",    "LOOK / HUB", ["look.lua", "performance.json", "hub.json"]],   
        ["bar",     "BAR",       ["bar-state.json"]],
        ["side",    "SIDE PANEL", ["sidepanel-state.json"]],
        ["picker",  "WALLPAPER PICKER", []],                          // picker's settings.json: handled separately
        ["widgets", "WIDGETS",   ["mediaosd-state.json", "clockosd-state.json", "dateosd-state.json", "weatherosd-state.json", "visualizerosd-state.json", "lyricsosd-state.json", "widgets-quick-state.json"]],
        ["power",   "POWER MENU", ["powermenu-state.json"]],
        ["launcher", "LAUNCHER", ["launcher-state.json"]]
    ]
    property var saveOff: ({})              // key -> true when that group is switched off
    function groupOn(key) { return page.saveOff[key] !== true }
    function toggleGroup(key) {
        var o = Object.assign({}, page.saveOff)
        if (o[key] === true) delete o[key]; else o[key] = true
        page.saveOff = o
    }
    function selectedStateFiles() {
        var files = []
        for (var i = 0; i < page.profileGroups.length; i++)
            if (page.groupOn(page.profileGroups[i][0]))
                files = files.concat(page.profileGroups[i][2])
        return files
    }
    property string currentWallpaper: ""    // read from ~/.cache/43pr/last-wallpaper
    property bool namingProfile: false      // true while the profile name prompt is open
    property string profileMsg: ""          // error / status line under the prompt

    ListModel { id: colorModel }        // roles: key, value, grp
    ListModel { id: customModel }       // roles: tid  (user-created themes found on disk)
    ListModel { id: profileModel }      // roles: pid, wallpaper, preset

    // Order: bg, surface, fg, muted, accent, accent2
    readonly property var palettes: ({
        // Fixed preview for the DEFAULT button. Edit to match your default theme.
        "default":          ["#000000", "#0d0d0d", "#ffffff", "#8b93a7", "#ffffff", '#e1e1e1'],
        "catppuccin-mocha": ["#1e1e2e", "#313244", "#cdd6f4", "#6c7086", "#cba6f7", "#89b4fa"],
        "one-dark":         ["#282c34", "#353b45", "#abb2bf", "#5c6370", "#61afef", "#c678dd"],
        "tokyo-night":      ["#1a1b26", "#24283b", "#c0caf5", "#565f89", "#7aa2f7", "#bb9af7"],
        "nord":             ["#2e3440", "#3b4252", "#d8dee9", "#616e88", "#88c0d0", "#81a1c1"],
        "arctic":           ["#292E35", "#323943", "#E0E8F0", "#879FB4", "#7198B8", "#8CAFC8"],
        "everforest-dark":  ["#2d353b", "#343f44", "#d3c6aa", "#859289", "#a7c080", "#7fbbb3"],
        "kanagawa":         ["#1f1f28", "#2a2a37", "#dcd7ba", "#727169", "#7e9cd8", "#957fb8"],
        "graphite":         ["#1c1c1e", "#2c2c2e", "#e5e5e7", "#6e6e73", "#8e8e93", "#aeaeb2"],
        "slate":            ["#2B3438", "#354145", "#E0E7E9", "#879CA1", "#829599", "#7FA8AD"],
        "matrix":           ["#000d00", "#001a00", "#00ff41", "#008f11", "#00ff41", "#39ff14"],
        "dracula":          ["#282a36", "#44475a", "#f8f8f2", "#6272a4", "#bd93f9", "#ff79c6"],
        "rose-pine":        ["#191724", "#1f1d2e", "#e0def4", "#6e6a86", "#ebbcba", "#c4a7e7"],
        "light-gray":       ["#e5e7eb", "#d1d5db", "#1f2937", "#6b7280", "#374151", '#9bb1df'],
        "metal":            ['#23272c', "#3a4046", "#cfd4d9", "#7b848c", "#9fb0bf", "#c0c8d0"],
        "silver":           ['#C8CCD2', "#c4c8cc", "#23272b", "#6b7279", "#4b5563", "#7b8794"],
        "beige":            ["#f1e9d8", "#e4d9c1", "#3b3228", "#8a7d6a", "#a0522d", "#b08968"],
        "moss":             ["#1c2418", "#2a3524", "#d4e0c8", "#7a8c6a", "#8fbf6a", "#c4d86a"],
        "gold":             ["#1a1608", "#2a2410", "#f5e6b8", "#8c7a3c", "#ffc832", "#e6a817"],
        "red":              ["#1a0b0b", "#2a1212", "#f5d6d6", "#8c4a4a", "#ff3b3b", "#ff7a59"],
        "cyan":             ["#0e1a1f", "#16282f", "#d6eef2", "#6a8f99", "#22d3ee", "#67e8f9"],
        "gruvbox-dark":     ["#282828", "#3c3836", "#ebdbb2", "#928374", "#fabd2f", "#fe8019"],
        "solarized-dark":   ["#002b36", "#073642", "#93a1a1", "#586e75", "#268bd2", "#2aa198"],
        "monokai":          ["#272822", "#3e3d32", "#f8f8f2", "#75715e", "#a6e22e", "#f92672"],
        "catppuccin-latte": ["#e6e9ef", "#ccd0da", "#4c4f69", "#8c8fa1", "#8839ef", "#1e66f5"],
        "solarized-light":  ["#fdf6e3", "#eee8d5", "#073642", "#657b83", "#268bd2", "#2aa198"],
        "gruvbox-light":    ["#fbf1c7", "#ebdbb2", "#3c3836", "#7c6f64", "#b57614", "#af3a03"]
    })
    function pal(id) {
        var rev = page.palRev
        var c = palOverrides[id] || palettes[id] || palettes["default"]
        if (!c || c.length < 6) c = palettes["default"]
        return { bg: c[0], surface: c[1], fg: c[2], muted: c[3], accent: c[4], accent2: c[5] }
    }

    function runTheme(themeCommand) {
        console.log("Running theme:", themeCommand)

        Quickshell.execDetached([
            "/bin/sh",
            "-c",
            "python3 \"$HOME/.config/43pr/bin/theme.py\" " + themeCommand
        ])

        // Re-read state.json shortly after, so the buttons reflect the new
        // colorgen / appearance (presets can change the appearance too).
        reloadTimer.restart()
    }

    property bool colorGen: true
    property bool darkMode: true
    property string activeId: "default"   // last applied preset
    property string stateMode: ""         // "wallpaper" (generated colors) or "preset", from state.json
    readonly property bool usingGenerated: page.stateMode === "wallpaper"
    // what the COLOR GENERATION button shows: on only while generated colors are really in use
    readonly property bool colorGenActive: page.colorGen && page.stateMode !== "preset"

    FileView {
        id: stateView
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
              + "/43pr/state.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            page.colorGen = stateAdapter.colorgen
            page.darkMode = stateAdapter.mode_appearance !== "light"
            page.stateMode = stateAdapter.mode
            // Optional: if theme.py writes a "preset" key, pick it up.
            if (stateAdapter.preset !== "")
                page.activeId = stateAdapter.preset
        }
        adapter: JsonAdapter {
            id: stateAdapter
            property bool colorgen: true
            property string mode_appearance: "dark"
            property string mode: ""
            property string preset: ""
        }
    }

    // Current wallpaper path, written by commands.sh on every wallpaper change
    FileView {
        id: lastWallpaperView
        path: Quickshell.env("HOME") + "/.cache/43pr/last-wallpaper"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: page.currentWallpaper = text().trim()
    }

    Timer {
        id: reloadTimer
        interval: 700
        onTriggered: {
            stateView.reload()
            lastWallpaperView.reload()
        }
    }

    function setColorGen(on) {
        page.colorGen = on
        if (on) page.stateMode = "wallpaper"    // optimistic; state.json reload corrects it
        runTheme("colorgen " + (on ? "on" : "off"))
    }

    function toggleMode() {
        page.darkMode = !page.darkMode      // optimistic; state.json reload corrects it
        runTheme("toggle")
    }

    // ── Theme file editing ────────────────────────────────────────────
    readonly property string themesDir: Quickshell.env("HOME") + "/.config/43pr/themes"

    function themePath(id) {
        return page.themesDir + "/" + id + ".toml"
    }

    function groupOf(key) {
        if (key.indexOf("term") === 0) return "TERMINAL"
        if (key.indexOf("gtk_") === 0) return "GTK APPS"
        if (key.indexOf("qs_") === 0) return "QUICKSHELL"
        if (key === "cursor" || key === "cursor_text" || key === "url"
                || key.indexOf("selection_") === 0) return "CURSOR / SELECTION"
        return "INTERFACE"
    }

    function isHex(s) {
        return /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(s)
    }

// Order of the groups in the edit view. Groups not listed go at the end.
readonly property var groupOrder: ["QUICKSHELL", "INTERFACE", "GTK APPS", "CURSOR / SELECTION", "TERMINAL"]

function parseTheme(text) {
    colorModel.clear()
    var sec = ""
    var buckets = {}          // group name -> [{key, value}, ...]
    var seen = []             // groups in file order, used for unlisted ones
    var lines = text.split("\n")
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i]
        var sm = line.match(/^\s*\[([^\]]+)\]/)
        if (sm) { sec = sm[1]; continue }

        if (sec === "") {
            var om = line.match(/^\s*override\s*=\s*(true|false)/)
            if (om) page.editOverride = (om[1] === "true")
            continue
        }
        if (sec !== "colors") continue

        var km = line.match(/^\s*([A-Za-z0-9_]+)\s*=\s*"(#[0-9a-fA-F]{6,8})"/)
        if (km) {
            var g = groupOf(km[1])
            if (buckets[g] === undefined) { buckets[g] = []; seen.push(g) }
            buckets[g].push({ key: km[1], value: km[2].toLowerCase() })
        }
    }

    // listed groups first (in groupOrder), then any others in file order
    var order = []
    for (var a = 0; a < page.groupOrder.length; a++)
        if (buckets[page.groupOrder[a]] !== undefined) order.push(page.groupOrder[a])
    for (var b = 0; b < seen.length; b++)
        if (order.indexOf(seen[b]) < 0) order.push(seen[b])

    for (var c = 0; c < order.length; c++) {
        var grp = order[c]
        // header entry so the group label spans the full width of the grid
        colorModel.append({ key: "", value: "#000000", grp: grp, hdr: true })
        for (var d = 0; d < buckets[grp].length; d++)
            colorModel.append({ key: buckets[grp][d].key, value: buckets[grp][d].value,
                                grp: grp, hdr: false })
    }
}

    // [colors] table of a toml text -> { key: "#rrggbb", ... }
    function colorsFromText(text) {
        var v = {}
        var sec = ""
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var sm = lines[i].match(/^\s*\[([^\]]+)\]/)
            if (sm) { sec = sm[1]; continue }
            if (sec !== "colors") continue
            var km = lines[i].match(/^\s*([A-Za-z0-9_]+)\s*=\s*"(#[0-9a-fA-F]{6,8})"/)
            if (km) v[km[1]] = km[2].toLowerCase()
        }
        return v
    }

    // Preview palette array from a { key: hex } map. base = fallback palette.
    function paletteFromValues(v, base) {
        if (!v.bg) return null
        return [v.bg, v.bg_track || base[1], v.fg || base[2], v.fg_faint || base[3],
                v.accent || base[4], v.qs_accent2 || v.highlight || base[5]]
    }

    function openEditor(id) {
        page.loadError = ""
        page.confirmDelete = false
        page.editId = id
        page.editing = true
        themeFile.path = ""
        themeFile.path = themePath(id)
        themeFile.reload()
        flick.contentY = 0
    }

    function closeEditor() {
        page.editing = false
        page.loadError = ""
        page.confirmDelete = false
        page.searchFocusReleased()
    }

    // ── Delete a custom theme (two-step: click, then confirm) ─────────
    function requestDelete() {
        if (!page.editIsCustom || deleter.running) return
        if (!page.confirmDelete) {
            page.confirmDelete = true
            confirmTimer.restart()
            return
        }
        confirmTimer.stop()
        page.confirmDelete = false
        deleter.delId = page.editId
        // $1 = file path (no shell interpolation of the name)
        deleter.command = [
            "/bin/sh", "-c",
            "rm -f -- \"$1\"",
            "sh", page.themePath(page.editId)
        ]
        deleter.running = true
    }

    // the confirmation expires if you don't click again
    Timer {
        id: confirmTimer
        interval: 3000
        onTriggered: page.confirmDelete = false
    }

    Process {
        id: deleter
        property string delId: ""
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                var o = page.palOverrides
                delete o[delId]
                page.palOverrides = o
                page.palRev++

                // if the deleted theme was the active one, fall back to the default theme
                if (page.activeId === delId) {
                    page.activeId = "default"
                    page.runTheme("default")
                }

                page.editing = false
                page.loadError = ""
                page.scanThemes()
                page.searchFocusReleased()
            } else {
                page.loadError = "Delete failed (exit code " + exitCode + ")."
            }
        }
    }

    function setColor(key, hex) {
        if (!isHex(hex)) return
        for (var i = 0; i < colorModel.count; i++) {
            if (colorModel.get(i).key === key) {
                colorModel.setProperty(i, "value", hex.toLowerCase())
                return
            }
        }
    }

    function pickColor(key, current) {
        page.pickingKey = key
        if (page.pickerCommand.length > 0) {
            picker.command = page.pickerCommand
            picker.running = true
        } else {
            page.colorPickRequested(key, current)
        }
    }

    // Tab / Shift+Tab between hex input fields (dir = +1 next, -1 previous).
    function focusHex(from, dir) {
        var n = colorRepeater.count
        if (n === 0) return
        var i = from
        var item = null
        for (var s = 0; s < n; s++) {               // skip group-header entries
            i = ((i + dir) % n + n) % n             // wraps around at both ends
            var cand = colorRepeater.itemAt(i)
            if (cand && !cand.hdr) { item = cand; break }
        }
        if (!item) return

        // forceActiveFocus makes the old field emit editingFinished, which would
        // normally hand focus back to the window. The flag suppresses that.
        page.hexTabbing = true
        item.hexField.forceActiveFocus()
        item.hexField.selectAll()
        page.hexTabbing = false

        // scroll the focused row into view
        var y = item.mapToItem(flick.contentItem, 0, 0).y
        if (y < flick.contentY)
            flick.contentY = y
        else if (y + item.height > flick.contentY + flick.height)
            flick.contentY = Math.min(y + item.height - flick.height,
                                      flick.contentHeight - flick.height)
    }

    Process {
        id: picker
        stdout: StdioCollector {
            onStreamFinished: {
                var out = text.trim()
                if (page.isHex(out)) page.setColor(page.pickingKey, out)
            }
        }
    }

    function buildText() {
        var vals = {}
        for (var i = 0; i < colorModel.count; i++) {
            var e = colorModel.get(i)
            vals[e.key] = e.value
        }
        var sec = ""
        var lines = page.editText.split("\n")
        for (var j = 0; j < lines.length; j++) {
            var line = lines[j]
            var sm = line.match(/^\s*\[([^\]]+)\]/)
            if (sm) { sec = sm[1]; continue }

            if (sec === "") {
                lines[j] = line.replace(/^(\s*override\s*=\s*)(true|false)/,
                                        "$1" + (page.editOverride ? "true" : "false"))
            } else if (sec === "colors") {
                var km = line.match(/^(\s*)([A-Za-z0-9_]+)(\s*=\s*)"#[0-9a-fA-F]{6,8}"(.*)$/)
                if (km && vals[km[2]] !== undefined)
                    lines[j] = km[1] + km[2] + km[3] + "\"" + vals[km[2]] + "\"" + km[4]
            }
        }
        return lines.join("\n")
    }

    function updatePreview(id) {
        var v = {}
        for (var i = 0; i < colorModel.count; i++) {
            var e = colorModel.get(i)
            v[e.key] = e.value
        }
        var arr = paletteFromValues(v, page.palettes[id] || page.palettes["default"])
        if (!arr) return
        var o = page.palOverrides
        o[id] = arr
        page.palOverrides = o
        page.palRev++
    }

    function saveAndApply() {
        themeFile.setText(buildText())
        updatePreview(page.editId)
        applyTimer.restart()
    }

    Timer {
        id: applyTimer
        interval: 250
        onTriggered: {
            page.activeId = page.editId
            // the monochrome theme is applied with the bare "default" command
            page.runTheme(page.editId === "default" ? "default" : "preset " + page.editId)
            page.editing = false
            page.searchFocusReleased()
        }
    }

    FileView {
        id: themeFile
        path: ""
        onLoaded: {
            page.editText = themeFile.text()
            page.parseTheme(page.editText)
            if (colorModel.count === 0)
                page.loadError = "No [colors] entries found in this theme file."
        }
        onLoadFailed: page.loadError = "Could not read " + page.themePath(page.editId)
    }

    // ── Custom themes: duplicate the active theme under a new name ────
    function themeLabel(id) {
        return id === "default" ? "MONOCHROME" : id.replace(/[-_]+/g, " ").toUpperCase()
    }

    function openNaming() {
        page.createMsg = ""
        page.naming = true
        nameInput.text = ""
        nameInput.forceActiveFocus()
    }

    function closeNaming() {
        page.naming = false
        page.createMsg = ""
        page.searchFocusReleased()
    }

    function createTheme(rawName) {
        if (copier.running) return
        var id = rawName.trim().toLowerCase()
                        .replace(/[^a-z0-9_-]+/g, "-")
                        .replace(/^-+|-+$/g, "")
        if (id === "") {
            page.createMsg = "Enter a name (letters, numbers, - and _)."
            return
        }
        if (id === "default" || page.palettes[id] !== undefined) {
            page.createMsg = "\"" + id + "\" is a built-in theme name. Pick another."
            return
        }
        copier.newId = id
        if (page.usingGenerated) {
            // $1 = new name, $2 = destination toml, $3 = generated palette json
            copier.command = [
                "/bin/sh", "-c",
                "[ -e \"$2\" ] && exit 2; [ -f \"$3\" ] || exit 3; "
                + "python3 \"$HOME/.config/43pr/bin/theme.py\" new \"$1\" current",
                "sh", id, page.themePath(id), page.paletteFile
            ]
        } else {
            // $1 = source, $2 = destination (no shell interpolation of the name)
            copier.command = [
                "/bin/sh", "-c",
                "[ -f \"$1\" ] || exit 3; [ -e \"$2\" ] && exit 2; cp -- \"$1\" \"$2\"",
                "sh", page.themePath(page.activeId), page.themePath(id)
            ]
        }
        copier.running = true
    }

    Process {
        id: copier
        property string newId: ""
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                page.createMsg = ""
                page.naming = false
                page.scanThemes()
                page.searchFocusReleased()
            } else if (exitCode === 2) {
                page.createMsg = "A theme named \"" + newId + "\" already exists."
            } else if (exitCode === 3) {
                page.createMsg = page.usingGenerated
                    ? "No generated palette found at " + page.paletteFile + "."
                    : "No toml file found for \"" + page.activeId + "\" to copy."
            } else {
                page.createMsg = "Copy failed (exit code " + exitCode + ")."
            }
        }
    }

    // One shell call lists every *.toml in the themes dir and prints each as
    //   @@<id>\n<file contents>
    // so custom themes get their own buttons AND their real preview colors.
    function scanThemes() {
        if (scanner.running) return
        scanner.running = true
    }

    function parseScan(text) {
        var parts = text.split("@@")
        var o = page.palOverrides
        customModel.clear()
        for (var i = 1; i < parts.length; i++) {
            var nl = parts[i].indexOf("\n")
            if (nl < 0) continue
            var id = parts[i].substring(0, nl).trim()
            if (id === "" || id === "default" || page.palettes[id] !== undefined)
                continue
            var arr = paletteFromValues(colorsFromText(parts[i].substring(nl + 1)),
                                        page.palettes["default"])
            if (arr) o[id] = arr
            customModel.append({ tid: id })
        }
        page.palOverrides = o
        page.palRev++
        page.rebuildThemes()
    }

    Process {
        id: scanner
        command: [
            "/bin/sh", "-c",
            "for f in \"$1\"/*.toml; do [ -f \"$f\" ] || continue; "
            + "printf '@@%s\\n' \"$(basename \"$f\" .toml)\"; cat \"$f\"; printf '\\n'; done",
            "sh", page.themesDir
        ]
        stdout: StdioCollector {
            onStreamFinished: page.parseScan(text)
        }
    }

    // ── Theme buttons: built-in list + custom themes, user-orderable ──
    ListModel { id: themeModel }        // roles: label, command
    property bool themeDragging: false
    property var themeOrder: []         // saved order (list of commands)
    readonly property string themeOrderPath: Quickshell.env("HOME") + "/.config/43pr/theme-order.json"
    readonly property var builtinThemes: [
        ["MONOCHROME", "default"], ["SLATE", "preset slate"], ["GRAPHITE", "preset graphite"],
        ["NORD", "preset nord"], ["ARCTIC", "preset arctic"], ["METAL", "preset metal"],
        ["CATPPUCCIN MOCHA", "preset catppuccin-mocha"], ["TOKYO NIGHT", "preset tokyo-night"],
        ["KANAGAWA", "preset kanagawa"], ["ONE DARK", "preset one-dark"], ["DRACULA", "preset dracula"],
        ["ROSE PINE", "preset rose-pine"], ["EVERFOREST DARK", "preset everforest-dark"],
        ["MOSS", "preset moss"], ["GOLD", "preset gold"], ["CYAN", "preset cyan"],
        ["MATRIX", "preset matrix"], ["RED", "preset red"], ["GRUVBOX DARK", "preset gruvbox-dark"],
        ["SOLARIZED DARK", "preset solarized-dark"], ["MONOKAI", "preset monokai"],
        ["SILVER", "preset silver"], ["LIGHT GRAY", "preset light-gray"], ["BEIGE", "preset beige"],
        ["CATPPUCCIN LATTE", "preset catppuccin-latte"], ["SOLARIZED LIGHT", "preset solarized-light"],
        ["GRUVBOX LIGHT", "preset gruvbox-light"]
    ]

    function rebuildThemes() {
        if (page.themeDragging) return
        var all = []
        for (var i = 0; i < page.builtinThemes.length; i++)
            all.push({ label: page.builtinThemes[i][0], command: page.builtinThemes[i][1] })
        for (var j = 0; j < customModel.count; j++) {
            var tid = customModel.get(j).tid
            all.push({ label: page.themeLabel(tid), command: "preset " + tid })
        }
        var ordered = []
        var order = page.themeOrder
        for (var k = 0; k < order.length; k++)
            for (var m = 0; m < all.length; m++)
                if (all[m].command === order[k]) { ordered.push(all[m]); all.splice(m, 1); break }
        ordered = ordered.concat(all)       // new / unsaved themes go at the end
        themeModel.clear()
        for (var n = 0; n < ordered.length; n++) themeModel.append(ordered[n])
    }

    function saveThemeOrder() {
        var list = []
        for (var i = 0; i < themeModel.count; i++) list.push(themeModel.get(i).command)
        page.themeOrder = list
        themeOrderFile.setText(JSON.stringify(list))
    }

    FileView {
        id: themeOrderFile
        path: page.themeOrderPath
        printErrors: false
        onLoaded: {
            try {
                var o = JSON.parse(text())
                if (Array.isArray(o)) page.themeOrder = o
            } catch (e) {}
            page.rebuildThemes()
        }
        onLoadFailed: page.rebuildThemes()
    }

    // ── Profiles: save / apply / delete (wallpaper + theme) ───────────
    // Each profile is ~/.config/43pr/profiles/<name>.json:
    //   { "wallpaper": "/path/to/file", "preset": "<theme id>" }
    // Saved state files of a profile live next to it in <name>.d/
    function profilePath(id) {
        return page.profilesDir + "/" + id + ".json"
    }

    function profileFilesPath(id) {
        return page.profilesDir + "/" + id + ".d"
    }

    function openProfileNaming() {
        page.profileMsg = ""
        page.namingProfile = true
        profileNameInput.text = ""
        profileNameInput.forceActiveFocus()
    }

    function closeProfileNaming() {
        page.namingProfile = false
        page.profileMsg = ""
        page.searchFocusReleased()
    }

    function saveProfile(rawName) {
        if (profileSaver.running) return
        var id = rawName.trim().toLowerCase()
                        .replace(/[^a-z0-9_-]+/g, "-")
                        .replace(/^-+|-+$/g, "")
        if (id === "") {
            page.profileMsg = "Enter a name (letters, numbers, - and _)."
            return
        }
        var wpOn = page.groupOn("wallpaper")
        var themeOn = wpOn      // one button controls both wallpaper and theme/colors
        if (wpOn && page.currentWallpaper === "") {
            page.profileMsg = "No wallpaper recorded yet. Pick one with the wallpaper picker first."
            return
        }
        // Color generation on (and not sitting on a clicked preset): save the generated
        // palette itself instead of a theme name.
        var generated = themeOn && page.colorGen && page.stateMode !== "preset"
        var json = JSON.stringify({ wallpaper: wpOn ? page.currentWallpaper : "",
                                    preset: themeOn ? page.activeId : "",
                                    generated: generated })
        // $1 = profiles dir, $2 = json, $3 = json path, $4 = files dir, $5 = state dir,
        // $6 = generated palette file, $7 = "1" if the palette is saved,
        // $8... = state file names (no shell interpolation of the name)
        profileSaver.command = [
            "/bin/sh", "-c",
            "rm -rf -- \"$4\"; mkdir -p \"$1\" \"$4\" || exit 1; "
            + "printf '%s' \"$2\" > \"$3\" || exit 1; "
            + "if [ \"$7\" = 1 ]; then "
            + "mkdir -p \"$4/theme\" && cp -- \"$6\" \"$4/theme/palette.json\" || exit 4; fi; "
            + "if [ \"$9\" = 1 ] && [ -f \"$8\" ]; then "
            + "mkdir -p \"$4/picker\" && cp -- \"$8\" \"$4/picker/settings.json\"; fi; "
            + "src=\"$5\"; dst=\"$4\"; shift 9; "
            + "for f in \"$@\"; do [ -f \"$src/$f\" ] && cp -- \"$src/$f\" \"$dst/$f\"; done; "
            + "exit 0",
            "sh", page.profilesDir, json, page.profilePath(id),
            page.profileFilesPath(id), page.stateDir,
            page.paletteFile, generated ? "1" : "0",
            page.pickerSettingsFile, page.groupOn("picker") ? "1" : "0"
        ].concat(page.selectedStateFiles())
        profileSaver.running = true
    }

    function applyProfile(id, wallpaper, preset, generated) {
        // 1. wallpaper (the 4th arg "notheme" stops commands.sh from running theme.py)
        // 2. colors: the saved generated palette, or the saved theme preset
        // 3. copy the saved state files back, then reload Hyprland if look.lua came with them
        if (profileApplier.running) return
        profileApplier.command = [
            "/bin/sh", "-c",
            "mkdir -p \"$HOME/.cache/43pr\"; log=\"$HOME/.cache/43pr/profile-apply.log\"; "
            + "{ echo \"== apply $(date +%T): $4\"; "
            // 1. state files FIRST (fast, cannot be blocked by the wallpaper/theme steps).
            // atomic replace: copy to a temp name, then mv, so watchers get a clean event
            + "if [ -d \"$4\" ]; then "
            + "for f in \"$4\"/*; do [ -f \"$f\" ] || continue; b=$(basename \"$f\"); "
            + "cp -- \"$f\" \"$5/.$b.43pr-tmp\" && mv -f -- \"$5/.$b.43pr-tmp\" \"$5/$b\" && echo \"restored $b\"; done; "
            + "[ -f \"$4/picker/settings.json\" ] && cp -- \"$4/picker/settings.json\" \"$7\" && echo 'restored picker settings'; "
            + "qs ipc call theme reloadHub 2>&1 || echo 'ipc reloadHub failed (add it to Theme.qml)'; "
            + "[ -f \"$4/look.lua\" ] && hyprctl reload >/dev/null 2>&1; "
            + "else echo \"NO saved state files at $4 (re-save this profile)\"; fi; "
            // 2. wallpaper, 3. colors
            + "[ -n \"$2\" ] && bash \"$1\" \"$2\" outer 1 notheme; "
            + "if [ \"$6\" = 1 ] && [ -f \"$4/theme/palette.json\" ]; then "
            + "python3 \"$HOME/.config/43pr/bin/theme.py\" palette \"$4/theme/palette.json\" --wallpaper \"$2\"; "
            + "elif [ \"$3\" = default ]; then python3 \"$HOME/.config/43pr/bin/theme.py\" default; "
            + "elif [ -n \"$3\" ]; then python3 \"$HOME/.config/43pr/bin/theme.py\" preset \"$3\"; fi; "
            + "} 2>&1 | tee -a \"$log\"; exit 0",
            "sh", page.wallpaperScript, wallpaper, preset,
            page.profileFilesPath(id), page.stateDir, generated ? "1" : "0",
            page.pickerSettingsFile
        ]
        profileApplier.running = true
        if (generated) page.colorGen = true     // optimistic; state.json reload corrects it
        else if (preset !== "") page.activeId = preset
        if (wallpaper !== "") page.currentWallpaper = wallpaper
        reloadTimer.restart()
    }

    function deleteProfile(id) {
        profileDeleter.command = [
            "/bin/sh", "-c",
            "rm -f -- \"$1\"; rm -rf -- \"$2\"",
            "sh", page.profilePath(id), page.profileFilesPath(id)
        ]
        profileDeleter.running = true
    }

    function scanProfiles() {
        if (profileScanner.running) return
        profileScanner.running = true
    }

    property bool profileDragging: false
    property var profileOrder: []       // saved order (list of profile names)
    property var scannedProfiles: []    // profiles as found on disk
    // kept outside profilesDir, so the scanner doesn't read it as a profile
    readonly property string profileOrderPath: Quickshell.env("HOME") + "/.config/43pr/profile-order.json"

    function parseProfileScan(text) {
        var parts = text.split("@@")
        var found = []
        for (var i = 1; i < parts.length; i++) {
            var nl = parts[i].indexOf("\n")
            if (nl < 0) continue
            var id = parts[i].substring(0, nl).trim()
            try {
                var d = JSON.parse(parts[i].substring(nl + 1))
                found.push({ pid: id, wallpaper: d.wallpaper || "", preset: d.preset !== undefined ? d.preset : "default",
                             generated: d.generated === true })
            } catch (e) {
                console.warn("ThemesPage: bad profile", id, e)
            }
        }
        page.scannedProfiles = found
        page.rebuildProfiles()
    }

    function rebuildProfiles() {
        if (page.profileDragging) return
        var all = page.scannedProfiles.slice()
        var ordered = []
        var order = page.profileOrder
        for (var k = 0; k < order.length; k++)
            for (var m = 0; m < all.length; m++)
                if (all[m].pid === order[k]) { ordered.push(all[m]); all.splice(m, 1); break }
        ordered = ordered.concat(all)       // new / unsaved profiles go at the end
        profileModel.clear()
        for (var n = 0; n < ordered.length; n++) profileModel.append(ordered[n])
    }

    function saveProfileOrder() {
        var list = []
        for (var i = 0; i < profileModel.count; i++) list.push(profileModel.get(i).pid)
        page.profileOrder = list
        profileOrderFile.setText(JSON.stringify(list))
    }

    FileView {
        id: profileOrderFile
        path: page.profileOrderPath
        printErrors: false
        onLoaded: {
            try {
                var o = JSON.parse(text())
                if (Array.isArray(o)) page.profileOrder = o
            } catch (e) {}
            page.rebuildProfiles()
        }
    }

    Process {
        id: profileSaver
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                page.namingProfile = false
                page.profileMsg = ""
                page.scanProfiles()
                page.searchFocusReleased()
            } else if (exitCode === 4) {
                page.profileMsg = "No generated palette found at " + page.paletteFile + "."
            } else {
                page.profileMsg = "Save failed (exit code " + exitCode + ")."
            }
        }
    }

    // Runs the profile apply script. When it finishes, the shell is reloaded so every
    // component re-reads its restored state file, even ones that only read it at startup.
    // Set to false once all components watch their files live.
    property bool reloadShellAfterApply: false

    Process {
        id: profileApplier
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.log("[profile] apply:\n" + text.trim())
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("[profile] apply errors:\n" + text.trim())
        }
        onExited: (exitCode, exitStatus) => {
            if (page.reloadShellAfterApply)
                Quickshell.reload(false)
        }
    }

    Process {
        id: profileDeleter
        onExited: page.scanProfiles()
    }

    Process {
        id: profileScanner
        command: [
            "/bin/sh", "-c",
            "for f in \"$1\"/*.json; do [ -f \"$f\" ] || continue; "
            + "printf '@@%s\\n' \"$(basename \"$f\" .json)\"; cat \"$f\"; printf '\\n'; done",
            "sh", page.profilesDir
        ]
        stdout: StdioCollector {
            onStreamFinished: page.parseProfileScan(text)
        }
    }

    Component.onCompleted: {
        page.scanThemes()
        page.scanProfiles()
    }
    // ---- shared kit (SettingsKit.qml) ----
    SettingsKit.FoldState { id: foldState; file: "themes-page-ui.json" }
    // Settings.qml calls these on the page when you jump to a header from the search
    function isCollapsed(k) { return foldState.isCollapsed(k) }
    function toggleSection(k) { foldState.toggle(k) }

    component PageScroll: SettingsKit.PageScroll {
        marginLeft: page.marginLeft; marginTop: page.marginTop
        marginBottom: page.marginBottom; sideMargin: page.sideMargin
    }
    component Section: SettingsKit.Section { host: page }
    component Card: SettingsKit.Card {}
    component GroupLabel: SettingsKit.GroupLabel {}
    component Note: SettingsKit.Note {}
    component Divider: SettingsKit.Divider {}
    component ToggleButton: Rectangle {
        required property string label
        required property bool checked
        property string valueText: ""       // optional, shown as "LABEL: VALUE"
        signal toggled()

        width: parent.width
        height: page.buttonHeight
        radius: Theme.radius
        color: checked ? Theme.alpha(Theme.accent, 0.10)
                       : (hover.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: (checked || hover.containsMouse) ? Theme.accent : Theme.border

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        Text {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            text: (checked ? "● " : "○ ") + label + (valueText !== "" ? ": " + valueText : "")
            color: checked ? Theme.accent : Theme.textDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody
            font.bold: true
            font.letterSpacing: 1
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.toggled()
        }
    }

    // Plain action button (SAVE, CANCEL, EDIT ...)
    component ActionButton: Rectangle {
        required property string label
        property bool primary: false
        property real rightPad: 6           // extra room on the right (e.g. for a corner ×)
        signal clicked()

        height: page.buttonHeight
        radius: Theme.radius
        color: primary ? Theme.alpha(Theme.accent, ma.containsMouse ? 0.30 : 0.18)
                       : (ma.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: (primary || ma.containsMouse) ? Theme.accent : Theme.border

        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: parent.rightPad
            text: label
            color: (primary || ma.containsMouse) ? Theme.accent : Theme.textDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textSizeBody
            font.bold: true
            font.letterSpacing: 1
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    // Theme button: mini "window" painted in the preset's own colors,
    // palette swatches underneath, label, and an active marker.
    component ThemeButton: Rectangle {
        id: btn
        required property string label
        required property string command
        property string pid: command.indexOf("preset ") === 0 ? command.substring(7) : "default"

        readonly property var p: page.pal(pid)
        readonly property bool active: page.activeId === pid && !page.colorGenActive
        readonly property bool hovered: mouse.containsMouse

        width: parent && parent.columns
        ? (parent.width - (parent.columns - 1) * parent.spacing) / parent.columns
        : 0
        height: 78
        radius: Theme.radius
        color: hovered ? Theme.alpha(Theme.accent, 0.08) : "#00000000"
        border.width: active ? 2 : 1
        border.color: (active || hovered) ? Theme.accent : Theme.border

        scale: hovered ? 1.02 : 1.0
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        Column {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 5

            // mini window
            Rectangle {
                width: parent.width
                height: 34
                radius: 3
                color: btn.p.bg
                border.width: 1
                border.color: Theme.alpha(btn.p.muted, 0.5)

                // title bar
                Rectangle {
                    x: 0; y: 0
                    width: parent.width
                    height: 8
                    radius: 3
                    color: btn.p.surface
                }
                Row {
                    x: 4; y: 2
                    spacing: 2
                    Repeater {
                        model: 3
                        Rectangle { width: 4; height: 4; radius: 2; color: index === 0 ? btn.p.accent : btn.p.muted }
                    }
                }
                // fake text lines
                Rectangle { x: 6; y: 13; width: parent.width * 0.55; height: 3; radius: 1; color: btn.p.fg }
                Rectangle { x: 6; y: 19; width: parent.width * 0.35; height: 3; radius: 1; color: btn.p.muted }
                // fake accent button
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    width: parent.width * 0.28
                    height: 8
                    radius: 2
                    color: btn.p.accent
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.top: parent.top
                    anchors.topMargin: 13
                    width: 8; height: 8; radius: 4
                    color: btn.p.accent2
                }
            }

            // swatch strip
            Row {
                width: parent.width
                height: 6
                spacing: 2
                Repeater {
                    model: [btn.p.bg, btn.p.surface, btn.p.muted, btn.p.fg, btn.p.accent2, btn.p.accent]
                    Rectangle {
                        width: (parent.width - 5 * parent.spacing) / 6
                        height: 6
                        radius: 1
                        color: modelData
                        border.width: 1
                        border.color: Theme.alpha(Theme.textDim, 0.25)
                    }
                }
            }

            // label + active dot
            Item {
                width: parent.width
                height: 12

                Text {
                    anchors.left: parent.left
                    anchors.right: dot.left
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: btn.label
                    color: (btn.active || btn.hovered) ? Theme.accent : Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textSizeSmall
                    font.bold: true
                    font.letterSpacing: 1
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: dot
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6; height: 6; radius: 3
                    color: Theme.accent
                    visible: btn.active
                }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                page.activeId = btn.pid      // optimistic
                page.stateMode = "preset"    // generation is no longer in use
                page.runTheme(btn.command)
            }
        }
    }

    PageScroll {
        id: flick
        title: page.editing
               ? ("EDIT: " + (page.editId === "default" ? "MONOCHROME" : page.editId.toUpperCase()))
               : "THEMES"

        Column {
            width: parent.width
            spacing: 8

            // ───────────────────── BROWSE VIEW ─────────────────────
            Column {
                width: parent.width
                spacing: page.sectionSpacing
                visible: !page.editing
                Card {
                // Top row: 4 equal columns
                Grid {
                    id: topRow
                    width: parent.width
                    columns: 2
                    spacing: page.sectionSpacing
                    readonly property real cellW: (width - spacing) / 2
                    readonly property real quarterW: (width - 3 * spacing) / 4   // used by the name prompts below

                    ToggleButton {
                        width: topRow.cellW
                        label: "COLOR GENERATION"
                        checked: page.colorGenActive
                        onToggled: page.setColorGen(!page.colorGenActive)
                    }

                    ToggleButton {
                        width: topRow.cellW
                        label: "MODE"
                        checked: true
                        valueText: page.darkMode ? "DARK" : "LIGHT"
                        onToggled: page.toggleMode()
                    }

                    // Edit the currently active preset (the default theme has no toml)
                    ActionButton {
                        width: topRow.cellW
                        label: "CUSTOMIZE: " + page.themeLabel(page.activeId)
                        onClicked: page.openEditor(page.activeId)
                    }

                    // Duplicate the active theme's toml under a new name
                    ActionButton {
                        width: topRow.cellW
                        label: "NEW THEME"
                        primary: page.naming
                        onClicked: page.naming ? page.closeNaming() : page.openNaming()
                    }
                }

                // Name prompt for NEW THEME
                Column {
                    width: parent.width
                    spacing: 4
                    visible: page.naming

                    Text {
                        text: "NEW THEME NAME:"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeSmall
                        font.bold: true
                        font.letterSpacing: 2
                    }

                    Row {
                        id: nameRow
                        width: parent.width
                        spacing: page.sectionSpacing

                        Rectangle {
                            width: nameRow.width - 2 * (topRow.quarterW + nameRow.spacing)
                            height: page.buttonHeight
                            radius: Theme.radius
                            color: "#00000000"
                            border.width: 1
                            border.color: nameInput.activeFocus ? Theme.accent : Theme.border

                            TextInput {
                                id: nameInput
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.text
                                selectByMouse: true
                                maximumLength: 40
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody
                                onAccepted: page.createTheme(text)
                                onTextChanged: if (page.createMsg !== "") page.createMsg = ""

                                Keys.onEscapePressed: page.closeNaming()

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: nameInput.text === "" && !nameInput.preeditText
                                    text: "theme name"
                                    color: Theme.alpha(Theme.textDim, 0.5)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.textSizeBody
                                }
                            }
                        }

                        ActionButton {
                            width: topRow.cellW
                            label: "CREATE"
                            primary: true
                            onClicked: page.createTheme(nameInput.text)
                        }
                        ActionButton {
                            width: topRow.cellW
                            label: "CANCEL"
                            onClicked: page.closeNaming()
                        }
                    }

                    Text {
                        visible: page.createMsg !== ""
                        width: parent.width
                        text: page.createMsg
                        color: "#ff5555"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.textSizeBody
                        wrapMode: Text.WordWrap
                    }
                    }
                }
                Section {
                    title: "PROFILES"; key: "profiles"
                    Card {
                    Grid {
                    id: profGrid
                    width: parent.width
                    columns: 4
                    spacing: page.sectionSpacing
                    readonly property real cellW: (width - 3 * spacing) / 4

                    ActionButton {
                        width: profGrid.cellW
                        label: "SAVE CURRENT PROFILE"
                        primary: page.namingProfile
                        onClicked: page.namingProfile ? page.closeProfileNaming() : page.openProfileNaming()
                    }

                    // click = apply, small × in the corner = delete
                    Repeater {
                        model: profileModel
                        delegate: ActionButton {
                            id: profBtn
                            required property string pid
                            required property string wallpaper
                            required property string preset
                            required property bool generated
                            width: profGrid.cellW
                            rightPad: 26

                            required property int index
                            property bool dragging: false
                            transform: Translate {
                                id: profTr
                                Behavior on x { enabled: !profBtn.dragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on y { enabled: !profBtn.dragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                            z: dragging ? 100 : 0
                            opacity: dragging ? 0.85 : 1.0

                            MouseArea {
                                id: profDrag
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                preventStealing: true

                                property real px: 0
                                property real py: 0

                                function place(m) {
                                    var g = profDrag.mapToItem(profGrid, m.x, m.y)
                                    var cw = profBtn.width + profGrid.spacing
                                    var ch = profBtn.height + profGrid.spacing
                                    var cols = profGrid.columns
                                    // grid cell 0 is SAVE CURRENT PROFILE, so profiles start at cell 1
                                    var rows = Math.ceil((profileModel.count + 1) / cols)
                                    var col = Math.max(0, Math.min(cols - 1, Math.floor(g.x / cw)))
                                    var row = Math.max(0, Math.min(rows - 1, Math.floor(g.y / ch)))
                                    var target = Math.max(0, Math.min(row * cols + col - 1, profileModel.count - 1))
                                    if (target !== profBtn.index)
                                        profileModel.move(profBtn.index, target, 1)
                                    // keep the button under the cursor
                                    var cell = profBtn.index + 1
                                    profTr.x = g.x - profDrag.px - (cell % cols) * cw
                                    profTr.y = g.y - profDrag.py - Math.floor(cell / cols) * ch
                                }

                                function finish() {
                                    profBtn.dragging = false
                                    profTr.x = 0
                                    profTr.y = 0
                                    page.profileDragging = false
                                }

                                onPressed: m => {
                                    profDrag.px = m.x
                                    profDrag.py = m.y
                                    page.profileDragging = true
                                    profBtn.dragging = true
                                }
                                onPositionChanged: m => { if (profBtn.dragging) profDrag.place(m) }
                                onReleased: {
                                    profDrag.finish()
                                    page.saveProfileOrder()
                                }
                                onCanceled: profDrag.finish()
                            }
                            label: profBtn.pid.toUpperCase()
                            onClicked: page.applyProfile(profBtn.pid, profBtn.wallpaper,
                                                         profBtn.preset, profBtn.generated)

                            Rectangle {
                                width: 18; height: 18
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                radius: 9
                                color: delMa.containsMouse ? Theme.alpha(Theme.accent, 0.25) : "#00000000"
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: delMa.containsMouse ? Theme.accent : Theme.textDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.textSizeBody
                                    font.bold: true
                                }
                                MouseArea {
                                    id: delMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.deleteProfile(profBtn.pid)
                                }
                            }
                        }
                    }
                }

                // What to save (all on by default); wallpaper + colors are always saved
                Grid {
                    id: saveSelGrid
                    width: parent.width
                    columns: 4
                    spacing: page.sectionSpacing
                    visible: page.namingProfile

                    Repeater {
                        model: page.profileGroups
                        delegate: ToggleButton {
                            required property var modelData
                            width: (saveSelGrid.width - 3 * saveSelGrid.spacing) / 4
                            label: modelData[1]
                            checked: page.groupOn(modelData[0])
                            onToggled: page.toggleGroup(modelData[0])
                        }
                    }
                }

                // Name prompt for SAVE CURRENT PROFILE
                Row {
                    id: profNameRow
                    width: parent.width
                    spacing: page.sectionSpacing
                    visible: page.namingProfile

                    Rectangle {
                        width: profNameRow.width - 2 * (topRow.quarterW + profNameRow.spacing)
                        height: page.buttonHeight
                        radius: Theme.radius
                        color: "#00000000"
                        border.width: 1
                        border.color: profileNameInput.activeFocus ? Theme.accent : Theme.border

                        TextInput {
                            id: profileNameInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            selectByMouse: true
                            maximumLength: 40
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.textSizeBody
                            onAccepted: page.saveProfile(text)
                            onTextChanged: if (page.profileMsg !== "") page.profileMsg = ""

                            Keys.onEscapePressed: page.closeProfileNaming()

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: profileNameInput.text === "" && !profileNameInput.preeditText
                                text: "profile name"
                                color: Theme.alpha(Theme.textDim, 0.5)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeBody
                            }
                        }
                    }

                    ActionButton {
                        width: topRow.cellW
                        label: "SAVE"
                        primary: true
                        onClicked: page.saveProfile(profileNameInput.text)
                    }
                    ActionButton {
                        width: topRow.cellW
                        label: "CANCEL"
                        onClicked: page.closeProfileNaming()
                    }
                }

                Text {
                    visible: page.profileMsg !== ""
                    width: parent.width
                    text: page.profileMsg
                    color: "#ff5555"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textSizeBody
                    wrapMode: Text.WordWrap
                    }
                }
            }
                Section {
                    title: "THEMES"; key: "themes"
                    Card {
                    Grid {
                    id: themeGrid
                    width: parent.width
                    columns: 4
                    spacing: page.sectionSpacing

                    Repeater {
                        model: themeModel
                        delegate: ThemeButton {
                            id: tb
                            required property int index

                            property bool dragging: false
                            transform: Translate {
                                id: tr
                                Behavior on x { enabled: !tb.dragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on y { enabled: !tb.dragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }
                            z: dragging ? 100 : 0
                            opacity: dragging ? 0.85 : 1.0

                            MouseArea {
                                id: dragArea
                                anchors.fill: parent
                                acceptedButtons: Qt.RightButton
                                preventStealing: true

                                property real px: 0
                                property real py: 0

                                function place(m) {
                                    var g = dragArea.mapToItem(themeGrid, m.x, m.y)
                                    var cw = tb.width + themeGrid.spacing
                                    var ch = tb.height + themeGrid.spacing
                                    var cols = themeGrid.columns
                                    var rows = Math.ceil(themeModel.count / cols)
                                    var col = Math.max(0, Math.min(cols - 1, Math.floor(g.x / cw)))
                                    var row = Math.max(0, Math.min(rows - 1, Math.floor(g.y / ch)))
                                    var target = Math.min(row * cols + col, themeModel.count - 1)
                                    if (target !== tb.index)
                                        themeModel.move(tb.index, target, 1)
                                    // keep the button under the cursor
                                    tr.x = g.x - dragArea.px - (tb.index % cols) * cw
                                    tr.y = g.y - dragArea.py - Math.floor(tb.index / cols) * ch
                                }

                                onPressed: m => {
                                    dragArea.px = m.x
                                    dragArea.py = m.y
                                    page.themeDragging = true
                                    tb.dragging = true
                                }
                                onPositionChanged: m => { if (tb.dragging) dragArea.place(m) }
                                onReleased: {
                                    tb.dragging = false
                                    tr.x = 0
                                    tr.y = 0
                                    page.themeDragging = false
                                    page.saveThemeOrder()
                                }
                                onCanceled: {
                                    tb.dragging = false
                                    tr.x = 0
                                    tr.y = 0
                                    page.themeDragging = false
                                }
                            }
                        }
                    }
                }
                    }
                }
                // ---------------- TIPS ----------------
                Section {
                    title: "TIPS"; key: "tips"

                    Card {
                        GroupLabel { text: "BASICS" }
                        Note {
                            text: ""
                                + "COLOR GENERATION on: every wallpaper you pick makes a new palette.\n"
                                + "Right-click and drag a theme to reorder it."
                        }
                        Divider {}
                        GroupLabel { text: "NEW THEME" }
                        Note {
                            text: "1.  Select the theme you want to copy.\n"
                                + "2.  Click NEW THEME, type a name and click CREATE.\n"
                                + "3.  Click the new theme, then CUSTOMIZE to change its colors.\n"
                                + "With generated colors in use, the copy is made from those instead."
                        }
                        Divider {}
                        GroupLabel { text: "CUSTOMIZE" }
                        Note {
                            text: "1.  Type a hex color (Tab / Shift+Tab moves between fields).\n"
                                + "2.  Click SAVE + APPLY.\n"
                        }
                        Divider {}
                        GroupLabel { text: "PROFILES" }
                        Note { text: "Save your wallpaper, theme and shell settings, then restore them with one click.\nRight-click and drag a profile to reorder it." }
                        Divider {}
                        GroupLabel { text: "COLOR PICKER  (Super + Shift + C)" }
                        Note {
                            text: "Left click / Enter:  copy and open the editor\n"
                                + "Middle click / Space:  copy and close\n"
                                + "Right click / Esc:  cancel and exit\n"
                                + "Arrow keys:  move pixel by pixel (hold Shift to go faster)\n"
                                + "Scroll:  zoom in / out\n"
                                + "Tab:  switch copy format (HEX, RGB, HSL)"
                        }
                        Note { text: "Use HEX when pasting into the color fields above." }
                    }
                }
            }

            // ───────────────────── EDIT VIEW ───────────────────────
            Column {
                width: parent.width
                spacing: page.sectionSpacing
                visible: page.editing

                Row {
                    id: editBtnRow
                    width: parent.width
                    spacing: page.sectionSpacing
                    // 4 buttons for custom themes (with DELETE), 3 otherwise
                    readonly property int btnCount: page.editIsCustom ? 4 : 3
                    readonly property real cellW: (width - (btnCount - 1) * spacing) / btnCount

                    ActionButton {
                        width: editBtnRow.cellW
                        label: "CANCEL"
                        onClicked: page.closeEditor()
                    }
                    ActionButton {
                        width: editBtnRow.cellW
                        label: "SAVE + APPLY"
                        primary: true
                        enabled: colorModel.count > 0
                        onClicked: page.saveAndApply()
                    }
                    ActionButton {
                        width: editBtnRow.cellW
                        label: "RELOAD FILE"
                        onClicked: { page.loadError = ""; page.confirmDelete = false; themeFile.reload() }
                    }
                    // Only for user-created themes; click twice to confirm
                    ActionButton {
                        width: editBtnRow.cellW
                        visible: page.editIsCustom
                        label: page.confirmDelete ? "CONFIRM DELETE?" : "DELETE"
                        primary: page.confirmDelete
                        onClicked: page.requestDelete()
                    }
                }

                ToggleButton {
                    width: parent.width
                    label: "KEEP ON WALLPAPER CHANGE (override)"
                    checked: page.editOverride
                    onToggled: page.editOverride = !page.editOverride
                }

                Text {
                    visible: page.loadError !== ""
                    width: parent.width
                    text: page.loadError
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textSizeBody
                    wrapMode: Text.WordWrap
                }

                // 3-column grid of colors; group headers span the full width
                Flow {
                    id: colorFlow
                    width: parent.width
                    spacing: page.sectionSpacing
                    readonly property real cellW: Math.floor((width - 2 * spacing) / 3)

                    Repeater {
                        id: colorRepeater
                        model: colorModel

                        delegate: Item {
                            id: row
                            property alias hexField: hexInput
                            required property int index
                            required property string key
                            required property string value
                            required property string grp
                            required property bool hdr

                            width: hdr ? colorFlow.width : colorFlow.cellW
                            height: hdr ? groupLabel.implicitHeight + 8 : 58

                            Text {
                                id: groupLabel
                                visible: row.hdr
                                anchors.fill: parent
                                verticalAlignment: Text.AlignBottom
                                text: row.grp
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.textSizeSmall
                                font.bold: true
                                font.letterSpacing: 2
                            }

                            Rectangle {
                                visible: !row.hdr
                                anchors.fill: parent
                                radius: Theme.radius
                                color: rowHover.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000"
                                border.width: 1
                                border.color: rowHover.containsMouse ? Theme.accent : Theme.border

                                MouseArea {
                                    id: rowHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.NoButton
                                }

                                // key name on top
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.top: parent.top
                                    anchors.topMargin: 6
                                    text: row.key
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.textSizeBody
                                    elide: Text.ElideRight
                                }

                                // swatch -> opens the color picker
                                Rectangle {
                                    id: swatch
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 7
                                    width: 36; height: 22
                                    radius: 3
                                    color: row.value
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.textDim, 0.4)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: page.pickColor(row.key, row.value)
                                    }
                                }

                                // manual hex entry
                                Rectangle {
                                    id: hexBox
                                    anchors.left: swatch.right
                                    anchors.leftMargin: 8
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: swatch.verticalCenter
                                    height: 24
                                    radius: 3
                                    color: "#00000000"
                                    border.width: 1
                                    border.color: hexInput.activeFocus
                                                  ? Theme.accent
                                                  : (page.isHex(hexInput.text) ? Theme.border : "#ff5555")

                                    TextInput {
                                        id: hexInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: row.value
                                        color: Theme.textDim
                                        selectByMouse: true
                                        maximumLength: 9
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.textSizeBody
                                        onEditingFinished: {
                                            if (page.isHex(text)) page.setColor(row.key, text)
                                            else text = row.value
                                            // don't hand focus back to the window while tabbing
                                            if (!page.hexTabbing)
                                                page.searchFocusReleased()
                                        }

                                        // Tab / Shift+Tab: next / previous hex field
                                        Keys.onTabPressed: page.focusHex(row.index, 1)
                                        Keys.onBacktabPressed: page.focusHex(row.index, -1)

                                        // Esc: drop the edit and give focus back to the window
                                        Keys.onEscapePressed: {
                                            text = row.value
                                            page.searchFocusReleased()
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