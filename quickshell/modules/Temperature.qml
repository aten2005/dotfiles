import QtQuick
import Quickshell.Io
import ".."

Module {
    id: root

    readonly property int criticalThreshold: 80
    property string sensorPath: ""
    property int celsius: 0

    icon: sensorPath !== "" ? Icons.thermometer : ""
    text: sensorPath !== "" ? `${celsius}°C` : ""
    color: celsius >= criticalThreshold ? Theme.urgent : Theme.text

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
        interval: 3000
        running: root.sensorPath !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            sensor.reload();
            root.celsius = Math.round(Number(sensor.text()) / 1000);
        }
    }
}
