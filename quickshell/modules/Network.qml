import QtQuick
import Quickshell.Io
import ".."

Module {
    id: root

    readonly property var signalIcons: [Icons.wifiZero, Icons.wifiLow, Icons.wifiHigh, Icons.wifi]

    property string ifname: ""
    property string type: ""
    property string ssid: ""
    property int signalStrength: 0
    property bool showRates: false

    property real downRate: 0
    property real upRate: 0
    property var lastBytes: null

    function humanRate(bytesPerSec) {
        const units = ["B", "KB", "MB", "GB"];
        let i = 0;
        while (bytesPerSec >= 1000 && i < units.length - 1) {
            bytesPerSec /= 1000;
            i++;
        }
        return `${bytesPerSec.toFixed(i === 0 ? 0 : 1)}${units[i]}/s`;
    }

    icon: {
        if (showRates)
            return "";
        if (ifname === "")
            return Icons.wifiOff;
        if (type === "wifi")
            return signalIcons[Math.min(3, Math.floor(signalStrength / 25))];
        return Icons.ethernet;
    }
    text: {
        if (showRates)
            return `↓${humanRate(downRate)} ↑${humanRate(upRate)}`;
        if (ifname === "")
            return "";
        return type === "wifi" ? ssid : ifname;
    }

    clickable: true
    onClicked: showRates = !showRates

    // First connected non-loopback device, preferring ethernet/wifi.
    Process {
        id: deviceProc
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let found = null;
                for (const line of text.trim().split("\n")) {
                    const [dev, type, state, conn] = line.split(":");
                    if (state === "connected" && (type === "ethernet" || type === "wifi")) {
                        found = { dev, type, conn };
                        break;
                    }
                }
                root.ifname = found?.dev ?? "";
                root.type = found?.type ?? "";
                root.ssid = found?.conn ?? "";
                if (root.type === "wifi")
                    wifiProc.running = true;
            }
        }
    }

    Process {
        id: wifiProc
        command: ["nmcli", "-t", "-f", "IN-USE,SIGNAL,SSID", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.trim().split("\n")) {
                    const [inUse, signal, ...ssid] = line.split(":");
                    if (inUse === "*") {
                        root.signalStrength = parseInt(signal);
                        root.ssid = ssid.join(":");
                    }
                }
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: deviceProc.running = true
    }

    FileView {
        id: netDev
        path: "/proc/net/dev"
        blockLoading: true
    }

    Timer {
        interval: 2000
        running: root.ifname !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            netDev.reload();
            const line = netDev.text().split("\n").find(l => l.trim().startsWith(root.ifname + ":"));
            if (!line)
                return;
            const f = line.split(":")[1].trim().split(/\s+/);
            const now = { rx: Number(f[0]), tx: Number(f[8]), t: Date.now() };
            const last = root.lastBytes;
            if (last) {
                const dt = (now.t - last.t) / 1000;
                root.downRate = (now.rx - last.rx) / dt;
                root.upRate = (now.tx - last.tx) / dt;
            }
            root.lastBytes = now;
        }
    }
}
