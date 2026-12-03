pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Mango state from its JSON IPC (`mmsg watch all-monitors`).
Singleton {
    id: root

    property var monitors: ({})

    function monitor(name) {
        return monitors[name] ?? null;
    }

    function dispatch(command) {
        Quickshell.execDetached(["mmsg", "dispatch", command]);
    }

    Process {
        id: watcher
        running: true
        command: ["mmsg", "watch", "all-monitors"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const byName = {};
                    for (const m of JSON.parse(line).monitors)
                        byName[m.name] = m;
                    root.monitors = byName;
                } catch (e) {
                    console.warn("mango: bad IPC line:", e);
                }
            }
        }
        // Restart if mango drops the stream (e.g. config reload).
        onExited: restartTimer.start()
    }

    Timer {
        id: restartTimer
        interval: 1000
        onTriggered: watcher.running = true
    }
}
