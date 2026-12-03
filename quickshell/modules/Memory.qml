import QtQuick
import Quickshell.Io
import ".."

Module {
    id: root

    property int usage: 0

    icon: Icons.memory
    text: `${usage}%`

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        blockLoading: true
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            meminfo.reload();
            const kb = key => Number(meminfo.text().match(new RegExp(`^${key}:\\s+(\\d+)`, "m"))[1]);
            const total = kb("MemTotal");
            root.usage = Math.round(100 * (total - kb("MemAvailable")) / total);
        }
    }
}
