pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter ? adapter.enabled : false
    readonly property string stateDir: Quickshell.env("HOME") + "/.config/quickshell/state"
    readonly property string statePath: stateDir + "/bluetooth-state.json"
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool btSink: !!(sink && sink.name && sink.name.indexOf("bluez") >= 0)

    property var removingDevices: ({})
    property int removalHideDurationMs: 10000
    property var rememberedDevices: []
    property var deviceVolumes: ({})
    property var reconnectBackoff: ({})   // address -> { next: ms timestamp, delay: ms, tries: n }
    property var lastUsed: ({})           // address -> ms timestamp
    property var connectedSeen: ({})      // address -> true while connected (not saved)
    property bool stateLoaded: false
    property bool reconnectPaused: false
    property string trackedSink: ""
    property real settleUntil: 0
    property int settleMs: 6000
    property int reconnectMaxTries: 4

    // ---- pairing -----------------------------------------------------------
    property string pairingAddress: ""
    property real pairingStartedAt: 0
    signal pairingFinished(string name, bool ok)

    // true while any device is pairing or connecting
    readonly property bool linkBusy: {
        if (root.pairingAddress !== "")
            return true
        var devs = root.deviceList()
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].pairing || devs[i].state === BluetoothDeviceState.Connecting)
                return true
        }
        return false
    }

    function isPaired(dev) {
        return !!dev && (dev.paired || dev.bonded)
    }

    function pairDevice(dev) {
        if (!dev || !root.adapter || root.pairingAddress !== "")
            return false
        root.pairingAddress = dev.address
        root.pairingStartedAt = Date.now()
        root.adapter.discovering = false
        dev.pair()
        return true
    }

    // Lives here so pairing still completes if the settings page is closed.
    Timer {
        interval: 500
        repeat: true
        running: root.pairingAddress !== ""
        onTriggered: {
            var devs = root.deviceList()
            var d = null
            for (var i = 0; i < devs.length; i++) {
                if (devs[i].address === root.pairingAddress)
                    d = devs[i]
            }
            if (!d) {
                root.pairingAddress = ""
                return
            }

            var elapsed = Date.now() - root.pairingStartedAt
            if (d.pairing) {
                if (elapsed > 60000 || !root.powered)
                    d.cancelPair()
                return
            }

            var ok = root.isPaired(d)
            if (!ok && elapsed < 3000)
                return

            root.pairingAddress = ""
            if (ok) {
                d.trusted = true
                if (d.state === BluetoothDeviceState.Disconnected && !root.reconnectPaused)
                    d.connect()
            }
            root.pairingFinished(d.name || d.address, ok)
        }
    }
    // ---- persisted power state (single source of truth) -------------------
    property string wantPower: ""         // "on" | "off" | "" (unknown / never set)
    property bool powerRestored: false
    property real offGuardUntil: 0

    onBtSinkChanged: if (!btSink) trackedSink = ""
    onAdapterChanged: restorePower()

    // Referenced from QuickActions at shell startup so this singleton
    // (and its timers) exist before any settings page is opened.
    function init() {}

    Process {
        command: ["mkdir", "-p", root.stateDir]
        running: true
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    FileView {
        id: stateFile
        path: root.statePath
        printErrors: false
        onLoaded: root.loadState()
        onLoadFailed: error => {
            root.stateLoaded = true
            root.restorePower()
        }
    }

    function deviceList() {
        if (!root.adapter || !root.adapter.devices)
            return []
        var d = root.adapter.devices
        return d.values !== undefined ? d.values : d
    }

    function loadState() {
        var text = stateFile.text()
        if (text) {
            try {
                var s = JSON.parse(text)
                if (s && typeof s === "object") {
                    if (s.removing && typeof s.removing === "object")
                        root.removingDevices = s.removing
                    if (Array.isArray(s.devices))
                        root.rememberedDevices = s.devices.filter(function (a) { return typeof a === "string" })
                    if (s.volumes && typeof s.volumes === "object")
                        root.deviceVolumes = s.volumes
                    if (s.lastUsed && typeof s.lastUsed === "object")
                        root.lastUsed = s.lastUsed
                    if (s.power === "on" || s.power === "off")
                        root.wantPower = s.power
                }
            } catch (error) {
                console.warn("bluetooth: could not read saved state:", error)
            }
        }
        root.stateLoaded = true
        root.pruneRemovingDevices()
        root.restorePower()
    }

    function saveState() {
        if (!root.stateLoaded)
            return
        saveTimer.restart()
    }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: stateFile.setText(JSON.stringify({
            removing: root.removingDevices,
            devices: root.rememberedDevices,
            volumes: root.deviceVolumes,
            lastUsed: root.lastUsed,
            power: root.wantPower
        }))
    }

    // ---- power: used by BOTH the quick actions menu and the settings page --
    function restorePower() {
        if (root.powerRestored || !root.stateLoaded || !root.adapter)
            return
        root.powerRestored = true

        if (root.wantPower === "off") {
            root.reconnectPaused = true
            root.offGuardUntil = Date.now() + 8000
            guardTimer.restart()
            root.adapter.enabled = false
        } else if (root.wantPower === "on") {
            root.reconnectPaused = false
            root.adapter.enabled = true
        }
    }

    function setPower(on) {
        if (!root.adapter)
            return

        root.wantPower = on ? "on" : "off"
        root.reconnectPaused = !on
        root.saveState()

        if (on) {
            powerOffTimer.stop()
            root.adapter.enabled = true
            return
        }

        root.adapter.discovering = false

        // disconnect devices first, then power off
        var devs = root.deviceList()
        for (var i = 0; i < devs.length; i++) {
            var s = devs[i].state
            if (s === BluetoothDeviceState.Connected || s === BluetoothDeviceState.Connecting)
                devs[i].disconnect()
        }
        powerOffTimer.restart()
    }

    function togglePower() {
        if (root.adapter)
            root.setPower(!root.adapter.enabled)
    }

    Timer {
        id: guardTimer
        interval: 1500
        onTriggered: {
            if (root.adapter && root.wantPower === "off" && root.adapter.enabled)
                root.adapter.enabled = false
        }
    }

    Timer {
        id: powerOffTimer
        interval: 800
        onTriggered: {
            if (root.adapter && root.wantPower === "off")
                root.adapter.enabled = false
        }
    }

    // ---- remembered devices ------------------------------------------------
    function remember(address) {
        if (!address || root.rememberedDevices.indexOf(address) >= 0)
            return
        var list = root.rememberedDevices.slice()
        list.push(address)
        root.rememberedDevices = list
        root.saveState()
    }

    function forget(address) {
        var i = root.rememberedDevices.indexOf(address)
        if (i < 0)
            return
        var list = root.rememberedDevices.slice()
        list.splice(i, 1)
        root.rememberedDevices = list
        root.saveState()
    }

    function markRemoved(dev) {
        if (!dev)
            return
        var key = dev.address || dev.name || ""
        if (!key)
            return
        var updated = Object.assign({}, root.removingDevices)
        updated[key] = Date.now()
        root.removingDevices = updated
        root.forget(dev.address)
        if (dev.address && root.lastUsed[dev.address] !== undefined) {
            var used = Object.assign({}, root.lastUsed)
            delete used[dev.address]
            root.lastUsed = used
        }
        if (dev.address && root.deviceVolumes[dev.address] !== undefined) {
            var vols = Object.assign({}, root.deviceVolumes)
            delete vols[dev.address]
            root.deviceVolumes = vols
        }
        root.saveState()
    }

    function syncConnected() {
        if (!root.stateLoaded)
            return
        var devs = root.deviceList()
        var used = Object.assign({}, root.lastUsed)
        var changed = false
        for (var i = 0; i < devs.length; i++) {
            var a = devs[i].address
            if (!a || root.removingDevices[a])
                continue
            var connected = devs[i].state === BluetoothDeviceState.Connected
            if (connected)
                root.remember(a)

            // stamp only on connect / disconnect, not on every tick
            if (connected !== !!root.connectedSeen[a]) {
                root.connectedSeen[a] = connected
                used[a] = Date.now()
                changed = true
            }
        }
        if (changed) {
            root.lastUsed = used
            root.saveState()
        }
    }

    function reconnectRemembered() {
        if (!root.stateLoaded || !root.adapter || !root.powered || root.reconnectPaused || root.pairingAddress !== "")
            return
        var now = Date.now()
        var devs = root.deviceList()
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i]
            if (!d.address || root.rememberedDevices.indexOf(d.address) < 0)
                continue
            if (d.state === BluetoothDeviceState.Connected) {
                delete root.reconnectBackoff[d.address]
                continue
            }
            if (root.removingDevices[d.address])
                continue
            if (d.pairing)
                continue
            if (d.state !== BluetoothDeviceState.Disconnected)
                continue
            var b = root.reconnectBackoff[d.address]
            if (b && b.tries >= root.reconnectMaxTries)
                continue                      // gave up; wait for manual connect / adapter toggle
            if (b && now < b.next)
                continue
            var delay = b ? Math.min(b.delay * 2, 60000) : 10000
            root.reconnectBackoff[d.address] = {
                next: now + delay,
                delay: delay,
                tries: (b ? b.tries : 0) + 1
            }
            if (root.isPaired(d))
                d.trusted = true
            d.connect()
        }
    }

    function pruneRemovingDevices() {
        var now = Date.now()
        var present = ({})
        var devs = root.deviceList()

        for (var i = 0; i < devs.length; i++) {
            var key = devs[i].address || devs[i].name || ""
            if (key) present[key] = true
        }

        var updated = {}
        var changed = false

        for (var k in root.removingDevices) {
            var ts = root.removingDevices[k]
            if (present[k] && (now - ts) <= root.removalHideDurationMs)
                updated[k] = ts
            else
                changed = true
        }

        if (changed) {
            root.removingDevices = updated
            root.saveState()
        }
    }

    // ---- per-device volume memory -----------------------------------------
    function sinkAddressFor(node) {
        if (!node || !node.name || node.name.indexOf("bluez") < 0)
            return ""
        var name = node.name.toUpperCase()
        var devs = root.deviceList()
        for (var i = 0; i < devs.length; i++) {
            var a = devs[i].address
            if (a && name.indexOf(a.toUpperCase().replace(/:/g, "_")) >= 0)
                return a
        }
        return ""
    }

    function volumeTick() {
        if (!root.stateLoaded)
            return

        var node = root.sink
        var addr = root.sinkAddressFor(node)

        if (!node || !node.audio || addr === "") {
            root.trackedSink = ""
            return
        }

        if (root.trackedSink !== node.name) {
            root.trackedSink = node.name
            root.settleUntil = Date.now() + root.settleMs
        }

        var saved = root.deviceVolumes[addr]
        var current = node.audio.volume

        if (Date.now() < root.settleUntil) {
            if (typeof saved === "number" && Math.abs(current - saved) > 0.005)
                node.audio.volume = Math.max(0, Math.min(1.0, saved))
            return
        }

        var v = Math.round(current * 100) / 100
        if (saved === v)
            return

        var updated = Object.assign({}, root.deviceVolumes)
        updated[addr] = v
        root.deviceVolumes = updated
        root.saveState()
    }

    Timer {
        interval: 250
        running: root.stateLoaded && root.btSink
        repeat: true
        onTriggered: root.volumeTick()
    }

    Timer {
        interval: 5000
        running: root.stateLoaded && root.powered && !root.reconnectPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reconnectRemembered()
    }

    Timer {
        interval: 2000
        running: root.stateLoaded
        repeat: true
        onTriggered: {
            root.pruneRemovingDevices()
            root.syncConnected()
        }
    }

    Connections {
        target: root.adapter
        function onEnabledChanged() {
            root.reconnectBackoff = ({})
            if (root.adapter && root.adapter.enabled
                    && root.wantPower === "off" && Date.now() < root.offGuardUntil) {
                root.adapter.enabled = false
                return
            }
            if (root.adapter && root.adapter.enabled && root.wantPower !== "off")
                root.reconnectPaused = false
            root.reconnectRemembered()
        }
    }
}