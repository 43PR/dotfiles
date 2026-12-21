import qs.modules.osd
import qs.components
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.services

Item {
    id: page

    property real marginLeft: 0
    property real marginRight: 10
    readonly property int sideMargin: 20
    property real marginTop: 0
    property real marginBottom: 0
    property real labelWidth: 200   // kept for compatibility with callers; no longer used internally
    signal searchFocusReleased()
    signal closeRequested()
    // ---- Hub slider ranges ----
    readonly property real opacityMin: 0
    readonly property real opacityMax: 1.0
    readonly property real tiltMin: 0
    readonly property real tiltMax: 15
    readonly property real scaleMin: 0.6
    readonly property real scaleMax: 1
    readonly property real radiusMin: 0
    readonly property real radiusMax: 35
    // Border opacity stops at 10% so borders can't vanish completely by accident
    readonly property real borderOpacityMin: 0.1
    readonly property real borderOpacityMax: 1.0

    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    // ---- state lives in LookService; the page only forwards ----
    readonly property var look: LookService.look
    readonly property string animationMode: LookService.animationMode
    readonly property string effectsLevel: LookService.effectsLevel
    readonly property bool qsOpacityFollow: LookService.qsOpacityFollow
    readonly property bool gameMode: LookService.gameMode
    readonly property string currentProfile: LookService.currentProfile
    readonly property var availableProfiles: LookService.availableProfiles
    readonly property real blurAlphaCap: LookService.blurAlphaCap
    readonly property real effectiveBlurAlpha: LookService.effectiveBlurAlpha
    readonly property var variantSpecs: LookService.variantSpecs

    function round2(v) { return LookService.round2(v) }
    function optValue(variant, spec) { return LookService.optValue(variant, spec) }
    function normalizeHex(raw) { return LookService.normalizeHex(raw) }
    function hexToQt(h) { return LookService.hexToQt(h) }
    function setLook(k, v) { LookService.setLook(k, v) }
    function setBlurOpt(variant, spec, v) { LookService.setBlurOpt(variant, spec, v) }
    function setAnimationMode(m) { LookService.setAnimationMode(m) }
    function setEffectsLevel(l) { LookService.setEffectsLevel(l) }
    function setQsOpacityFollow(v) { LookService.setQsOpacityFollow(v) }
    function setGameMode(on) { LookService.setGameMode(on) }
    function setProfile(id) { LookService.setProfile(id) }
    function resetLook() { LookService.resetLook() }

    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"

    // Option lists (ids) + display labels, used by BarChoice
    readonly property var animationOptions: ["off", "auto", "on"]
    readonly property var effectsOptions: ["off", "moderate", "high"]
    readonly property var profileOptions: ["power-saver", "balanced", "performance"]
    readonly property var layoutOptions: ["dwindle", "scrolling", "master"]
    readonly property var borderStyleOptions: ["full", "corner"]
    readonly property var workspaceStyleOptions: ["slide", "slidefade", "slidevert", "slidefadevert"]
    // ids are the exact font family names (check with: fc-list : family | sort -u)
    readonly property var fontOptions: [
        "JetBrains Mono", "JetBrainsMono Nerd Font", "Iosevka Nerd Font", "Roboto Mono"
    ]
    readonly property var fontLabels: ({
        "JetBrains Mono": "JETBRAINS",
        "JetBrainsMono Nerd Font": "JETBRAINS NF",
        "Iosevka Nerd Font": "IOSEVKA NF",
        "Roboto Mono": "ROBOTO MONO"
    })
    readonly property var profileLabels: ({ "power-saver": "POWER SAVER", balanced: "BALANCED", performance: "PERFORMANCE" })
    readonly property var workspaceStyleLabels: ({ slide: "SLIDE", slidefade: "FADE", slidevert: "VERT", slidefadevert: "VERT FADE" })

    // Profiles the system can't provide are shown dimmed instead of hidden
    readonly property var unavailableProfiles: profileOptions.filter(p => availableProfiles.indexOf(p) < 0)

    // ---- Installable fonts (Arch repos / AUR) ----
    // family = exact font family name (what fc-list prints, and what Theme.fontFamily needs)
    property string installTerminal: "kitty"   // must accept "-e"

    readonly property var fontCatalog: [
        { label: "FIRA CODE",        pkg: "ttf-fira-code",          family: "Fira Code" },
        { label: "CASCADIA CODE",    pkg: "ttf-cascadia-code",      family: "Cascadia Code" },
        { label: "HACK",             pkg: "ttf-hack",               family: "Hack" },
        { label: "SOURCE CODE PRO",  pkg: "adobe-source-code-pro-fonts", family: "Source Code Pro" },
        { label: "IBM PLEX MONO",    pkg: "ttf-ibm-plex",           family: "IBM Plex Mono" },
        { label: "INTER",            pkg: "inter-font",             family: "Inter" },
        { label: "ROBOTO",           pkg: "ttf-roboto",             family: "Roboto" },
        { label: "UBUNTU",           pkg: "ttf-ubuntu-font-family", family: "Ubuntu" },
        { label: "FIRA CODE NF",     pkg: "ttf-firacode-nerd",      family: "FiraCode Nerd Font" },
        { label: "HACK NF",          pkg: "ttf-hack-nerd",          family: "Hack Nerd Font" },
        { label: "CASCADIA NF",      pkg: "ttf-cascadia-code-nerd", family: "CaskaydiaCove Nerd Font" },
        { label: "NOTO SANS",        pkg: "noto-fonts",             family: "Noto Sans" }
    ]

    property var installedFonts: ({})
    property bool fontsKnown: false

    // installed fonts first, each group keeps the catalog order
    readonly property var sortedFonts: {
        const have = [], missing = []
        for (const f of fontCatalog)
            (installedFonts[f.family] === true ? have : missing).push(f)
        return have.concat(missing)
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
                page.fontsKnown = true
            }
        }
    }

    function refreshFonts() { pFonts.running = true }

    // Runs paru/yay (or pacman) in a terminal so you can enter your password.
    Process {
        id: pFontInstall
        onExited: exitCode => page.refreshFonts()
    }

    function installFontPackage(pkg) {
        if (pFontInstall.running || !/^[A-Za-z0-9@._+-]+$/.test(pkg)) return
        const script =
            "h=$(command -v paru || command -v yay); "
            + "case \"$h\" in "
            + "*paru) \"$h\" -S --needed --skipreview \"$1\";; "
            + "*yay) \"$h\" -S --needed --answerclean None --answerdiff None --answeredit None --answerupgrade None \"$1\";; "
            + "*) sudo pacman -S --needed \"$1\";; esac; "
            + "echo; echo 'Press Enter to close'; read _"
        pFontInstall.command = [installTerminal, "-e", "sh", "-c", script, "sh", pkg]
        pFontInstall.running = true
    }

    // Blur variants (Hyprland 0.57+): option specs live in LookService.variantSpecs
    readonly property var blurVariantOptions: [
        "kawase", "acrylic", "aurora", "drops", "frost",
        "haze", "heat_shimmer", "ripple", "water"
    ]
    readonly property var blurVariantLabels: ({
        kawase: "KAWASE", acrylic: "ACRYLIC", aurora: "AURORA", drops: "DROPS",
        frost: "FROST", haze: "HAZE", heat_shimmer: "HEAT SHIMMER",
        ripple: "RIPPLE", water: "WATER"
    })
    readonly property var variantNotes: ({
        kawase: "Default Hyprland blur. Uses SIZE, PASSES and VIBRANCY above.",
        acrylic: "Frosted acrylic glass with refraction and a colour tint. Still uses the base blur options above.",
        aurora: "Aurora-like light streaks. Animated; speed 0 freezes it.",
        drops: "Rain on a window pane. Animated; speed 0 disables the animation.",
        frost: "Cracked ice. No extra options.",
        haze: "A diffused, pearlescent effect.",
        heat_shimmer: "A small shimmer with aberration. Animated; speed 0 disables it.",
        ripple: "Ripple on click. Reacts to clicks only.",
        water: "Ripple on a heightmap. Reacts to clicks and drags; each click keeps blurred surfaces redrawing for about 12 s."
    })

    readonly property var sliderSpecs: (variantSpecs[look.blurVariant] || []).filter(s => s.type !== "color")
    readonly property var colorSpecs: (variantSpecs[look.blurVariant] || []).filter(s => s.type === "color")

    // ------------------------------------------------------------------
    // Hub helpers (Theme.setHub persists to state/hub.json)
    // ------------------------------------------------------------------

    Process {
        id: stateDirProcess
        command: ["mkdir", "-p", page.stateDir]
    }
    Process {
        id: rofiSync
        command: ["python3", Quickshell.env("HOME") + "/.config/43pr/bin/theme.py", "apply"]
    }
    function syncRofiBorder(v) {
        rofiSync.environment = ({ BORDER_OPACITY: String(round2(v)) })
        if (!rofiSync.running) rofiSync.running = true
    }

    // ---- Background picture: file chooser (zenity or kdialog, whichever is installed) ----
    Process {
        id: pickProc
        command: ["sh", "-c",
            "if command -v zenity >/dev/null 2>&1; then "
            + "zenity --file-selection --title='Choose background picture' "
            + "--file-filter='Images | *.png *.jpg *.jpeg *.webp *.bmp *.gif' 2>/dev/null; "
            + "elif command -v kdialog >/dev/null 2>&1; then "
            + "kdialog --getopenfilename \"$HOME\" 'image/*' 2>/dev/null; "
            + "else echo 'no file chooser found (install zenity or kdialog), or type the path' >&2; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = page.cleanPath(text)
                if (p !== "") {
                    Theme.setHub("bgImagePath", p)
                    Theme.setHub("bgImageEnabled", true)
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("[hub] picture chooser:", text.trim())
        }
    }

    function pickImage() {
        if (!pickProc.running) pickProc.running = true
    }

    // Accepts a typed/pasted path: trims whitespace and surrounding quotes,
    // turns file:// URLs into plain paths, expands a leading ~.
    function cleanPath(raw) {
        let p = String(raw).trim().replace(/^["']|["']$/g, "")
        if (p.indexOf("file://") === 0) p = decodeURIComponent(p.substring(7))
        if (p === "~" || p.indexOf("~/") === 0) p = Quickshell.env("HOME") + p.substring(1)
        return p
    }
    // ---- shared kit (SettingsKit.qml) ----
    SettingsKit.FoldState { id: foldState; file: "appearance-page-ui.json" }
    // Settings.qml calls these on the page when you jump to a header from the search
    function isCollapsed(k) { return foldState.isCollapsed(k) }
    function toggleSection(k) { foldState.toggle(k) }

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
    component BarChoice: SettingsKit.BarChoice {}
    // ------------------------------------------------------------------
    // Reusable inline components (same pattern as BarPage)
    //
    // Controls size themselves from their parent: inside a `Cols` grid they
    // take one cell (parent.cellWidth), anywhere else they take the full width.
    // ------------------------------------------------------------------

    component BarSlider: ValueSlider {
        onEditFinished: page.searchFocusReleased()
        onEscapePressed: page.closeRequested()
    }

    // Font button: name on top, sample text below drawn in the font itself (once installed).
    component FontButton: Rectangle {
        id: fb
        property string label: ""
        property string family: ""
        property bool installed: false
        property bool current: false
        property bool buttonEnabled: true
        signal clicked()
        height: 48; radius: Theme.radius
        opacity: buttonEnabled ? 1.0 : 0.35
        color: current ? Theme.alpha(Theme.accent, 0.10) : (fbMouse.containsMouse ? Theme.alpha(Theme.accent, 0.08) : "#00000000")
        border.width: Theme.borderWidth
        border.color: current || fbMouse.containsMouse ? Theme.accent : Theme.border

        Column {
            anchors.centerIn: parent
            width: fb.width - 16
            spacing: 3

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: (fb.installed ? "● " : "+ ") + fb.label
                color: fb.current ? Theme.accent : Theme.text
                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.bold: true; font.letterSpacing: 1
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: fb.installed ? "Aa Bb 0123" : "not installed"
                color: fb.installed ? Theme.text : Theme.textFaint
                font.family: fb.installed ? fb.family : Theme.fontFamily
                font.pixelSize: fb.installed ? 15 : Theme.textSizeSmall
            }
        }

        MouseArea {
            id: fbMouse
            anchors.fill: parent; hoverEnabled: true
            enabled: fb.buttonEnabled
            cursorShape: Qt.PointingHandCursor
            onClicked: fb.clicked()
        }
    }

    // Label on top; colour swatch + hex text field below.
    // Accepts RRGGBB or RRGGBBAA (with or without # / 0x); emits "#rrggbbaa" when valid.
    component HexInput: Item {
        id: hx
        property string label: ""
        property string value: "#ffffffff"
        signal picked(string v)

        width: parent.cellWidth ?? parent.width
        height: hxLabel.implicitHeight + 3 + 26
        opacity: enabled ? 1.0 : 0.4

        // Keep the field in sync when the value changes from elsewhere (reset, variant switch).
        onValueChanged: hexField.text = hx.value

        Text {
            id: hxLabel
            width: parent.width
            elide: Text.ElideRight
            text: hx.label
            color: Theme.textDim
            font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody; font.letterSpacing: 1
        }

        Row {
            y: hxLabel.implicitHeight + 3
            width: parent.width
            spacing: 6

            Rectangle {
                id: swatch
                width: 26; height: 26; radius: Theme.radius
                color: page.hexToQt(hx.value)
                border.width: 1; border.color: Theme.border
            }

            Rectangle {
                width: parent.width - swatch.width - parent.spacing
                height: 26; radius: Theme.radius
                color: "#00000000"; clip: true
                border.width: 1
                border.color: hexField.activeFocus ? Theme.accent : Theme.border

                TextInput {
                    id: hexField
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true; selectByMouse: true
                    maximumLength: 12
                    enabled: hx.enabled
                    text: hx.value
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                    onEditingFinished: {
                        const n = page.normalizeHex(text)
                        if (n !== "") {
                            hx.picked(n)
                            text = n
                        } else {
                            text = hx.value
                        }
                    }
                }
            }
        }
    }

    // UI
    PageScroll {
        id: flick
        title: "APPEARANCE"

            // ---------------- PERFORMANCE ----------------
            Section {
                id: secPerf
                title: "PERFORMANCE"; key: "perf"

                Card {
                    Cols {
                        BarChoice {
                            label: "ANIMATIONS"
                            options: page.animationOptions
                            current: page.animationMode
                            onPicked: v => page.setAnimationMode(v)
                        }
                        BarChoice {
                            label: "BLUR & SHADOWS"
                            options: page.effectsOptions
                            current: page.effectsLevel
                            onPicked: v => page.setEffectsLevel(v)
                        }
                    }

                    BarChoice {
                        label: "POWER PROFILE"
                        options: page.profileOptions
                        labels: page.profileLabels
                        disabledOptions: page.unavailableProfiles
                        current: page.currentProfile
                        onPicked: v => page.setProfile(v)
                    }

                    Cols {
                        cols: 1
                        ToggleRow {
                            label: "GAME MODE"; checked: page.gameMode
                            onToggled: v => page.setGameMode(v)
                        }
                    }
                    Note {
                        text: "Game mode turns off animations, blur, shadows, rounding, gaps and borders."
                    }
                }
            }

            // ---------------- HUB ----------------
            Section {
                title: "HUB"; key: "hub"
                actionLabel: "RESET"
                onAction: Theme.resetHub()

                Card {
                    Cols {
                        BarSlider {
                            label: "BACKGROUND OPACITY"
                            from: page.opacityMin; to: page.opacityMax; step: 0.01
                            unit: "%"; displayScale: 100
                            value: Theme.bgAlpha
                            defaultValue: Theme._defaults.bgAlpha ?? NaN
                            onMoved: v => Theme.bgAlpha = v
                            onCommitted: v => Theme.setHub("bgAlpha", page.round2(v))
                        }
                        BarSlider {
                            label: "CORNER RADIUS"
                            from: page.radiusMin; to: page.radiusMax; step: 1; unit: " px"
                            value: Theme.radius
                            defaultValue: Theme._defaults.radius ?? NaN
                            onMoved: v => Theme.radius = Math.round(v)
                            onCommitted: v => Theme.setHub("radius", Math.round(v))
                        }
                        BarSlider {
                            label: "TILT STRENGTH"
                            from: page.tiltMin; to: page.tiltMax; step: 0.1; decimals: 1
                            value: Theme.tiltStrength
                            defaultValue: Theme._defaults.tiltStrength ?? NaN
                            onMoved: v => Theme.tiltStrength = v
                            onCommitted: v => Theme.setHub("tiltStrength", page.round2(v))
                        }
                        BarSlider {
                            label: "WINDOW SCALE"
                            from: page.scaleMin; to: page.scaleMax; step: 0.05
                            unit: "%"; displayScale: 100
                            value: Theme.settingsScale
                            defaultValue: Theme._defaults.settingsScale ?? NaN
                            onMoved: v => Theme.settingsScale = page.round2(v)
                            onCommitted: v => Theme.setHub("settingsScale", page.round2(v))
                        }
                        BarSlider {
                            label: "ACCENT COLOR OPACITY"
                            from: page.borderOpacityMin; to: page.borderOpacityMax; step: 0.05
                            unit: "%"; displayScale: 100
                            value: Theme.borderOpacity
                            defaultValue: Theme._defaults.borderOpacity ?? NaN
                            onMoved: v => Theme.borderOpacity = v
                            onCommitted: v => { Theme.setHub("borderOpacity", page.round2(v)); page.syncRofiBorder(v) }
                        }
                        BarSlider {
                            label: "BORDER WIDTH"
                            from: 1; to: 4; step: 1; unit: " px"
                            value: Theme.borderWidth
                            defaultValue: Theme._defaults.borderWidth ?? NaN
                            onMoved: v => Theme.borderWidth = Math.round(v)
                            onCommitted: v => Theme.setHub("borderWidth", Math.round(v))
                        }
                    }

                    BarChoice {
                        label: "FONT"
                        options: page.fontOptions
                        labels: page.fontLabels
                        maxCols: 4
                        current: Theme.fontFamily
                        onPicked: v => Theme.setHub("fontFamily", v)
                    }

                    Cols {
                        ToggleRow {
                            label: "SYNC OPACITY"; checked: page.qsOpacityFollow
                            onToggled: v => page.setQsOpacityFollow(v)
                        }
                        ToggleRow {
                            label: "WINDOW BORDER"; checked: Theme.settingsBorder
                            onToggled: v => Theme.setHub("settingsBorder", v)
                        }
                    }
                }
                Card {
                    SubHeader { title: "MORE FONTS (ARCH / AUR)"; key: "fonts" }

                    FoldBody {
                        open: !page.isCollapsed("fonts")

                        Cols {
                            Repeater {
                                model: page.sortedFonts
                                delegate: FontButton {
                                    required property var modelData
                                    readonly property bool have: page.installedFonts[modelData.family] === true
                                    width: parent.cellWidth
                                    label: modelData.label
                                    family: modelData.family
                                    installed: have
                                    current: Theme.fontFamily === modelData.family
                                    buttonEnabled: have || !pFontInstall.running
                                    onClicked: have
                                        ? Theme.setHub("fontFamily", modelData.family)
                                        : page.installFontPackage(modelData.pkg)
                                }
                            }
                        }

                        Note {
                            text: "Click a font that isn't installed to open a terminal (" + page.installTerminal
                                  + ") running paru, yay or pacman. Once installed, click it again to use it. "
                                  + "A font installed while Quickshell is running may need a Quickshell restart before it shows up."
                        }
                    }
                }
            }

            // ---------------- BACKGROUND IMAGE ----------------
            Section {
                id: secImage
                bottomPadding: 6

                title: "BACKGROUND IMAGE"; key: "image"

                Note {
                    visible: !page.isCollapsed("image") && Theme.bgAlpha > 0.9
                    text: "Lower BACKGROUND OPACITY above to see the picture."
                }

                Card {
                    Row {
                        width: parent.width; spacing: 6

                        SmallButton {
                            id: useBtn
                            width: 110
                            label: (Theme.bgImageEnabled ? "● " : "○ ") + "USE PICTURE"
                            current: Theme.bgImageEnabled
                            onClicked: Theme.setHub("bgImageEnabled", !Theme.bgImageEnabled)
                        }

                        Rectangle {
                            width: parent.width - parent.spacing * 2 - useBtn.width - browseBtn.width
                            height: 26; radius: Theme.radius
                            color: "#00000000"; clip: true
                            border.width: 1
                            border.color: pathInput.activeFocus ? Theme.accent : Theme.border

                            TextInput {
                                id: pathInput
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true; selectByMouse: true
                                text: Theme.bgImagePath
                                color: Theme.text
                                selectionColor: Theme.accent
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                                onEditingFinished: Theme.setHub("bgImagePath", page.cleanPath(text))
                            }

                            Text {
                                anchors.fill: parent; anchors.leftMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                visible: pathInput.text === "" && !pathInput.activeFocus
                                text: "/path/to/picture.jpg"
                                color: Theme.textFaint
                                font.family: Theme.fontFamily; font.pixelSize: Theme.textSizeBody
                            }
                        }

                        SmallButton {
                            id: browseBtn
                            width: 80
                            label: "BROWSE"
                            onClicked: page.pickImage()
                        }
                    }

                    Cols {
                        enabled: Theme.bgImageEnabled

                        BarSlider {
                            label: "IMAGE OPACITY"
                            from: 0; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImageOpacity
                            defaultValue: Theme._defaults.bgImageOpacity ?? NaN
                            onMoved: v => Theme.bgImageOpacity = v
                            onCommitted: v => Theme.setHub("bgImageOpacity", page.round2(v))
                        }
                        BarSlider {
                            label: "IMAGE ZOOM"
                            from: 0.5; to: 3; step: 0.05; unit: "%"; displayScale: 100
                            value: Theme.bgImageZoom
                            defaultValue: Theme._defaults.bgImageZoom ?? NaN
                            onMoved: v => Theme.bgImageZoom = v
                            onCommitted: v => Theme.setHub("bgImageZoom", page.round2(v))
                        }
                        BarSlider {
                            label: "FADE: TOP OPACITY"
                            from: 0; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImageFadeTop
                            defaultValue: Theme._defaults.bgImageFadeTop ?? NaN
                            onMoved: v => Theme.bgImageFadeTop = v
                            onCommitted: v => Theme.setHub("bgImageFadeTop", page.round2(v))
                        }
                        BarSlider {
                            label: "FADE: BOTTOM OPACITY"
                            from: 0; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImageFadeBottom
                            defaultValue: Theme._defaults.bgImageFadeBottom ?? NaN
                            onMoved: v => Theme.bgImageFadeBottom = v
                            onCommitted: v => Theme.setHub("bgImageFadeBottom", page.round2(v))
                        }
                        BarSlider {
                            label: "POSITION X"
                            from: -1; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImagePosX
                            defaultValue: Theme._defaults.bgImagePosX ?? NaN
                            onMoved: v => Theme.bgImagePosX = v
                            onCommitted: v => Theme.setHub("bgImagePosX", page.round2(v))
                        }
                        BarSlider {
                            label: "POSITION Y"
                            from: -1; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImagePosY
                            defaultValue: Theme._defaults.bgImagePosY ?? NaN
                            onMoved: v => Theme.bgImagePosY = v
                            onCommitted: v => Theme.setHub("bgImagePosY", page.round2(v))
                        }
                        BarSlider {
                            label: "IMAGE BLUR"
                            from: 0; to: 1; step: 0.01; unit: "%"; displayScale: 100
                            value: Theme.bgImageBlur
                            defaultValue: Theme._defaults.bgImageBlur ?? NaN
                            onMoved: v => Theme.bgImageBlur = v
                            onCommitted: v => Theme.setHub("bgImageBlur", page.round2(v))
                        }
                    }
                }
            }
            // ---------------- WINDOWS & GAPS ----------------
            Section {
                title: "WINDOWS & GAPS"; key: "windows"
                actionLabel: "RESET"
                onAction: page.resetLook()

                Card {
                    GroupLabel { text: "GAPS" }
                    Cols {
                        BarSlider {
                            label: "INNER"
                            from: 0; to: 40; step: 1; unit: " px"
                            value: page.look.gapsIn
                            defaultValue: LookService.lookDefaults.gapsIn ?? NaN
                            onMoved: v => page.setLook("gapsIn", v)
                        }
                        BarSlider {
                            label: "OUTER TOP"
                            from: 0; to: 60; step: 1; unit: " px"
                            value: page.look.gapsTop
                            defaultValue: LookService.lookDefaults.gapsTop ?? NaN
                            onMoved: v => page.setLook("gapsTop", v)
                        }
                        BarSlider {
                            label: "OUTER RIGHT"
                            from: 0; to: 60; step: 1; unit: " px"
                            value: page.look.gapsRight
                            defaultValue: LookService.lookDefaults.gapsRight ?? NaN
                            onMoved: v => page.setLook("gapsRight", v)
                        }
                        BarSlider {
                            label: "OUTER BOTTOM"
                            from: 0; to: 60; step: 1; unit: " px"
                            value: page.look.gapsBottom
                            defaultValue: LookService.lookDefaults.gapsBottom ?? NaN
                            onMoved: v => page.setLook("gapsBottom", v)
                        }
                        BarSlider {
                            label: "OUTER LEFT"
                            from: 0; to: 60; step: 1; unit: " px"
                            value: page.look.gapsLeft
                            defaultValue: LookService.lookDefaults.gapsLeft ?? NaN
                            onMoved: v => page.setLook("gapsLeft", v)
                        }
                    }

                    Divider {}

                    GroupLabel { text: "WINDOWS" }
                    Cols {
                        BarSlider {
                            label: "BORDER WIDTH"
                            from: 0; to: 8; step: 1; unit: " px"
                            value: page.look.borderSize
                            defaultValue: LookService.lookDefaults.borderSize ?? NaN
                            onMoved: v => page.setLook("borderSize", v)
                        }
                        BarSlider {
                            label: "ROUNDING"
                            from: 0; to: 30; step: 1; unit: " px"
                            value: page.look.rounding
                            defaultValue: LookService.lookDefaults.rounding ?? NaN
                            onMoved: v => page.setLook("rounding", v)
                        }
                        BarChoice {
                            label: "BORDER STYLE"
                            enabled: page.look.borderSize > 0
                            options: page.borderStyleOptions
                            current: Theme.hyprBorderStyle
                            onPicked: v => Theme.setHub("hyprBorderStyle", v)
                        }
                    }
                    Note {
                        visible: page.look.borderSize === 0
                        text: "Set BORDER WIDTH above 0 to see the border style."
                    }

                    Cols {
                        cols: 3
                        ToggleRow {
                            label: "RESIZE ON BORDER"; checked: page.look.resizeOnBorder
                            onToggled: v => page.setLook("resizeOnBorder", v)
                        }
                        ToggleRow {
                            label: "ALLOW TEARING"; checked: page.look.allowTearing
                            onToggled: v => page.setLook("allowTearing", v)
                        }
                        ToggleRow {
                            label: "EXPAND TEXTURES"; checked: page.look.expandUndersized
                            onToggled: v => page.setLook("expandUndersized", v)
                        }
                    }

                    BarChoice {
                        label: "LAYOUT"
                        options: page.layoutOptions
                        current: page.look.layout
                        onPicked: v => page.setLook("layout", v)
                    }
                }
            }
            // ---------------- ANIMATIONS ----------------
            Section {
                id: secAnim
                title: "ANIMATIONS & SPEED"; key: "anim"

                Card {
                    Cols {
                        BarSlider {
                            label: "WINDOWS"
                            from: 1; to: 20; step: 1
                            value: page.look.speedWindows
                            defaultValue: LookService.lookDefaults.speedWindows ?? NaN
                            onMoved: v => page.setLook("speedWindows", v)
                        }
                        BarSlider {
                            label: "BORDER"
                            from: 1; to: 20; step: 1
                            value: page.look.speedBorder
                            defaultValue: LookService.lookDefaults.speedBorder ?? NaN
                            onMoved: v => page.setLook("speedBorder", v)
                        }
                        BarSlider {
                            label: "FADE"
                            from: 1; to: 20; step: 1
                            value: page.look.speedFade
                            defaultValue: LookService.lookDefaults.speedFade ?? NaN
                            onMoved: v => page.setLook("speedFade", v)
                        }
                        BarSlider {
                            label: "WORKSPACES"
                            from: 1; to: 20; step: 1
                            value: page.look.speedWorkspaces
                            defaultValue: LookService.lookDefaults.speedWorkspaces ?? NaN
                            onMoved: v => page.setLook("speedWorkspaces", v)
                        }
                    }

                    BarChoice {
                        label: "WORKSPACE STYLE"
                        options: page.workspaceStyleOptions
                        labels: page.workspaceStyleLabels
                        current: page.look.workspaceStyle
                        onPicked: v => page.setLook("workspaceStyle", v)
                    }
                }
            }
            // ---------------- BLUR & SHADOWS ----------------
            Section {
                id: secBlur
                title: "BLUR & SHADOWS"; key: "blur"

                Note {
                    visible: !page.isCollapsed("blur") && page.effectsLevel === "off"
                    text: "Blur and shadows are switched off in PERFORMANCE; these options apply once they are on."
                }

                Card {
                    Cols {
                        enabled: page.effectsLevel !== "off"

                        BarSlider {
                            label: "BLUR SIZE"
                            from: 1; to: 20; step: 1
                            value: page.look.blurSize
                            defaultValue: LookService.lookDefaults.blurSize ?? NaN
                            onMoved: v => page.setLook("blurSize", v)
                        }
                        BarSlider {
                            label: "BLUR PASSES"
                            from: 1; to: 6; step: 1
                            value: page.look.blurPasses
                            defaultValue: LookService.lookDefaults.blurPasses ?? NaN
                            onMoved: v => page.setLook("blurPasses", v)
                        }
                        BarSlider {
                            label: "VIBRANCY"
                            from: 0; to: 1; step: 0.05; decimals: 2
                            value: page.look.blurVibrancy
                            defaultValue: LookService.lookDefaults.blurVibrancy ?? NaN
                            onMoved: v => page.setLook("blurVibrancy", v)
                        }
                        BarSlider {
                            label: "VIBRANCY DARKNESS"
                            from: 0; to: 1; step: 0.05; decimals: 2
                            value: page.look.blurVibrancyDarkness
                            defaultValue: LookService.lookDefaults.blurVibrancyDarkness ?? NaN
                            onMoved: v => page.setLook("blurVibrancyDarkness", v)
                        }
                        BarSlider {
                            label: "NOISE"
                            from: 0; to: 1; step: 0.005; decimals: 3
                            value: page.look.blurNoise
                            defaultValue: LookService.lookDefaults.blurNoise ?? NaN
                            onMoved: v => page.setLook("blurNoise", v)
                        }
                        BarSlider {
                            label: "CONTRAST"
                            from: 0; to: 2; step: 0.01; decimals: 2
                            value: page.look.blurContrast
                            defaultValue: LookService.lookDefaults.blurContrast ?? NaN
                            onMoved: v => page.setLook("blurContrast", v)
                        }
                        BarSlider {
                            label: "BRIGHTNESS"
                            from: 0; to: 2; step: 0.01; decimals: 2
                            value: page.look.blurBrightness
                            defaultValue: LookService.lookDefaults.blurBrightness ?? NaN
                            onMoved: v => page.setLook("blurBrightness", v)
                        }
                        BarSlider {
                            label: "SHADOW RANGE"
                            from: 0; to: 50; step: 1
                            value: page.look.shadowRange
                            defaultValue: LookService.lookDefaults.shadowRange ?? NaN
                            onMoved: v => page.setLook("shadowRange", v)
                        }
                        BarSlider {
                            label: "SHADOW POWER"
                            from: 1; to: 4; step: 1
                            value: page.look.shadowPower
                            defaultValue: LookService.lookDefaults.shadowPower ?? NaN
                            onMoved: v => page.setLook("shadowPower", v)
                        }
                    }

                    Cols {
                        enabled: page.effectsLevel !== "off"

                        ToggleRow {
                            label: "IGNORE OPACITY"; checked: page.look.blurIgnoreOpacity
                            onToggled: v => page.setLook("blurIgnoreOpacity", v)
                        }
                        ToggleRow {
                            label: "NEW OPTIMIZATIONS"; checked: page.look.blurNewOptimizations
                            onToggled: v => page.setLook("blurNewOptimizations", v)
                        }
                        ToggleRow {
                            label: "SPECIAL WORKSPACE"; checked: page.look.blurSpecial
                            onToggled: v => page.setLook("blurSpecial", v)
                        }
                        ToggleRow {
                            label: "BLUR POPUPS"; checked: page.look.blurPopups
                            onToggled: v => page.setLook("blurPopups", v)
                        }
                    }

                    Divider {}

                    // ---- Blur variant (Hyprland 0.57+) ----
                    GroupLabel { text: "BLUR STYLE" }

                    BarChoice {
                        enabled: page.effectsLevel !== "off"
                        label: "VARIANT"
                        options: page.blurVariantOptions
                        labels: page.blurVariantLabels
                        maxCols: 4
                        current: page.look.blurVariant
                        onPicked: v => page.setLook("blurVariant", v)
                    }

                    Note {
                        text: (page.variantNotes[page.look.blurVariant] ?? "")
                            + (page.look.blurVariant !== "kawase"
                                ? " Non-default styles can significantly increase GPU and CPU usage, animated ones the most."
                                : "")
                    }

                    Cols {
                        enabled: page.effectsLevel !== "off"

                        ToggleRow {
                            label: "PROPORTIONAL BLUR"; checked: page.look.blurProportional
                            onToggled: v => page.setLook("blurProportional", v)
                        }
                    }
                    Note {
                        visible: page.look.blurProportional
                        text: "Blur strength follows each pixel's opacity (render:use_shader_blur_blend is enabled for you). It can weaken blur on low-opacity panels, so check PANEL BLUR THRESHOLD below."
                    }

                    // Sliders for the selected variant
                    Cols {
                        visible: page.sliderSpecs.length > 0
                        enabled: page.effectsLevel !== "off"

                        Repeater {
                            model: page.sliderSpecs
                            delegate: BarSlider {
                                required property var modelData
                                label: modelData.label
                                from: modelData.from; to: modelData.to; step: modelData.step
                                decimals: modelData.dec; unit: modelData.unit
                                defaultValue: modelData.def
                                value: page.optValue(page.look.blurVariant, modelData)
                                onMoved: v => page.setBlurOpt(page.look.blurVariant, modelData, v)
                            }
                        }
                    }

                    // Colour options for the selected variant (hex text input)
                    Cols {
                        visible: page.colorSpecs.length > 0
                        enabled: page.effectsLevel !== "off"

                        Repeater {
                            model: page.colorSpecs
                            delegate: HexInput {
                                required property var modelData
                                label: modelData.label
                                value: page.optValue(page.look.blurVariant, modelData)
                                onPicked: v => page.setBlurOpt(page.look.blurVariant, modelData, v)
                            }
                        }
                    }

                    Divider {}

                    Cols {
                        enabled: page.effectsLevel !== "off"

                        ToggleRow {
                            label: "BLUR PANELS"; checked: page.look.blurLayers
                            onToggled: v => page.setLook("blurLayers", v)
                        }
                        BarSlider {
                            label: "PANEL BLUR THRESHOLD"
                            enabled: page.look.blurLayers
                            from: 0; to: page.blurAlphaCap; step: 0.05; decimals: 2
                            value: page.effectiveBlurAlpha
                            onMoved: v => page.setLook("blurLayerAlpha", v)
                        }
                    }
                }
            }
    }

    Component.onCompleted: {
        stateDirProcess.running = true
        refreshFonts()
    }
}