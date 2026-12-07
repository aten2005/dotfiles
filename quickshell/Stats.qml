pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// CPU, memory and CPU temperature, polled from /proc and hwmon.
Singleton {
    id: root

    readonly property int criticalTemp: 80

    property int cpu: 0
    property int memory: 0
    property int celsius: 0
    property string sensorPath: ""
    readonly property bool hot: sensorPath !== "" && celsius >= criticalTemp

    property var lastCpu: null

    FileView {
        id: stat
        path: "/proc/stat"
        blockLoading: true
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        blockLoading: true
    }

    // hwmon numbering isn't stable across boots, so locate the CPU sensor by name.
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in coretemp|k10temp|zenpower|cpu_thermal) echo $h/temp1_input; exit;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: root.sensorPath = text.trim()
        }
    }

    FileView {
        id: sensor
        path: root.sensorPath
        blockLoading: true
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4];
            const total = f.reduce((a, b) => a + b, 0);
            if (root.lastCpu && total > root.lastCpu.total)
                root.cpu = Math.round(100 * (1 - (idle - root.lastCpu.idle) / (total - root.lastCpu.total)));
            root.lastCpu = { idle, total };

            meminfo.reload();
            const kb = key => Number(meminfo.text().match(new RegExp(`^${key}:\\s+(\\d+)`, "m"))[1]);
            const memTotal = kb("MemTotal");
            root.memory = Math.round(100 * (memTotal - kb("MemAvailable")) / memTotal);

            if (root.sensorPath !== "") {
                sensor.reload();
                root.celsius = Math.round(Number(sensor.text()) / 1000);
            }
        }
    }
}
