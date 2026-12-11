import Quickshell
import Quickshell.Io
import QtQuick

// Notification startup housekeeping only.
//
// The popup settings now live in Settings > Widgets > Notifications
// (WidgetsPage.qml), which edits
//     ~/.config/quickshell/state/notifications-state.json
// directly. The popup itself (with the copy icon) lives in SidePanel.
//
// This file only makes sure the state folder exists and clears a stale
// "preview pinned" flag after a crash or reload, so popups can't stay stuck
// on screen.
Scope {
    id: root

    FileView {
        id: uiFlag
        path: Quickshell.env("HOME") + "/.config/quickshell/state/notifications-ui.json"
        printErrors: false
    }

    Process {
        running: true
        command: ["mkdir", "-p", Quickshell.env("HOME") + "/.config/quickshell/state"]
        onExited: uiFlag.setText('{"open":false}')
    }
}