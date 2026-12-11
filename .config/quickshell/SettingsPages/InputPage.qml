import qs.osd
import qs.components
import qs
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../"

Item {
    id: page

    // Emitted when Esc is pressed inside the layout search box, so the settings
    // window (which owns the page) can close itself.
    signal closeRequested()
    // Emitted whenever a text field gives up keyboard focus, so the settings
    // window can take focus back and keep handling Esc / Tab.
    signal searchFocusReleased()

    property real marginLeft: 0
    property real marginRight: 10
    property real marginTop: 0
    property real marginBottom: 0
    property real labelWidth: 170   // kept for compatibility with callers; no longer used internally
    property int maxKbLayouts: 4

    // ---- Cursor ----
    property string cursorTheme: "Adwaita"
    property int cursorSize: 24
    property bool cursorSaved: false
    property bool cursorDotOnly: false
    readonly property var fixableCursorThemes: ["Dot-cursors"]
    readonly property bool cursorFixedActive: cursorDotOnly && fixableCursorThemes.indexOf(cursorTheme) >= 0
    readonly property string effectiveCursorTheme: cursorFixedActive ? cursorTheme + "-fixed" : cursorTheme
    readonly property var cursorThemes: [
        { id: "Adwaita", label: "ADWAITA" },
        { id: "Dot-cursors", label: "DOT" }
    ]
    readonly property var cursorThemeIds: cursorThemes.map(c => c.id)

    // Popular cursor themes installable from the Arch repos / AUR.
    // theme = folder name the package installs (used to show "installed").
    readonly property var cursorCatalog: [
        { label: "VIMIX", pkg: "vimix-cursors", theme: "Vimix-cursors" },
        { label: "PHINGER", pkg: "phinger-cursors", theme: "phinger-cursors-light" },
        { label: "CAPITAINE", pkg: "capitaine-cursors", theme: "capitaine-cursors" },
        { label: "BIBATA", pkg: "bibata-cursor-theme", theme: "Bibata-Modern-Classic" },
        { label: "CATPPUCCIN", pkg: "catppuccin-cursors-mocha", theme: "catppuccin-mocha-dark-cursors" }
    ]

    // Terminal used to run the installer (needs to accept "-e"): kitty, alacritty, foot...
    property string installTerminal: "kitty"
    readonly property var cursorThemeLabels: ({
        "Adwaita": "ADWAITA",
        "Dot-cursors": "DOT"
    })

    // Cursor trail choices (settings live in Theme / hub.json)
    readonly property var trailModeOptions: ["accent", "accent2", "custom", "rainbow"]
    readonly property var trailModeLabels: ({
        accent: "ACCENT", accent2: "ACCENT 2", custom: "CUSTOM", rainbow: "RAINBOW"
    })

    // Keybind shown in the keyboard section (must match your Hyprland bind).
    property string switchKeybind: "SUPER + X"

    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // Every option this page manages. Keys are "section.option" for nested tables.
    readonly property var schema: ({
        "kb_layout": "string",
        "kb_variant": "string",
        "kb_options": "string",
        "sensitivity": "number",
        "accel_profile": "string",
        "natural_scroll": "bool",
        "left_handed": "bool",
        "scroll_factor": "number",
        "touchpad.natural_scroll": "bool",
        "touchpad.scroll_factor": "number",
        "touchpad.disable_while_typing": "bool",
        "touchpad.tap-to-click": "bool",
        "touchpad.tap-and-drag": "bool",
        "touchpad.clickfinger_behavior": "bool",
        "touchpad.middle_button_emulation": "bool"
    })

    // Hyprland defaults, used until the live values are read.
    readonly property var defaults: ({
        "kb_layout": "us",
        "kb_variant": "",
        "kb_options": "",
        "sensitivity": 0,
        "accel_profile": "adaptive",
        "natural_scroll": false,
        "left_handed": false,
        "scroll_factor": 1,
        "touchpad.natural_scroll": false,
        "touchpad.scroll_factor": 1,
        "touchpad.disable_while_typing": true,
        "touchpad.tap-to-click": true,
        "touchpad.tap-and-drag": true,
        "touchpad.clickfinger_behavior": false,
        "touchpad.middle_button_emulation": false
    })

    // settings = what the UI shows. overrides = only the keys changed here; these are the
    // only ones written to devices.lua, so the rest of your Hyprland config stays in charge.
    property var settings: Object.assign({}, page.defaults)
    property var overrides: ({})
    property var pendingApply: ({})

    property var layoutEntries: []
    property var layoutNames: ({})
    property var validPairs: ({})
    property bool layoutsFromRules: false
    property string layoutQuery: ""
    property int activeLayout: 0

    property bool devicesKnown: false
    property var touchpadNames: []
    property var pointerNames: []
    readonly property bool touchpadEnabled: !devicesKnown || touchpadNames.length > 0

    readonly property var kbLayouts: parseKbLayouts(settings["kb_layout"], settings["kb_variant"])

    readonly property var touchpadToggles: [
        { key: "touchpad.natural_scroll", label: "NATURAL SCROLL" },
        { key: "touchpad.tap-to-click", label: "TAP TO CLICK" },
        { key: "touchpad.tap-and-drag", label: "TAP AND DRAG" },
        { key: "touchpad.disable_while_typing", label: "DISABLE WHILE TYPING" },
        { key: "touchpad.clickfinger_behavior", label: "FINGER-COUNT CLICK" },
        { key: "touchpad.middle_button_emulation", label: "MIDDLE-CLICK EMULATION" }
    ]

    // ---------- helpers ----------

    // Drops focus from the search box and tells the settings window to take it back.
    // Without the hand-back nothing in the window has focus, and Esc/Tab go dead.
    function releaseSearchFocus() {
        searchInput.focus = false
        searchFocusReleased()
    }

    function round2(v) { return Math.round(v * 100) / 100 }

    function num(key) {
        return typeof settings[key] === "number" ? settings[key] : defaults[key]
    }

    function luaString(value) { return String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") }

    function luaValue(value) {
        if (typeof value === "boolean") return value ? "true" : "false"
        if (typeof value === "number") return String(value)
        if (typeof value === "object" && value !== null) return luaTable(value)
        return "\"" + luaString(value) + "\""
    }

    function luaTable(obj) {
        const parts = []
        const keys = Object.keys(obj)
        for (let i = 0; i < keys.length; i++)
            parts.push("[\"" + luaString(keys[i]) + "\"]=" + luaValue(obj[keys[i]]))
        return "{" + parts.join(",") + "}"
    }

    // { "touchpad.natural_scroll": true } -> { touchpad: { natural_scroll: true } }
    function nest(flat) {
        const out = {}
        const keys = Object.keys(flat)
        for (let i = 0; i < keys.length; i++) {
            const parts = keys[i].split(".")
            if (parts.length === 1) {
                out[parts[0]] = flat[keys[i]]
            } else {
                if (typeof out[parts[0]] !== "object") out[parts[0]] = {}
                out[parts[0]][parts[1]] = flat[keys[i]]
            }
        }
        return out
    }

    function inputLua(flat) { return "hl.config({input=" + luaTable(nest(flat)) + "})" }

    function sanitize(raw) {
        const clean = {}
        if (!raw || typeof raw !== "object") return clean
        const keys = Object.keys(raw)
        for (let i = 0; i < keys.length; i++) {
            const type = schema[keys[i]]
            if (type !== undefined && typeof raw[keys[i]] === (type === "bool" ? "boolean" : type))
                clean[keys[i]] = raw[keys[i]]
        }
        return clean
    }

    // ---------- collapsed sections (remembered between sessions) ----------

    property var collapsed: ({})
    function isCollapsed(k) { return collapsed[k] === true }
    function toggleSection(k) {
        const o = Object.assign({}, collapsed)
        if (o[k]) delete o[k]; else o[k] = true
        collapsed = o
        uiSaveTimer.restart()
    }
    FileView {
        id: uiFile
        path: page.stateDir + "/input-page-ui.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(uiFile.text())
                page.collapsed = (j && typeof j === "object") ? j : ({})
            } catch (error) {}
        }
    }
    Timer {
        id: uiSaveTimer
        interval: 300
        onTriggered: { try { uiFile.setText(JSON.stringify(page.collapsed)) } catch (error) {} }
    }

    // ---------- persistence ----------

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
    }

    FileView {
        id: devicesFile
        path: page.stateDir + "/devices.json"
        blockLoading: true
    }

    FileView {
        id: devicesLua
        path: page.stateDir + "/devices.lua"
    }

    function loadState() {
        try {
            const saved = JSON.parse(devicesFile.text())
            if (saved && typeof saved.settings === "object" && saved.settings !== null) {
                overrides = sanitize(saved.settings)
                settings = Object.assign({}, defaults, overrides)
            }
            if (saved && saved.cursor && typeof saved.cursor === "object") {
                const t = (typeof saved.cursor.theme === "string" && /^[A-Za-z0-9._+-]+$/.test(saved.cursor.theme)) ? saved.cursor.theme : "Adwaita"
                const s = typeof saved.cursor.size === "number" ? Math.max(16, Math.min(64, Math.round(saved.cursor.size))) : 24
                cursorTheme = t
                cursorSize = s
                cursorDotOnly = saved.cursor.dotOnly === true
                cursorSaved = true
            }
        } catch (error) {}
    }

    function luaFileText() {
        if (Object.keys(overrides).length === 0) return ""
        return inputLua(overrides) + "\n"
    }

    Timer {
        id: stateSaveTimer
        interval: 300
        onTriggered: {
            try {
                devicesFile.setText(JSON.stringify({
                    settings: page.overrides,
                    cursor: page.cursorSaved ? { theme: page.cursorTheme, size: page.cursorSize, dotOnly: page.cursorDotOnly } : undefined
                }, null, 2))
                if (page.cursorSaved)
                    cursorSh.setText("#!/bin/sh\nhyprctl setcursor \"" + page.effectiveCursorTheme + "\" " + page.cursorSize + "\n")
                devicesLua.setText(page.luaFileText())
            } catch (error) {}
        }
    }

    // ---------- applying to Hyprland ----------

    Process {
        id: pInput
        stdout: StdioCollector {
            onStreamFinished: if (text.trim().length > 0 && text.trim() !== "ok") console.log("[devices] hyprctl:", text.trim())
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[devices] hyprctl error:", text.trim())
        }
    }

    // Changes made within 60 ms are merged into a single apply.
    function queueApply(fields) {
        pendingApply = Object.assign({}, pendingApply, fields)
        applyTimer.restart()
    }

    // Hyprland rebuilds the keymap every time kb_layout or kb_variant changes. If both are
    // sent in one table they are applied one after the other, and the half-applied state
    // (new layout list + old variant list) can be invalid, e.g. "us,latam,jp" with variants
    // ",dvorak" means latam(dvorak), which doesn't exist. So keyboard changes are applied in
    // three steps where every intermediate state is valid:
    //   1) clear variants  2) set the new layouts  3) set the new variants
    function flushApply() {
        if (pInput.running) { applyTimer.restart(); return }
        if (Object.keys(pendingApply).length === 0) return

        const fields = Object.assign({}, pendingApply)
        pendingApply = ({})

        const hasKb = fields["kb_layout"] !== undefined || fields["kb_variant"] !== undefined
        if (!hasKb) {
            pInput.command = ["hyprctl", "eval", inputLua(fields)]
            pInput.running = true
            return
        }

        const layout = String(settings["kb_layout"] || defaults["kb_layout"])
        const variant = String(settings["kb_variant"] || "")
        delete fields["kb_layout"]
        delete fields["kb_variant"]

        const steps = []
        if (Object.keys(fields).length > 0) steps.push(inputLua(fields))
        steps.push(inputLua({ "kb_variant": "" }))
        steps.push(inputLua({ "kb_layout": layout }))
        if (variant !== "") steps.push(inputLua({ "kb_variant": variant }))

        pInput.command = ["sh", "-c", "for l in \"$@\"; do hyprctl eval \"$l\"; done", "sh"].concat(steps)
        pInput.running = true
    }

    Timer { id: applyTimer; interval: 60; onTriggered: page.flushApply() }

    function commit(fields) {
        settings = Object.assign({}, settings, fields)
        overrides = Object.assign({}, overrides, fields)
        stateSaveTimer.restart()
        queueApply(fields)
    }

    function setOption(key, value) {
        const fields = {}
        fields[key] = value
        commit(fields)
    }

    // ---------- cursor ----------

    FileView {
        id: cursorSh
        path: page.stateDir + "/cursor.sh"
        preload: false   // write-only
    }

    Process { id: pCursor }

    // ---- installed cursor themes ----
    property var installedThemes: ({})
    property bool installedKnown: false
    readonly property var missingCursorThemes:
        installedKnown ? cursorThemeIds.filter(id => installedThemes[id] !== true) : []

    Process {
        id: pInstalled
        command: [
            "sh", "-c",
            "for d in \"$HOME/.local/share/icons\" \"$HOME/.icons\" /usr/share/icons; do "
            + "for t in \"$d\"/*/cursors; do [ -d \"$t\" ] && basename \"$(dirname \"$t\")\"; done; done; true"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                const lines = text.split("\n")
                for (let i = 0; i < lines.length; i++)
                    if (lines[i].trim() !== "") found[lines[i].trim()] = true
                page.installedThemes = found
                page.installedKnown = true
                page.generatePreviews()
            }
        }
    }

    function refreshInstalled() { pInstalled.running = true }

    // ---- cursor previews (PNG of each installed theme's pointer) ----
    readonly property string previewDir: stateDir + "/cursor-previews-hq"
    property int previewVersion: 0

    function previewSource(theme) {
        return "file://" + previewDir + "/" + theme + ".png?v=" + previewVersion
    }

    readonly property string previewScript: [
        "import os, struct, zlib, sys",
        "out = sys.argv[1]",
        "os.makedirs(out, exist_ok=True)",
        "home = os.path.expanduser('~')",
        "dirs = [home + '/.local/share/icons', home + '/.icons', '/usr/share/icons']",
        "def chunk(t, d):",
        "    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)",
        "def png(w, h, rgba):",
        "    raw = b''.join(bytes([0]) + bytes(rgba[y*w*4:(y+1)*w*4]) for y in range(h))",
        "    return bytes.fromhex('89504e470d0a1a0a') + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b'')",
        "def load(path):",
        "    with open(path, 'rb') as f:",
        "        d = f.read()",
        "    if d[:4] != b'Xcur':",
        "        return None",
        "    n = struct.unpack_from('<I', d, 12)[0]",
        "    best = None",
        "    for i in range(n):",
        "        t, sub, pos = struct.unpack_from('<3I', d, 16 + 12 * i)",
        "        if t == 0xfffd0002 and sub <= 96 and (best is None or sub > best[0]):",
        "            best = (sub, pos)",
        "    if best is None:",
        "        return None",
        "    pos = best[1]",
        "    w, h = struct.unpack_from('<2I', d, pos + 16)",
        "    px = struct.unpack_from('<%dI' % (w * h), d, pos + 36)",
        "    rgba = bytearray()",
        "    for p in px:",
        "        a = p >> 24",
        "        r = (p >> 16) & 255",
        "        g = (p >> 8) & 255",
        "        b = p & 255",
        "        if 0 < a < 255:",
        "            r = min(255, r * 255 // a)",
        "            g = min(255, g * 255 // a)",
        "            b = min(255, b * 255 // a)",
        "        rgba += bytes([r, g, b, a])",
        "    xs = [i % w for i in range(w * h) if rgba[i * 4 + 3] > 8]",
        "    ys = [i // w for i in range(w * h) if rgba[i * 4 + 3] > 8]",
        "    if not xs:",
        "        return w, h, rgba",
        "    x0, x1, y0, y1 = min(xs), max(xs) + 1, min(ys), max(ys) + 1",
        "    crop = bytearray()",
        "    for y in range(y0, y1):",
        "        crop += rgba[(y * w + x0) * 4:(y * w + x1) * 4]",
        "    return x1 - x0, y1 - y0, crop",
        "seen = set()",
        "for base in dirs:",
        "    if not os.path.isdir(base):",
        "        continue",
        "    for name in os.listdir(base):",
        "        if name in seen or name.endswith('-fixed'):",
        "            continue",
        "        cur = os.path.join(base, name, 'cursors')",
        "        if not os.path.isdir(cur):",
        "            continue",
        "        seen.add(name)",
        "        dst = os.path.join(out, name + '.png')",
        "        if os.path.exists(dst):",
        "            continue",
        "        for c in ('left_ptr', 'default', 'arrow'):",
        "            try:",
        "                r = load(os.path.join(cur, c))",
        "                if r:",
        "                    with open(dst, 'wb') as f:",
        "                        f.write(png(*r))",
        "                    break",
        "            except Exception:",
        "                pass"
    ].join("\n")

    Process {
        id: pPreview
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[cursors] preview error:", text.trim())
        }
        onExited: exitCode => page.previewVersion++
    }

    function generatePreviews() {
        if (pPreview.running) return
        pPreview.command = ["python3", "-c", previewScript, previewDir]
        pPreview.running = true
    }

    // Installed cursor themes that aren't in the built-in list (imported or from packages).
    readonly property var extraCursorThemes: installedKnown
        ? Object.keys(installedThemes).filter(n => /^[A-Za-z0-9._+-]+$/.test(n)
              && !/-fixed$/.test(n) && n !== "Cross-cursors" && cursorThemeIds.indexOf(n) < 0).sort()
        : []

    // Runs paru/yay (or pacman) in a terminal so you can enter your password.
    Process {
        id: pPkgInstall
        onExited: exitCode => page.refreshInstalled()
    }

    function installCursorPackage(pkg) {
        if (pPkgInstall.running) return
        const script =
            "h=$(command -v paru || command -v yay); "
            + "case \"$h\" in "
            + "*paru) \"$h\" -S --needed --skipreview \"$1\";; "
            + "*yay) \"$h\" -S --needed --answerclean None --answerdiff None --answeredit None --answerupgrade None \"$1\";; "
            + "*) sudo pacman -S --needed \"$1\";; esac; "
            + "echo; echo 'Press Enter to close'; read _"
        pPkgInstall.command = [installTerminal, "-e", "sh", "-c", script, "sh", pkg]
        pPkgInstall.running = true
    }

    // Removes a cursor theme. User-level themes are deleted directly; themes owned by a
    // package (in /usr/share/icons) are removed with pacman in a terminal.
    Process {
        id: pRemove
        property string theme: ""
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[cursors] remove error:", text.trim())
        }
        onExited: exitCode => {
            page.refreshInstalled()
            activeCheckTimer.restart()
        }
    }

    // If the active theme no longer exists after a removal, fall back to Adwaita.
    Timer {
        id: activeCheckTimer
        interval: 800
        onTriggered: {
            if (page.installedKnown && page.cursorTheme !== "Adwaita"
                    && page.installedThemes[page.cursorTheme] !== true)
                page.setCursorTheme("Adwaita")
        }
    }

    function removeCursorTheme(theme) {
        if (pRemove.running || theme === "Adwaita" || !/^[A-Za-z0-9._+-]+$/.test(theme)) return
        const script =
            "t=\"$1\"; term=\"$2\"; prev=\"$3\"; found=0; "
            + "for d in \"$HOME/.local/share/icons\" \"$HOME/.icons\"; do "
            + "if [ -d \"$d/$t/cursors\" ]; then rm -rf \"$d/$t\" \"$d/$t-fixed\"; found=1; fi; done; "
            + "rm -f \"$prev/$t.png\"; "
            + "if [ \"$found\" = 1 ]; then exit 0; fi; "
            + "pkg=$(pacman -Qqo \"/usr/share/icons/$t\" 2>/dev/null); "
            + "if [ -z \"$pkg\" ]; then echo \"no package owns $t\" >&2; exit 1; fi; "
            + "exec \"$term\" -e sh -c 'sudo pacman -Rns \"$1\"; echo; echo \"Press Enter to close\"; read _' sh \"$pkg\""
        pRemove.theme = theme
        pRemove.command = ["sh", "-c", script, "sh", theme, installTerminal, previewDir]
        pRemove.running = true
    }

    // Copies a theme folder, or extracts an archive, into ~/.local/share/icons.
    Process {
        id: pImport
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[cursors] import error:", text.trim())
        }
        onExited: exitCode => {
            page.refreshInstalled()
            if (exitCode === 0) importInput.text = ""
        }
    }

    function importCursorTheme(path) {
        const p = path.trim()
        if (p === "" || pImport.running) return
        const script =
            "p=\"$1\"; case \"$p\" in \"~\"*) p=\"$HOME${p#\"~\"}\";; esac; "
            + "d=\"$HOME/.local/share/icons\"; mkdir -p \"$d\"; "
            + "if [ -d \"$p\" ]; then "
            + "if [ -d \"$p/cursors\" ]; then cp -r \"$p\" \"$d/\"; else cp -r \"$p\"/*/ \"$d/\"; fi; "
            + "elif [ -f \"$p\" ]; then "
            + "case \"$p\" in *.zip) unzip -oq \"$p\" -d \"$d\";; *) tar -xf \"$p\" -C \"$d\";; esac; "
            + "else echo \"not found: $p\" >&2; exit 1; fi"
        pImport.command = ["sh", "-c", script, "sh", p]
        pImport.running = true
    }

    Timer { id: cursorTimer; interval: 150; onTriggered: page.applyCursor() }

    // Theme ids come from the fixed cursorThemes list; both values are passed as
    // arguments, not interpolated into the shell string.
    function applyCursor() {
        if (pCursor.running) { cursorTimer.restart(); return }
        // Args: $1 = theme to apply, $2 = size, $3 = 1 if a "-fixed" copy is needed,
        // $4 = source theme. Builds ~/.local/share/icons/<theme>-fixed once: every cursor
        // name is a symlink to the source theme's default pointer.
        const build =
            "dst=\"$HOME/.local/share/icons/$1\"; "
            + "if [ \"$3\" = 1 ] && [ ! -d \"$dst/cursors\" ]; then "
            + "src=; for d in \"$HOME/.local/share/icons\" \"$HOME/.icons\" /usr/share/icons; do "
            + "[ -d \"$d/$4/cursors\" ] && { src=\"$d/$4\"; break; }; done; "
            + "if [ -n \"$src\" ]; then "
            + "base=$(readlink -f \"$src/cursors/left_ptr\" 2>/dev/null); "
            + "[ -e \"$base\" ] || base=$(readlink -f \"$src/cursors/default\"); "
            + "mkdir -p \"$dst/cursors\"; "
            + "for f in \"$src/cursors\"/*; do ln -sf \"$base\" \"$dst/cursors/$(basename \"$f\")\"; done; "
            + "printf '[Icon Theme]\\nName=%s\\n' \"$1\" > \"$dst/index.theme\"; "
            + "fi; fi; "
        pCursor.command = [
            "sh", "-c",
            build
            + "hyprctl setcursor \"$1\" \"$2\" >/dev/null 2>&1; "
            + "gsettings set org.gnome.desktop.interface cursor-theme \"$1\" 2>/dev/null; "
            + "gsettings set org.gnome.desktop.interface cursor-size \"$2\" 2>/dev/null; true",
            "sh", effectiveCursorTheme, String(cursorSize),
            cursorFixedActive ? "1" : "0",
            cursorTheme
        ]
        pCursor.running = true
    }

    function setCursorDotOnly(v) {
        if (v === cursorDotOnly) return
        cursorDotOnly = v
        cursorSaved = true
        stateSaveTimer.restart()
        cursorTimer.restart()
    }

    function setCursorTheme(id) {
        if (id === cursorTheme) return
        cursorTheme = id
        cursorSaved = true
        stateSaveTimer.restart()
        cursorTimer.restart()
    }

    function setCursorSize(px) {
        if (px === cursorSize) return
        cursorSize = px
        cursorSaved = true
        stateSaveTimer.restart()
        cursorTimer.restart()
    }

    // ---------- cursor trail ----------

    function resetTrail() {
        Theme.setHub("trailEnabled", false)
        Theme.setHub("trailColorMode", "accent")
        Theme.setHub("trailColorHex", "#ffffff")
        Theme.setHub("trailLength", 0.5)
        Theme.setHub("trailWidth", 8)
        Theme.setHub("trailOpacity", 1.0)
    }

    // ---------- reading live state ----------

    function liveKeys() {
        return Object.keys(schema).map(k => k.replace(/\./g, ":"))
    }

    // One process prints one `hyprctl getoption -j` JSON object per line.
    Process {
        id: pLive
        stdout: StdioCollector {
            onStreamFinished: page.applyLive(text)
        }
    }

    function applyLive(output) {
        const next = Object.assign({}, settings)
        const lines = output.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (line.length === 0) continue
            try {
                const o = JSON.parse(line)
                if (!o || typeof o.option !== "string") continue
                const key = o.option.replace(/^input:/, "").replace(/:/g, ".")
                const type = schema[key]
                if (type === undefined) continue
                if (type === "bool" && o.int !== undefined) next[key] = o.int !== 0
                else if (type === "number" && o.float !== undefined) next[key] = o.float
                else if (type === "number" && o.int !== undefined) next[key] = o.int
                else if (type === "string" && o.str !== undefined) next[key] = o.str
            } catch (error) {}
        }
        if (next["accel_profile"] === "") next["accel_profile"] = "adaptive"
        settings = next
        validateKbSettings()
    }

    Process {
        id: pDevices
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    const mice = Array.isArray(data.mice) ? data.mice : []
                    const touchpads = []
                    const pointers = []
                    for (let i = 0; i < mice.length; i++) {
                        const name = String(mice[i].name || "")
                        if (/touchpad|trackpad|synaptics|glidepoint/i.test(name)) touchpads.push(name)
                        else pointers.push(name)
                    }
                    page.touchpadNames = touchpads
                    page.pointerNames = pointers
                    page.devicesKnown = true

                    // Pick up the layout that is actually active (e.g. after the keybind).
                    const kbs = Array.isArray(data.keyboards) ? data.keyboards : []
                    let kb = null
                    for (let i = 0; i < kbs.length; i++) if (kbs[i].main === true) { kb = kbs[i]; break }
                    if (!kb && kbs.length > 0) kb = kbs[0]
                    if (kb) {
                        if (typeof kb.active_layout_index === "number") page.activeLayout = kb.active_layout_index
                        else if (typeof kb.active_keymap === "string") page.syncActiveFromName(kb.active_keymap)
                    }
                } catch (error) {}
            }
        }
    }

    function refresh() {
        pLive.command = [
            "sh", "-c",
            "for o in " + liveKeys().join(" ") + "; do hyprctl getoption \"input:$o\" -j 2>/dev/null | tr -d '\\n'; echo; done"
        ]
        pLive.running = true
        pDevices.running = true
    }

    Timer { id: refreshTimer; interval: 400; onTriggered: page.refresh() }
    Timer { id: lateRefreshTimer; interval: 1500; onTriggered: page.refresh() }

    // ---------- keyboard layouts ----------

    // Both lists are read, the evdev one first, then merged, so no layout is missed.
    Process {
        id: pLayouts
        command: [
            "sh", "-c",
            "cat /usr/share/X11/xkb/rules/evdev.lst /usr/share/X11/xkb/rules/base.lst 2>/dev/null | awk '!seen[$0]++ || /^!/'"
        ]
        stdout: StdioCollector {
            onStreamFinished: page.parseLayoutList(text)
        }
    }

    function fallbackLayouts() {
        const base = [
            ["us", "English (US)"], ["gb", "English (UK)"], ["de", "German"], ["fr", "French"],
            ["es", "Spanish"], ["latam", "Spanish (Latin American)"], ["it", "Italian"],
            ["pt", "Portuguese"], ["br", "Portuguese (Brazil)"],
            ["ru", "Russian"], ["ua", "Ukrainian"], ["pl", "Polish"], ["se", "Swedish"],
            ["no", "Norwegian"], ["dk", "Danish"], ["fi", "Finnish"], ["jp", "Japanese"],
            ["kr", "Korean"], ["cn", "Chinese"], ["il", "Hebrew"], ["tr", "Turkish"]
        ]
        return base.map(b => ({ layout: b[0], variant: "", name: b[1], indent: false }))
    }

    // Reads the "! layout" and "! variant" sections of the xkb rules list.
    function parseLayoutList(raw) {
        const bases = []
        const seenBase = {}
        const variants = {}
        const seenVariant = {}
        let section = ""
        const lines = raw.split("\n")
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            if (line.charAt(0) === "!") { section = line.replace(/^!\s*/, "").trim(); continue }
            if (section === "layout") {
                const m = line.match(/^\s+(\S+)\s+(.*\S)\s*$/)
                if (m && !seenBase[m[1]]) {
                    seenBase[m[1]] = true
                    bases.push({ layout: m[1], variant: "", name: m[2], indent: false })
                }
            } else if (section === "variant") {
                const m = line.match(/^\s+(\S+)\s+(\S+):\s+(.*\S)\s*$/)
                if (m && !seenVariant[m[2] + "|" + m[1]]) {
                    seenVariant[m[2] + "|" + m[1]] = true
                    if (!variants[m[2]]) variants[m[2]] = []
                    variants[m[2]].push({ layout: m[2], variant: m[1], name: m[3], indent: true })
                }
            }
        }

        let entries = []
        const fromRules = bases.length > 0
        if (!fromRules) {
            entries = fallbackLayouts()
        } else {
            bases.sort((a, b) => a.name.localeCompare(b.name))
            for (let i = 0; i < bases.length; i++) {
                entries.push(bases[i])
                const vs = variants[bases[i].layout]
                if (vs) {
                    vs.sort((a, b) => a.name.localeCompare(b.name))
                    for (let j = 0; j < vs.length; j++) entries.push(vs[j])
                }
            }
        }

        const names = {}
        const pairs = {}
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i]
            e.code = e.layout + (e.variant ? "(" + e.variant + ")" : "")
            e.search = (e.name + " " + e.code).toLowerCase()
            names[e.layout + "|" + e.variant] = e.name
            pairs[e.layout + "|" + e.variant] = true
        }
        layoutNames = names
        validPairs = pairs
        layoutsFromRules = fromRules
        layoutEntries = entries
        validateKbSettings()
    }

    function validLayoutPair(layout, variant) {
        return validPairs[layout + "|" + (variant || "")] === true
    }

    // If a saved or live layout/variant combination doesn't exist in the xkb rules (for
    // example left over from an earlier broken write), drop the keyboard override instead
    // of re-applying it on every start.
    function validateKbSettings() {
        if (!layoutsFromRules) return
        const list = kbLayouts
        let bad = false
        for (let i = 0; i < list.length; i++)
            if (!validLayoutPair(list[i].layout, list[i].variant)) { bad = true; break }
        if (!bad) return

        console.warn("[devices] invalid keyboard layout/variant combination, resetting:",
                     settings["kb_layout"], "/", settings["kb_variant"])
        const next = Object.assign({}, overrides)
        delete next["kb_layout"]
        delete next["kb_variant"]
        overrides = next
        activeLayout = 0
        const fields = { "kb_layout": defaults["kb_layout"], "kb_variant": defaults["kb_variant"] }
        settings = Object.assign({}, settings, fields)
        stateSaveTimer.restart()
        queueApply(fields)
    }

    function filteredLayouts() {
        const q = layoutQuery.trim().toLowerCase()
        if (q === "") return layoutEntries
        return layoutEntries.filter(e => e.search.indexOf(q) !== -1)
    }

    function parseKbLayouts(layoutStr, variantStr) {
        const ls = String(layoutStr || "").split(",").map(s => s.trim()).filter(s => s.length > 0)
        const vs = String(variantStr || "").split(",")
        if (ls.length === 0) return [{ layout: "us", variant: "" }]
        return ls.map((l, i) => ({ layout: l, variant: (vs[i] || "").trim() }))
    }

    function kbLabel(item) {
        return item.layout.toUpperCase() + (item.variant ? " (" + item.variant + ")" : "")
    }

    function setKbLayouts(list) {
        activeLayout = 0
        commit({
            "kb_layout": list.map(l => l.layout).join(","),
            "kb_variant": list.some(l => l.variant !== "") ? list.map(l => l.variant).join(",") : ""
        })
    }

    function addKbLayout(entry) {
        if (layoutsFromRules && !validLayoutPair(entry.layout, entry.variant)) return
        const list = kbLayouts.slice()
        if (list.length >= maxKbLayouts) return
        if (list.some(l => l.layout === entry.layout && l.variant === entry.variant)) return
        list.push({ layout: entry.layout, variant: entry.variant })
        setKbLayouts(list)
    }

    function removeKbLayout(index) {
        if (kbLayouts.length <= 1) return
        setKbLayouts(kbLayouts.filter((l, i) => i !== index))
    }

    Process { id: pSwitch }

    function switchKbLayout(index) {
        activeLayout = index
        pSwitch.command = ["hyprctl", "switchxkblayout", "all", String(index)]
        pSwitch.running = true
    }

    // Marks the chip whose xkb description matches the active keymap name.
    function syncActiveFromName(name) {
        const list = kbLayouts
        for (let i = 0; i < list.length; i++) {
            if (layoutNames[list[i].layout + "|" + list[i].variant] === name) {
                activeLayout = i
                return
            }
        }
    }

    // Hyprland sends "activelayout>>keyboardname,layoutname" whenever the layout changes,
    // including from the Super+X bind, so the highlighted chip follows it live.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout") return
            const data = String(event.data)
            const comma = data.indexOf(",")
            if (comma < 0) return
            page.syncActiveFromName(data.substring(comma + 1))
        }
    }

    function cycleKbLayout() {
        if (kbLayouts.length < 2) return
        switchKbLayout((activeLayout + 1) % kbLayouts.length)
    }

    // ---------- reset ----------

    Process {
        id: pReset
        onExited: exitCode => {
            refreshTimer.restart()
            lateRefreshTimer.restart()
        }
    }

    function resetToConfig() {
        stateSaveTimer.stop()
        applyTimer.stop()
        pendingApply = ({})
        overrides = ({})
        settings = Object.assign({}, defaults)
        activeLayout = 0
        cursorSaved = false
        cursorDotOnly = false
        cursorTheme = "Adwaita"
        cursorSize = 24
        pReset.command = [
            "sh", "-c",
            "rm -f '" + page.stateDir + "/devices.json' '" + page.stateDir + "/devices.lua' '" + page.stateDir + "/cursor.sh'; hyprctl reload"
        ]
        pReset.running = true
    }

    // ------------------------------------------------------------------
    // Reusable inline components (same set as the Appearance page)
    //
    // Controls size themselves from their parent: inside a `Cols` grid they
    // take one cell (parent.cellWidth), anywhere else they take the full width.
    // ------------------------------------------------------------------

    component Cols: Grid {
        property int cols: 2
        readonly property real cellWidth: Math.floor((width - (cols - 1) * columnSpacing) / cols)
        width: parent.width
        columns: cols
        columnSpacing: 12
        rowSpacing: 6
    }

    component SectionTitle: Text {
        color: Theme.text
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSection; font.bold: true; font.letterSpacing: 2
    }

    component GroupLabel: Text {
        color: Theme.accent2
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeGroup; font.bold: true; font.letterSpacing: 1
    }

    component Note: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.textDim
        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSmall
    }

    component Divider: Rectangle {
        width: parent.width; height: 1
        color: Theme.border
        opacity: 0.5
    }

    component Card: Rectangle {
        id: card
        readonly property bool isCard: true
        default property alias contentData: cardColumn.data
        width: parent.width
        height: cardColumn.implicitHeight + 20
        radius: Theme.radius
        color: "#00000000"; border.width: 1; border.color: Theme.border

        Column {
            id: cardColumn
            x: 10; y: 10
            width: parent.width - 20
            spacing: 8
        }
    }

    component SmallButton: Rectangle {
        id: sb
        property string label: ""
        property bool current: false
        property bool buttonEnabled: true
        signal clicked()
        height: 26; radius: Theme.radius
        opacity: buttonEnabled ? 1.0 : 0.35
        color: current ? Theme.alpha(Theme.accent, 0.10) : (sbMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: current || sbMouse.containsMouse ? Theme.accent : Theme.border

        Text {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, sb.width - 8)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: sb.label
            color: sb.current ? Theme.accent : Theme.text
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
        }

        MouseArea {
            id: sbMouse
            anchors.fill: parent; hoverEnabled: true
            enabled: sb.buttonEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: sb.clicked()
        }
    }

    // On/off switch as a single button: filled dot + highlight = on.
    component ToggleRow: Item {
        id: tg
        property string label: ""
        property bool checked: false
        signal toggled(bool v)

        width: parent.cellWidth ?? parent.width
        height: 26
        opacity: enabled ? 1.0 : 0.4

        SmallButton {
            width: tg.width; height: tg.height
            label: (tg.checked ? "● " : "○ ") + tg.label
            current: tg.checked
            buttonEnabled: tg.enabled
            onClicked: tg.toggled(!tg.checked)
        }
    }

    component BarSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // Slider bound to one Hyprland input option. While dragging it shows the dragged
    // value; the option is applied once on release (or right away for typed values and
    // arrow keys), so hyprctl is not called for every pixel of movement.
    component OptSlider: BarSlider {
        id: os
        property string optKey: ""
        property bool snapZero: false
        property real live: 0
        opacity: enabled ? 1.0 : 0.4

        onDraggingChanged: if (dragging) live = page.num(optKey)
        value: dragging ? live : page.num(optKey)
        onMoved: v => { if (dragging) live = v }
        onCommitted: v => {
            let x = v
            if (snapZero && Math.abs(x) < 0.03) x = 0
            if (Math.abs(x - page.num(optKey)) > 1e-9)
                page.setOption(optKey, x)
        }
    }

    // Label on top, one button per option side by side (wraps after `maxCols`).
    component BarChoice: Item {
        id: ch
        property string label: ""
        property var options: []
        property string current: ""
        property int maxCols: 4
        property var labels: ({})          // optional id → display text (default: id in upper case)
        property var disabledOptions: []   // ids shown dimmed and not clickable
        signal picked(string v)

        readonly property int cols: Math.max(1, Math.min(options.length, maxCols))

        width: parent.cellWidth ?? parent.width
        height: lbl.implicitHeight + 3 + flow.implicitHeight
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: lbl
            text: ch.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        Flow {
            id: flow
            y: lbl.implicitHeight + 3
            width: parent.width
            spacing: 6

            Repeater {
                model: ch.options
                delegate: SmallButton {
                    required property string modelData
                    width: Math.floor((ch.width - (ch.cols - 1) * 6) / ch.cols)
                    label: ch.labels[modelData] ?? modelData.toUpperCase()
                    current: modelData === ch.current
                    buttonEnabled: ch.enabled && ch.disabledOptions.indexOf(modelData) < 0
                    onClicked: ch.picked(modelData)
                }
            }
        }
    }

    // Header row of a section: title and fold chevron on top row.
    // The action button (e.g. RESET) sits right below the title and is only shown while the section is open.
    component SectionHeader: Item {
        id: sh
        property string title: ""
        property string key: ""
        property string actionLabel: ""
        readonly property bool folded: page.isCollapsed(key)
        readonly property bool showAction: actionLabel !== "" && !folded
        signal action()
        width: parent.width
        height: 24 + (showAction ? 28 : 0)

        function apply() {
            for (const c of parent.children)
                if (c !== sh && c.isCard === true) c.visible = !folded
        }
        onFoldedChanged: apply()
        Component.onCompleted: apply()

        SectionTitle {
            x: 0
            y: (24 - height) / 2
            text: sh.title
        }
        // covers only the top row, so it never sits under the action button
        MouseArea {
            id: hdrMouse
            x: 0; y: 0
            width: parent.width; height: 24
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: page.toggleSection(sh.key)
        }
        Text {
            id: chev
            anchors.right: parent.right
            anchors.rightMargin: 20
            y: (24 - implicitHeight) / 2
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody
            color: hdrMouse.containsMouse ? Theme.accent : Theme.textDim
            rotation: sh.folded ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        SmallButton {
            visible: sh.showAction
            x: 0; y: 28
            width: 80; height: 22
            label: sh.actionLabel
            onClicked: sh.action()
        }
    }

    // Header inside a card. Clicking it folds the Fold block below it.
    component SubHeader: Item {
        id: subh
        property string title: ""
        property string key: ""
        property string actionLabel: ""
        readonly property bool folded: page.isCollapsed(key)
        signal action()
        width: parent.width
        height: 22

        GroupLabel {
            id: subhTitle
            y: (22 - height) / 2
            text: subh.title
        }
        MouseArea {
            id: subhMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: page.toggleSection(subh.key)
        }
        Text {
            id: subhChev
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: (22 - implicitHeight) / 2
            text: "\uf077"
            font.family: Theme.iconFont
            font.pixelSize: Theme.textSizeBody
            color: subhMouse.containsMouse ? Theme.accent : Theme.textDim
            rotation: subh.folded ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
        }
        SmallButton {
            visible: subh.actionLabel !== "" && !subh.folded
            anchors.right: subhChev.left
            anchors.rightMargin: 12
            y: 0
            width: 70; height: 22
            label: subh.actionLabel
            onClicked: subh.action()
        }
    }

    // Holds the content of a card below its SubHeader and hides when that is folded.
    component Fold: Column {
        property string key: ""
        width: parent.width
        spacing: 8
        visible: !page.isCollapsed(key)
    }

    // Button with a cursor preview image on the left.
    component PreviewButton: Rectangle {
        id: pb
        property string label: ""
        property string theme: ""
        property bool current: false
        property bool buttonEnabled: true
        property bool deletable: false
        property bool confirming: false
        signal clicked()
        signal removeRequested()
        height: 32; radius: Theme.radius
        opacity: buttonEnabled ? 1.0 : 0.35
        color: current ? Theme.alpha(Theme.accent, 0.10) : (pbMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: 1
        border.color: current || pbMouse.containsMouse ? Theme.accent : Theme.border

        Row {
            anchors.centerIn: parent
            spacing: 8

            Item {
                width: 22; height: 22
                anchors.verticalCenter: parent.verticalCenter
                Image {
                    anchors.fill: parent
                    source: pb.theme !== "" ? page.previewSource(pb.theme) : ""
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, pb.width - 22 - 8 - 16 - (pb.deletable ? 64 : 0))
                elide: Text.ElideRight
                text: pb.label
                color: pb.current ? Theme.accent : Theme.text
                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
            }
        }

        MouseArea {
            id: pbMouse
            anchors.fill: parent; hoverEnabled: true
            enabled: pb.buttonEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.clicked()
        }

        // First click arms the delete, a second click within 3 s confirms it.
        Timer { id: pbArm; interval: 3000; onTriggered: pb.confirming = false }

        Text {
            visible: pb.deletable
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: pb.confirming ? "DELETE?" : "\u00d7"
            color: (pb.confirming || delMouse.containsMouse) ? "#ff5555" : Theme.textDim
            font.family: Theme.fontFamily
            font.pixelSize: pb.confirming ? Theme.textSizeBody : Theme.textSizeSection
            font.bold: true; font.letterSpacing: pb.confirming ? 1 : 0

            MouseArea {
                id: delMouse
                anchors.fill: parent; anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (pb.confirming) {
                        pb.confirming = false
                        pbArm.stop()
                        pb.removeRequested()
                    } else {
                        pb.confirming = true
                        pbArm.restart()
                    }
                }
            }
        }
    }

    // Like BarChoice, but every option is a PreviewButton (option id = theme folder name).
    component ThemeChoice: Item {
        id: tc
        property string label: ""
        property var options: []
        property string current: ""
        property var labels: ({})
        property var disabledOptions: []
        property int cols: 2
        signal picked(string v)

        width: parent.cellWidth ?? parent.width
        height: tcLabel.implicitHeight + 3 + tcFlow.implicitHeight
        opacity: enabled ? 1.0 : 0.4

        Text {
            id: tcLabel
            text: tc.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        Flow {
            id: tcFlow
            y: tcLabel.implicitHeight + 3
            width: parent.width
            spacing: 6

            Repeater {
                model: tc.options
                delegate: PreviewButton {
                    required property string modelData
                    width: Math.floor((tc.width - (tc.cols - 1) * 6) / tc.cols)
                    theme: modelData
                    label: tc.labels[modelData] ?? modelData.toUpperCase()
                    current: modelData === tc.current
                    buttonEnabled: tc.enabled && tc.disabledOptions.indexOf(modelData) < 0
                    deletable: buttonEnabled && modelData !== "Adwaita"
                    onClicked: tc.picked(modelData)
                    onRemoveRequested: page.removeCursorTheme(modelData)
                }
            }
        }
    }

    // ---------- UI ----------

    // Clicking anywhere outside a text field releases its keyboard focus.
    TapHandler {
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        grabPermissions: PointerHandler.ApprovesTakeOverByAnything
        onTapped: {
            if (trailHexInput.activeFocus) { trailHexInput.focus = false; page.searchFocusReleased() }
            else if (importInput.activeFocus) { importInput.focus = false; page.searchFocusReleased() }
            else if (searchInput.activeFocus) page.releaseSearchFocus()
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: page.marginLeft
        anchors.rightMargin: 0
        anchors.topMargin: page.marginTop
        anchors.bottomMargin: page.marginBottom
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            id: scrollBar
            implicitWidth: 8
            leftPadding: 4
            rightPadding: 0
            topPadding: 35
            bottomPadding: 8
            background: Rectangle { color: "transparent" }
            contentItem: Rectangle {
                implicitWidth: 4
                radius: width / 2
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3)
            }
        }

        Column {
            id: content
            width: flick.width - page.marginRight
            spacing: 8

            // ---------------- TITLE ----------------
            Item {
                width: parent.width; height: 26

                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: "INPUT"; color: Theme.text
                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeTitle; font.letterSpacing: 3
                }

                SmallButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: 130; height: 22
                    label: "RESET TO CONFIG"
                    onClicked: page.resetToConfig()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.border }

            // ---------------- MOUSE ----------------
            Column {
                id: secMouse
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "MOUSE"; key: "mouse" }

                Card {
                    Note {
                        visible: page.devicesKnown
                        text: page.pointerNames.length === 0
                              ? "NO MOUSE DETECTED"
                              : page.pointerNames.length + (page.pointerNames.length === 1 ? " DEVICE" : " DEVICES")
                    }

                    Cols {
                        OptSlider {
                            label: "SPEED"
                            optKey: "sensitivity"; snapZero: true
                            from: -1; to: 1; step: 0.01; decimals: 2
                        }
                        OptSlider {
                            label: "SCROLL SPEED"
                            optKey: "scroll_factor"
                            from: 0.1; to: 3; step: 0.01; decimals: 2; unit: "x"
                        }
                    }

                    BarChoice {
                        label: "ACCELERATION"
                        options: ["adaptive", "flat"]
                        current: page.settings["accel_profile"] === "flat" ? "flat" : "adaptive"
                        onPicked: v => page.setOption("accel_profile", v)
                    }

                    Cols {
                        ToggleRow {
                            label: "NATURAL SCROLL"
                            checked: page.settings["natural_scroll"] === true
                            onToggled: v => page.setOption("natural_scroll", v)
                        }
                        ToggleRow {
                            label: "LEFT-HANDED"
                            checked: page.settings["left_handed"] === true
                            onToggled: v => page.setOption("left_handed", v)
                        }
                    }
                }
            }

            // ---------------- KEYBOARD ----------------
            Column {
                id: secKeyboard
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "KEYBOARD"; key: "keyboard" }

                Card {
                    GroupLabel { text: "ACTIVE LAYOUTS (UP TO " + page.maxKbLayouts + ")" }

                    Flow {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: page.kbLayouts

                            delegate: Rectangle {
                                id: kbChip
                                required property var modelData
                                required property int index
                                property bool current: index === page.activeLayout
                                height: 26; radius: Theme.radius
                                width: chipRow.implicitWidth + 16
                                color: current ? Theme.alpha(Theme.accent, 0.10) : (chipMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
                                border.width: 1
                                border.color: current || chipMouse.containsMouse ? Theme.accent : Theme.border

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.switchKbLayout(kbChip.index)
                                }

                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: page.kbLabel(kbChip.modelData)
                                        color: kbChip.current ? Theme.accent : Theme.text
                                        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true
                                    }

                                    Text {
                                        visible: page.kbLayouts.length > 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "\u00d7"
                                        color: removeMouse.containsMouse ? Theme.accent : Theme.textDim
                                        font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeSection

                                        MouseArea {
                                            id: removeMouse
                                            anchors.fill: parent; anchors.margins: -4
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: page.removeKbLayout(kbChip.index)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Keybind hint. Clicking it also cycles to the next layout.
                    SmallButton {
                        visible: page.kbLayouts.length > 1
                        width: 260
                        label: "SWITCH LAYOUT  (" + page.switchKeybind + ")"
                        onClicked: page.cycleKbLayout()
                    }

                    Divider {}

                    GroupLabel { text: "ADD LAYOUT" }

                    Rectangle {
                        width: parent.width; height: 26; radius: Theme.radius
                        color: "#00000000"; border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accent : Theme.border

                        TextInput {
                            id: searchInput
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true; selectByMouse: true
                            color: Theme.text
                            selectionColor: Theme.accent
                            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                            onTextChanged: page.layoutQuery = text

                            // Esc leaves the field, hands focus back to the settings
                            // window and asks it to close. The key event can't bubble
                            // up on its own because the page isn't a child of the
                            // window's key handler, so it is signalled explicitly.
                            Keys.onEscapePressed: event => {
                                event.accepted = true
                                page.releaseSearchFocus()
                                page.closeRequested()
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            anchors.left: parent.left; anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "SEARCH LANGUAGE OR LAYOUT"
                            color: Theme.textFaint
                            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                        }
                    }

                    Rectangle {
                        width: parent.width; height: 150; radius: Theme.radius
                        color: "#00000000"; border.width: 1; border.color: Theme.border

                        ListView {
                            id: layoutList
                            anchors.fill: parent; anchors.margins: 1
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: page.filteredLayouts()

                            delegate: Rectangle {
                                id: layoutRow
                                required property var modelData
                                width: layoutList.width; height: 24
                                color: layoutMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000"

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: layoutRow.modelData.indent ? 24 : 8
                                    anchors.right: codeText.left; anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: layoutRow.modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }

                                Text {
                                    id: codeText
                                    anchors.right: parent.right; anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: layoutRow.modelData.code
                                    color: Theme.textDim
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                }

                                MouseArea {
                                    id: layoutMouse
                                    anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        page.releaseSearchFocus()
                                        page.addKbLayout(layoutRow.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---------------- CURSOR ----------------
            Column {
                id: secCursor
                width: parent.width; spacing: 6
                topPadding: 2

                SectionHeader { title: "CURSOR"; key: "cursor" }

                Card {
                    ThemeChoice {
                        label: "THEMES"
                        options: page.cursorThemeIds
                        labels: page.cursorThemeLabels
                        current: page.cursorTheme
                        disabledOptions: page.missingCursorThemes
                        onPicked: v => page.setCursorTheme(v)
                    }

                    Cols {
                        cols: 1
                        visible: page.fixableCursorThemes.indexOf(page.cursorTheme) >= 0
                        ToggleRow {
                            label: "ALWAYS THIS SHAPE (IGNORE HOVER)"
                            checked: page.cursorDotOnly
                            onToggled: v => page.setCursorDotOnly(v)
                        }
                    }

                    Cols {
                        cols: 1
                        BarSlider {
                            label: "SIZE"
                            from: 16; to: 64; step: 1; unit: " px"
                            value: page.cursorSize
                            onMoved: v => page.setCursorSize(Math.round(v))
                            onCommitted: v => page.setCursorSize(Math.round(v))
                        }
                    }

                    Note {
                        text: "Most cursor themes only ship a few bitmap sizes, so several slider steps can look identical."
                    }
                }

                Card {
                    SubHeader { title: "CURSOR THEMES"; key: "cursorThemes" }

                    Fold {
                    key: "cursorThemes"

                    GroupLabel { text: "INSTALL (ARCH / AUR)" }

                    Cols {
                        Repeater {
                            model: page.cursorCatalog
                            delegate: PreviewButton {
                                required property var modelData
                                readonly property bool have: page.installedThemes[modelData.theme] === true
                                theme: modelData.theme
                                width: parent.cellWidth
                                label: (have ? "● " : "+ ") + modelData.label
                                current: have
                                buttonEnabled: !pPkgInstall.running
                                deletable: have
                                onClicked: have ? page.setCursorTheme(modelData.theme) : page.installCursorPackage(modelData.pkg)
                                onRemoveRequested: page.removeCursorTheme(modelData.theme)
                            }
                        }
                    }

                    Note {
                        text: "Opens a terminal (" + page.installTerminal + ") running paru, yay or pacman so you can enter your password."
                    }

                    ThemeChoice {
                        visible: page.extraCursorThemes.length > 0
                        label: "OTHER INSTALLED THEMES"
                        options: page.extraCursorThemes
                        current: page.cursorTheme
                        onPicked: v => page.setCursorTheme(v)
                    }

                    Divider {}

                    GroupLabel { text: "IMPORT FROM FILE OR FOLDER" }

                    Row {
                        width: parent.width
                        spacing: 6

                        Rectangle {
                            width: parent.width - importBtn.width - parent.spacing
                            height: 26; radius: Theme.radius
                            color: "#00000000"; clip: true
                            border.width: 1
                            border.color: importInput.activeFocus ? Theme.accent : Theme.border

                            TextInput {
                                id: importInput
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true; selectByMouse: true
                                color: Theme.text
                                selectionColor: Theme.accent
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                onAccepted: page.importCursorTheme(text)
                                Keys.onEscapePressed: event => {
                                    event.accepted = true
                                    focus = false
                                    page.searchFocusReleased()
                                    page.closeRequested()
                                }
                            }

                            Text {
                                visible: importInput.text.length === 0
                                anchors.left: parent.left; anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: "~/Downloads/theme.tar.gz"
                                color: Theme.textFaint
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                            }
                        }

                        SmallButton {
                            id: importBtn
                            width: 90
                            label: pImport.running ? "..." : "IMPORT"
                            buttonEnabled: !pImport.running && importInput.text.trim() !== ""
                            onClicked: page.importCursorTheme(importInput.text)
                        }
                    }

                    Note {
                        text: "Paste the path to a theme folder or a .tar.gz / .tar.xz / .zip archive. It is copied to ~/.local/share/icons and then appears in the list above."
                    }
                    }
                }

                Card {
                    SubHeader {
                        title: "CURSOR TRAIL"; key: "trail"
                        actionLabel: "RESET"
                        onAction: page.resetTrail()
                    }

                    Fold {
                    key: "trail"

                    Cols {
                        ToggleRow {
                            label: "COMET TRAIL"; checked: Theme.trailEnabled
                            onToggled: v => Theme.setHub("trailEnabled", v)
                        }
                    }

                    BarChoice {
                        label: "COLOR"
                        options: page.trailModeOptions
                        labels: page.trailModeLabels
                        current: Theme.trailColorMode
                        onPicked: v => Theme.setHub("trailColorMode", v)
                    }

                    // custom hex (only in CUSTOM mode)
                    Item {
                        id: trailHexRow
                        visible: Theme.trailColorMode === "custom"
                        width: parent.width
                        height: trailHexLabel.implicitHeight + 3 + 26

                        Text {
                            id: trailHexLabel
                            text: "CUSTOM COLOR (RRGGBB)"
                            color: Theme.textDim
                            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
                        }

                        Row {
                            y: trailHexLabel.implicitHeight + 3
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                id: trailSwatch
                                width: 26; height: 26; radius: Theme.radius
                                color: Theme.trailColorHex
                                border.width: 1; border.color: Theme.border
                            }

                            Rectangle {
                                width: parent.width - trailSwatch.width - parent.spacing
                                height: 26; radius: Theme.radius
                                color: "#00000000"; clip: true
                                border.width: 1
                                border.color: trailHexInput.activeFocus ? Theme.accent
                                              : (/^#[0-9a-fA-F]{6}$/.test(trailHexInput.text) ? Theme.border : "#ff5555")

                                TextInput {
                                    id: trailHexInput
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true; selectByMouse: true
                                    maximumLength: 7
                                    text: Theme.trailColorHex
                                    color: Theme.text
                                    selectionColor: Theme.accent
                                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody

                                    onEditingFinished: {
                                        if (/^#[0-9a-fA-F]{6}$/.test(text)) Theme.setHub("trailColorHex", text.toLowerCase())
                                        else text = Theme.trailColorHex
                                        page.searchFocusReleased()
                                    }
                                    Keys.onEscapePressed: event => {
                                        event.accepted = true
                                        text = Theme.trailColorHex
                                        focus = false
                                        page.searchFocusReleased()
                                    }
                                }
                            }
                        }
                    }

                    Cols {
                        BarSlider {
                            label: "TAIL LENGTH"
                            from: 0.1; to: 1.5; step: 0.05; decimals: 2; unit: " s"
                            value: Theme.trailLength
                            onMoved: v => Theme.setHub("trailLength", page.round2(v))
                            onCommitted: v => Theme.setHub("trailLength", page.round2(v))
                        }
                        BarSlider {
                            label: "OPACITY"
                            from: 0.1; to: 1; step: 0.05; unit: "%"; displayScale: 100
                            value: Theme.trailOpacity
                            onMoved: v => Theme.setHub("trailOpacity", page.round2(v))
                            onCommitted: v => Theme.setHub("trailOpacity", page.round2(v))
                        }
                        BarSlider {
                            label: "THICKNESS"
                            from: 2; to: 16; step: 1; unit: " px"
                            value: Theme.trailWidth
                            onMoved: v => Theme.setHub("trailWidth", Math.round(v))
                            onCommitted: v => Theme.setHub("trailWidth", Math.round(v))
                        }
                    }
                    }
                }
            }

            // ---------------- TOUCHPAD ----------------
            Column {
                id: secTouchpad
                width: parent.width; spacing: 6
                topPadding: 2
                bottomPadding: 6

                SectionHeader { title: "TOUCHPAD"; key: "touchpad" }

                Card {
                    Note {
                        visible: page.devicesKnown
                        text: page.touchpadNames.length === 0 ? "NO TOUCHPAD DETECTED" : page.touchpadNames[0]
                    }

                    Cols {
                        cols: 1
                        OptSlider {
                            label: "SCROLL SPEED"
                            optKey: "touchpad.scroll_factor"
                            enabled: page.touchpadEnabled
                            from: 0.1; to: 3; step: 0.01; decimals: 2; unit: "x"
                        }
                    }

                    Cols {
                        Repeater {
                            model: page.touchpadToggles
                            delegate: ToggleRow {
                                required property var modelData
                                enabled: page.touchpadEnabled
                                label: modelData.label
                                checked: page.settings[modelData.key] === true
                                onToggled: v => page.setOption(modelData.key, v)
                            }
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        loadState()
        if (cursorSaved) applyCursor()
        pLayouts.running = true
        refreshInstalled()
        refresh()
    }
}