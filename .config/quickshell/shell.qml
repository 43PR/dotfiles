//@ pragma UseQApplication
import qs.osd
import qs.components
import qs
import QtQuick
import Quickshell
import "colorpicker"
import "services"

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
