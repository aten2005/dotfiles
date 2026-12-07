import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Idle and logind handling, replacing swayidle: locks before sleep and on
// `loginctl lock-session`, and, when the timeouts below are set, locks and turns the screens
// off after inactivity. `qs ipc call idle <toggleInhibit|isInhibited>`.
Scope {
    id: root

    required property var lockScreen

    // Seconds; 0 turns that timer off.
    readonly property int lockTimeout: 0
    readonly property int screenOffTimeout: 0
    readonly property int lockedScreenOffTimeout: 0

    // Manual "keep awake" switch.
    property bool inhibited: false
    property bool preparingForSleep: false

    readonly property string sessionPath: {
        const id = Quickshell.env("XDG_SESSION_ID") ?? "";
        if (id === "")
            return "";
        // sd-bus object path escaping: a leading digit and any non-alphanumeric become _xx.
        let label = "";
        for (let i = 0; i < id.length; i++) {
            const c = id[i];
            label += /[A-Za-z]/.test(c) || (i > 0 && /[0-9]/.test(c)) ? c : "_" + c.charCodeAt(0).toString(16).padStart(2, "0");
        }
        return "/org/freedesktop/login1/session/" + label;
    }

    function setScreens(on) {
        Quickshell.execDetached(["wlopm", on ? "--on" : "--off", "*"]);
    }

    function handleLogindSignal(line) {
        if (line.includes("org.freedesktop.login1.Manager.PrepareForSleep")) {
            preparingForSleep = line.includes("(true,)");
            if (preparingForSleep)
                lockScreen.lock();
            else
                setScreens(true);
        } else if (line.includes("org.freedesktop.login1.Session.Lock ")) {
            if (sessionPath === "" || line.startsWith(sessionPath + ":"))
                lockScreen.lock();
        }
    }

    IpcHandler {
        target: "idle"

        function toggleInhibit(): void {
            root.inhibited = !root.inhibited;
        }

        function isInhibited(): bool {
            return root.inhibited;
        }
    }

    IdleMonitor {
        enabled: root.lockTimeout > 0 && !root.inhibited && !root.lockScreen.locked
        timeout: root.lockTimeout
        onIsIdleChanged: if (isIdle)
            root.lockScreen.lock()
    }

    // Changing `timeout` on a live IdleMonitor has no effect, so each timeout gets its own
    // monitor. Mango counts from the last input, not from when a monitor is enabled, so
    // after an idle lock the screens go off at once.
    IdleMonitor {
        enabled: root.screenOffTimeout > 0 && !root.inhibited && !root.lockScreen.locked
        timeout: root.screenOffTimeout
        onIsIdleChanged: root.setScreens(!isIdle)
    }

    // Windows behind the lock still count as visible to mango, so their idle inhibitors
    // (a playing video) would keep the lock screen lit.
    IdleMonitor {
        enabled: root.lockedScreenOffTimeout > 0 && root.lockScreen.locked
        timeout: root.lockedScreenOffTimeout
        respectInhibitors: false
        onIsIdleChanged: root.setScreens(!isIdle)
    }

    Process {
        id: logindMonitor

        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        stdout: SplitParser {
            onRead: line => root.handleLogindSignal(line)
        }
        onExited: restartMonitor.start()
    }

    Timer {
        id: restartMonitor
        interval: 2000
        onTriggered: logindMonitor.running = true
    }

    // Delays suspend until the lock surfaces are up, so the desktop never flashes on
    // resume. `cat` exits when quickshell closes its stdin, which releases the inhibitor.
    Process {
        running: !(root.preparingForSleep && root.lockScreen.locked)
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=quickshell", "--why=Lock the screen before sleep", "cat"]
        stdinEnabled: true
    }
}
