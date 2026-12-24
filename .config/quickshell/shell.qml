//@ pragma UseQApplication
import qs.modules.osd
import qs.components
import QtQuick
import Quickshell
import qs.modules.colorpicker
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
    ClockOsd {}
    DateOsd {}
    WeatherOsd {}
    VisualizerOsd {}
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
