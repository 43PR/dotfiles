//@ pragma UseQApplication
import qs.osd
import qs.components
import qs
import QtQuick
import Quickshell
import qs.colorpicker
import qs.services
import qs.modules.bar
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notes
import qs.modules.powermenu
import qs.modules.settings
import qs.modules.sidepanel

ShellRoot {
    Component.onCompleted: LookService.start()
    VolumeOsd {}
    MediaOsd {}
    LyricsOsd {}
    SystemOsd {}
    SettingsWindow {}
    RecorderOSD {}
    PowerMenu {}
    Bar { edge: "top" }
    Bar { edge: "right" }
    Bar { edge: "bottom" }
    Bar { edge: "left" }
    SidePanel {}
    Todo {}
    Notifications {}
    ColorPicker {}
    DisplayGuard {}
    LockHost {}
    CursorTrail {}
    AppLauncher {}
}
