import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// Shared bar & desktop telemetry polling service — instantiated once in shell.qml
// so multi-monitor bars and desktop widgets share one poller per feed.
Item {
    id: root

    property bool active: true
    property string activePopupId: ""

    property int _resourcesOpenCount: 0
    property int _storageOpenCount: 0
    property int _bluetoothOpenCount: 0
    property int _wifiOpenCount: 0
    property int _batteryOpenCount: 0

    readonly property bool resourcesOpen: _resourcesOpenCount > 0 || activePopupId === "resources"
    readonly property bool storageOpen: _storageOpenCount > 0 || activePopupId === "storage"
    readonly property bool bluetoothOpen: _bluetoothOpenCount > 0 || activePopupId === "bluetooth"
    readonly property bool wifiOpen: _wifiOpenCount > 0 || activePopupId === "wifi"
    readonly property bool batteryOpen: _batteryOpenCount > 0 || activePopupId === "battery"

    function setPopupOpen(kind, open) {
        let delta = open ? 1 : -1;
        if (kind === "resources") _resourcesOpenCount = Math.max(0, _resourcesOpenCount + delta);
        else if (kind === "storage") _storageOpenCount = Math.max(0, _storageOpenCount + delta);
        else if (kind === "bluetooth") _bluetoothOpenCount = Math.max(0, _bluetoothOpenCount + delta);
        else if (kind === "wifi") _wifiOpenCount = Math.max(0, _wifiOpenCount + delta);
        else if (kind === "battery") _batteryOpenCount = Math.max(0, _batteryOpenCount + delta);
    }

    onActiveChanged: {
        if (active) {
            refreshResources();
            refreshStorage();
            refreshBluetooth();
            refreshWifi();
            refreshBattery();
        }
    }

    // System resources
    property int cpuPct: 0
    property int ramPct: 0
    property real ramUsed: 0.0
    property real ramTotal: 0.0
    property int tempC: 0
    property var topProcs: []
    property string resError: ""
    property var cpuHistory: []
    property double _lastCpuSample: 0
    property bool resAlert: false
    property int _hotPolls: 0
    property int _calmPolls: 0
    property string resAlertLabel: ""

    readonly property string _resAlertText: {
        if (root.cpuPct >= 85) return root.cpuPct + "%";
        if (root.ramPct >= 88) return "RAM " + root.ramPct + "%";
        return "";
    }

    function _countResPoll(load) {
        root._hotPolls = load ? root._hotPolls + 1 : 0;
        root._calmPolls = load ? 0 : root._calmPolls + 1;
        if (root._hotPolls >= 2) root.resAlert = true;
        else if (root._calmPolls >= 5) root.resAlert = false;

        if (!root.resAlert) root.resAlertLabel = "";
        else if (root._resAlertText !== "") root.resAlertLabel = root._resAlertText;
    }

    function refreshResources() {
        if (!resProc.running) resProc.running = true;
    }

    Process {
        id: resProc
        command: [Paths.bin + "hypr-resources"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) {
                    root._countResPoll(false);
                    return;
                }
                try {
                    let d = JSON.parse(txt);
                    root.resError = "";
                    root.cpuPct = d.cpu || 0;
                    root.ramPct = d.ram_pct || 0;
                    root.ramUsed = d.ram_used || 0;
                    root.ramTotal = d.ram_total || 0;
                    root.tempC = d.temp || 0;
                    if (Array.isArray(d.top_procs)) root.topProcs = d.top_procs;
                    if (Date.now() - root._lastCpuSample >= 5900) {
                        root._lastCpuSample = Date.now();
                        root.cpuHistory = root.cpuHistory.concat(root.cpuPct).slice(-40);
                    }
                    root._countResPoll(root.cpuPct >= 85 || root.ramPct >= 88);
                } catch (e) {
                    root.resError = "Could not parse system telemetry.";
                    root._countResPoll(false);
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.resError === "") {
                root.resError = "Telemetry service unavailable.";
            }
        }
    }

    Timer {
        interval: root.resourcesOpen ? 2000 : 6000
        running: root.active
        repeat: true
        onTriggered: root.refreshResources()
    }

    // Storage
    property var partitionsList: []
    property real rootUsedGb: 0.0
    property real rootTotalGb: 0.0
    property real rootFreeGb: 0.0
    property int rootPct: 0
    property int driveTempC: 0
    property string driveType: ""
    property real totalDiskGb: 0.0
    property string storageError: ""

    function refreshStorage() {
        if (!diskProc.running) diskProc.running = true;
    }

    Process {
        id: diskProc
        command: ["python3", Quickshell.shellPath("scripts/disk-partitions.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.storageError = d.error || "";
                    if (d.drive_temp_c !== undefined) root.driveTempC = d.drive_temp_c;
                    if (d.drive_type) root.driveType = d.drive_type;
                    if (d.total_disk_gb !== undefined) root.totalDiskGb = d.total_disk_gb;
                    if (d.root) {
                        root.rootUsedGb = d.root.used_gb || 0;
                        root.rootTotalGb = d.root.total_gb || 0;
                        root.rootFreeGb = d.root.free_gb || 0;
                        root.rootPct = d.root.pct || 0;
                    }
                    if (Array.isArray(d.partitions)) {
                        root.partitionsList = d.partitions;
                    }
                } catch (e) {
                    root.storageError = "Could not read disk telemetry.";
                }
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0 && root.storageError === "") {
                root.storageError = "Storage monitor failed to run.";
            }
        }
    }

    Timer {
        interval: root.storageOpen ? 10000 : 60000
        running: root.active
        repeat: true
        onTriggered: root.refreshStorage()
    }

    // Bluetooth
    property bool btPowered: false
    property bool btConnected: false
    property string btConnectedName: ""
    property string btConnectedMac: ""
    property int btConnectedBattery: -1
    property int btConnectedCount: 0
    property var btPairedDevices: []
    property string btStatusError: ""

    function refreshBluetooth() {
        if (!btProc.running) btProc.running = true;
    }

    Process {
        id: btProc
        command: [Paths.bin + "hypr-bluetooth", "status-json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (!out) return;
                try {
                    let data = JSON.parse(out);
                    root.btPowered = !!data.powered;
                    root.btConnected = !!data.connected;
                    root.btConnectedName = data.connected_name || "";
                    root.btConnectedMac = data.connected_mac || "";
                    root.btConnectedCount = data.connected_count || 0;
                    root.btStatusError = data.error || "";
                    root.btPairedDevices = (data.devices || []).sort((a, b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name));

                    root.btConnectedBattery = -1;
                    if (root.btConnected) {
                        for (let d of root.btPairedDevices) {
                            if (d.connected && (d.mac === root.btConnectedMac || d.name === root.btConnectedName)) {
                                root.btConnectedMac = d.mac;
                                if (d.battery >= 0) root.btConnectedBattery = d.battery;
                                break;
                            }
                        }
                    }
                } catch (e) {
                    root.btStatusError = "Could not parse Bluetooth status.";
                }
            }
        }
    }

    Timer {
        interval: root.bluetoothOpen ? 5000 : 15000
        running: root.active
        repeat: true
        onTriggered: root.refreshBluetooth()
    }

    // Wi-Fi
    property bool wifiConnected: false
    property bool wifiSystemConnecting: false
    property bool wifiRadioOn: true
    property string wifiSsid: "Disconnected"
    property string wifiBand: ""
    property string wifiLinkRate: ""
    property int wifiSignalPercent: 0
    property string wifiIp: "No IP"
    property string wifiDevice: "wlp0s20f3"
    property string wifiSecurity: "None"
    property var wifiNearby: []
    property string wifiError: ""

    function refreshWifi() {
        if (!wifiProc.running) wifiProc.running = true;
    }

    Process {
        id: wifiProc
        command: ["python3", Quickshell.shellPath("scripts/wifi-details.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (!raw) return;
                try {
                    let d = JSON.parse(raw);
                    root.wifiError = "";
                    root.wifiConnected = !!d.connected;
                    root.wifiSystemConnecting = !!d.connecting;
                    root.wifiRadioOn = d.radioOn !== undefined ? d.radioOn : true;
                    root.wifiSsid = d.ssid || "Disconnected";
                    root.wifiBand = d.band || "";
                    root.wifiLinkRate = d.rate || "";
                    root.wifiSignalPercent = d.signal || 0;
                    root.wifiIp = d.ip || "No IP";
                    root.wifiDevice = d.device || "wlp0s20f3";
                    root.wifiSecurity = d.security || "None";
                    root.wifiNearby = d.nearby || [];
                } catch (e) {
                    root.wifiError = "Could not parse Wi-Fi telemetry.";
                }
            }
        }
    }

    Timer {
        interval: root.wifiOpen ? 4000 : 15000
        running: root.active
        repeat: true
        onTriggered: root.refreshWifi()
    }

    // Battery
    property int batCapacity: 100
    property string batStatus: "Discharging"
    property int batCycleCount: 0
    property real batPowerNow: 0.0
    property real batHealthPct: 0.0
    property string batThresholds: ""
    property string batTimeStr: ""
    property string batProfile: "balanced"
    property string batError: ""

    function refreshBattery() {
        if (!batProc.running) batProc.running = true;
    }

    Process {
        id: batProc
        command: ["python3", Quickshell.shellPath("scripts/battery-details.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = text.trim();
                if (!txt) return;
                try {
                    let d = JSON.parse(txt);
                    root.batError = "";
                    if (d.capacity !== undefined && d.capacity > 0) root.batCapacity = d.capacity;
                    if (d.status) root.batStatus = d.status;
                    if (d.cycle_count !== undefined) root.batCycleCount = d.cycle_count;
                    if (d.power_now_w !== undefined) root.batPowerNow = d.power_now_w;
                    if (d.health_pct !== undefined) root.batHealthPct = d.health_pct;
                    if (d.thresholds) root.batThresholds = d.thresholds;
                    root.batTimeStr = d.time_str || "";
                    if (d.power_profile) root.batProfile = d.power_profile;
                } catch (e) {
                    root.batError = "Could not parse battery telemetry.";
                }
            }
        }
    }

    Timer {
        interval: root.batteryOpen ? 5000 : 30000
        running: root.active
        repeat: true
        onTriggered: root.refreshBattery()
    }
}
