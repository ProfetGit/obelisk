pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth

// Quick toggles: network, Bluetooth, night light, do not disturb, keep awake.
// Desktop PC: no power-profile, battery or brightness controls on purpose.
Singleton {
    id: root

    // ---- network ----
    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? devices.find(d => d.type === DeviceType.Wired) ?? null
    readonly property var wifiNetwork: wifiDevice ? (wifiDevice.networks.values.find(n => n.connected) ?? null) : null
    readonly property bool wifiOn: Networking.wifiEnabled
    function toggleWifi() { Networking.wifiEnabled = !Networking.wifiEnabled; }

    // ---- bluetooth ----
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter?.enabled ?? false
    readonly property var btConnected: btAdapter ? btAdapter.devices.values.filter(d => d.connected) : []
    function toggleBluetooth() { if (btAdapter) btAdapter.enabled = !btAdapter.enabled; }

    // ---- night light (KWin) ----
    property bool nightLight: false
    function toggleNightLight() {
        nightLight = !nightLight;
        // --notify makes KWin pick the change up immediately.
        Quickshell.execDetached(["kwriteconfig6", "--notify", "--file", "kwinrc", "--group", "NightColor", "--key", "Active", String(nightLight)]);
    }

    // ---- do not disturb (our own notifications) ----
    readonly property bool dnd: Config.settings.dnd
    readonly property real dndUntil: Config.settings.dndUntil
    function toggleDnd() { setDnd(!Config.settings.dnd, 0); }
    // minutes: 0 = until turned off; -1 = until tomorrow 08:00.
    function setDnd(on, minutes) {
        let until = 0;
        if (on && minutes > 0) until = Date.now() + minutes * 60000;
        if (on && minutes === -1) { const t = new Date(); t.setDate(t.getDate() + 1); t.setHours(8, 0, 0, 0); until = t.getTime(); }
        Config.settings.dndUntil = until;
        Config.settings.dnd = on;
    }
    function dndLabel() {
        if (!dnd) return "Off";
        if (!dndUntil) return "On";
        return "Until " + Qt.formatTime(new Date(dndUntil), "HH:mm");
    }
    // Ends a timed Do not disturb.
    Timer {
        interval: 20000
        repeat: true
        running: Config.settings.dnd && Config.settings.dndUntil > 0
        triggeredOnStart: true
        onTriggered: if (Date.now() >= Config.settings.dndUntil) root.setDnd(false, 0)
    }

    // ---- wireless headset battery (e.g. Arctis), from /sys/class/power_supply ----
    property string headsetDir: ""
    property string headsetName: ""
    property int headsetBattery: -1
    FileView { id: hsCap; path: root.headsetDir ? root.headsetDir + "/capacity" : ""; blockLoading: true }
    FileView { id: hsName; path: root.headsetDir ? root.headsetDir + "/model_name" : ""; blockLoading: true }
    Process {
        command: ["sh", "-c", "for d in /sys/class/power_supply/*; do [ \"$(cat $d/scope 2>/dev/null)\" = Device ] && [ -f $d/capacity ] && echo $d && break; done"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.headsetDir = text.trim() }
    }
    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: root.headsetDir !== "" && !GameMode.sleeping
        onTriggered: {
            hsCap.reload();
            hsName.reload();
            const c = parseInt(hsCap.text());
            root.headsetBattery = isNaN(c) ? -1 : c;
            root.headsetName = hsName.text().trim();
        }
    }

    // ---- keep awake (bar window holds the idle inhibitor) ----
    property bool keepAwake: false

    // Read current states; called when the control center opens.
    function refresh() { readState.running = true; }
    Process {
        id: readState
        command: ["kreadconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.nightLight = text.trim() === "true";
            }
        }
    }
    Component.onCompleted: refresh()
}
