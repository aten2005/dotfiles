import QtQuick
import Quickshell.Io
import ".."

Module {
    id: root

    property int usage: 0
    property var last: null

    icon: Icons.cpu
    text: `${usage}%`

    FileView {
        id: stat
        path: "/proc/stat"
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
            if (root.last) {
                const dTotal = total - root.last.total;
                if (dTotal > 0)
                    root.usage = Math.round(100 * (1 - (idle - root.last.idle) / dTotal));
            }
            root.last = { idle, total };
        }
    }
}
