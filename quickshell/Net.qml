pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Active connection and throughput, from nmcli and /proc/net/dev.
Singleton {
    id: root

    property string ifname: ""
    property string type: ""
    property string name: ""
    property int signalStrength: 0
    property real downRate: 0
    property real upRate: 0
    property var lastBytes: null

    readonly property bool connected: ifname !== ""
    readonly property string icon: !connected ? Icons.wifiOff : type === "wifi" ? [Icons.wifiZero, Icons.wifiLow, Icons.wifiHigh, Icons.wifi][Math.min(3, Math.floor(signalStrength / 25))] : Icons.ethernet

    function humanRate(bytesPerSec) {
        const units = ["B", "KB", "MB", "GB"];
        let i = 0;
        while (bytesPerSec >= 1000 && i < units.length - 1) {
            bytesPerSec /= 1000;
            i++;
        }
        return `${bytesPerSec.toFixed(i === 0 ? 0 : 1)}${units[i]}/s`;
    }

    // First connected ethernet or wifi device.
    Process {
        id: deviceProc
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let found = null;
                for (const line of text.trim().split("\n")) {
                    const [dev, type, state, ...conn] = line.split(":");
                    if (state === "connected" && (type === "ethernet" || type === "wifi")) {
                        found = { dev, type, conn: conn.join(":") };
                        break;
                    }
                }
                if (found?.dev !== root.ifname)
                    root.lastBytes = null;
                root.ifname = found?.dev ?? "";
                root.type = found?.type ?? "";
                root.name = found?.conn ?? "";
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
                        root.name = ssid.join(":");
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
        running: root.connected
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
