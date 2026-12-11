import qs.osd
import qs.components
import qs
import Quickshell
import Quickshell.Io

Scope {
    id: host
    property bool wantLoaded: false
    property string pending: ""

    function run(action) {
        if (loader.item) { loader.item.dispatch(action); return }
        if (action === "unlock") return          // nothing loaded, nothing to unlock
        pending = action
        wantLoaded = true
    }

    LazyLoader {
        id: loader
        active: host.wantLoaded
        Lock {
            startAction: host.pending
            onIdle: { host.wantLoaded = false; host.pending = "" }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { host.run("lock") }
        function unlock(): void { host.run("unlock") }
        function toggle(): void { host.run("toggle") }
        function preview(): void { host.run("preview") }
        function settings(): void { host.run("settings") }
    }
}
