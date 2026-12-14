pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// WireGuard tunnels from /etc/wireguard, managed through the root helper in system/
// (installed by mise). The bar polls interface state unprivileged; the helper's list,
// which pkexec logs on every call, only runs while a dropdown asks for it.
Singleton {
    id: root

    readonly property string helper: "/usr/local/libexec/quickshell-wg"

    property bool installed: true
    // Interfaces of type wireguard that are up, including ones without a config.
    property var upNames: []
    // [{ name, up, handshake (epoch s), rx, tx }], from the helper.
    property var configs: []
    property bool listed: false
    // name -> "up" | "down" | "save" | "delete" while the helper works on it.
    property var busy: ({})
    property string error: ""

    // Set to open the editor: { name, text, isNew }.
    property var editing: null

    readonly property var tunnels: {
        const known = configs.map(c => Object.assign({}, c, {
                    up: upNames.includes(c.name)
                }));
        const extra = upNames.filter(n => !configs.some(c => c.name === n)).map(n => ({
                    name: n,
                    up: true,
                    handshake: 0,
                    rx: 0,
                    tx: 0,
                    unmanaged: listed
                }));
        return known.concat(extra).sort((a, b) => a.name.localeCompare(b.name));
    }
    readonly property var active: tunnels.filter(t => t.up)

    function call(args, input, done) {
        callComponent.createObject(root, {
            args,
            input: input ?? "",
            done: done ?? (() => {})
        });
    }

    function setBusy(name, state) {
        const next = Object.assign({}, busy);
        if (state)
            next[name] = state;
        else
            delete next[name];
        busy = next;
    }

    // pkexec exits 126 when the password prompt is dismissed; that isn't an error.
    function report(code, stderr) {
        if (code !== 0 && code !== 126)
            error = stderr.trim() || `The WireGuard helper failed (exit ${code})`;
    }

    function refresh() {
        linkProc.running = true;
        // Checked again here, so installing the helper needs no restart.
        if (!installed) {
            installCheck.running = true;
            return;
        }
        call(["list"], null, (code, out) => {
            if (code !== 0)
                return;
            configs = out.split("\n").filter(l => l).map(l => {
                const [name, up, handshake, rx, tx] = l.split("\t");
                return {
                    name,
                    up: up === "1",
                    handshake: Number(handshake),
                    rx: Number(rx),
                    tx: Number(tx)
                };
            });
            listed = true;
        });
    }

    function setUp(name, on) {
        if (busy[name])
            return;
        error = "";
        setBusy(name, on ? "up" : "down");
        call([on ? "up" : "down", name], null, (code, out, err) => {
            setBusy(name, null);
            report(code, err);
            refresh();
        });
    }

    function edit(name) {
        error = "";
        call(["read", name], null, (code, out, err) => {
            report(code, err);
            if (code === 0)
                editing = {
                    name,
                    text: out,
                    isNew: false
                };
        });
    }

    function create() {
        error = "";
        keygen.running = true;
    }

    // done(ok, message) lets the editor stay open with its text when saving fails.
    function save(name, text, isNew, done) {
        setBusy(name, "save");
        call([isNew ? "create" : "write", name], text, (code, out, err) => {
            setBusy(name, null);
            refresh();
            done(code === 0, code === 126 ? "" : err.trim() || `Saving failed (exit ${code})`);
        });
    }

    function remove(name, done) {
        setBusy(name, "delete");
        call(["delete", name], null, (code, out, err) => {
            setBusy(name, null);
            refresh();
            done(code === 0, code === 126 ? "" : err.trim() || `Deleting failed (exit ${code})`);
        });
    }

    Component {
        id: callComponent

        Process {
            id: proc

            required property var args
            required property string input
            required property var done

            command: ["pkexec", root.helper, ...args]
            running: true
            stdinEnabled: input !== ""
            stdout: StdioCollector {
                id: out
            }
            stderr: StdioCollector {
                id: err
            }

            onStarted: if (input !== "") {
                write(input);
                stdinEnabled = false;
            }
            onExited: code => {
                done(code, out.text, err.text);
                destroy();
            }
        }
    }

    Process {
        id: linkProc
        command: ["ip", "-j", "link", "show", "type", "wireguard"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.upNames = JSON.parse(text || "[]").map(l => l.ifname);
                } catch (e) {
                    root.upNames = [];
                }
            }
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: linkProc.running = true
    }

    Process {
        id: installCheck
        running: true
        command: ["test", "-x", root.helper]
        onExited: code => {
            root.installed = code === 0;
            if (root.installed)
                root.refresh();
        }
    }

    // New tunnels start with a fresh private key.
    Process {
        id: keygen
        command: ["wg", "genkey"]
        stdout: StdioCollector {
            id: key
        }
        onExited: root.editing = {
            name: "",
            isNew: true,
            text: `[Interface]
PrivateKey = ${key.text.trim()}
Address =
DNS =

[Peer]
PublicKey =
Endpoint =
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
`
        }
    }
}
