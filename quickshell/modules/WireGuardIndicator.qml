import QtQuick
import QtQuick.Layouts
import ".."

Module {
    id: root

    required property var panel

    readonly property var active: WireGuard.active

    function humanBytes(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (bytes >= 1000 && i < units.length - 1) {
            bytes /= 1000;
            i++;
        }
        return `${bytes.toFixed(i === 0 ? 0 : 1)}${units[i]}`;
    }

    function humanAge(epoch) {
        const s = Math.max(0, Math.round(Date.now() / 1000 - epoch));
        if (s < 60)
            return `${s}s`;
        if (s < 3600)
            return `${Math.floor(s / 60)}m`;
        return `${Math.floor(s / 3600)}h`;
    }

    visible: WireGuard.installed || active.length > 0
    icon: active.length > 0 ? Icons.shieldCheck : Icons.shield
    text: active.length === 1 ? active[0].name : active.length > 1 ? active.length : ""
    color: active.length > 0 ? Theme.text : Theme.textDim
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: dropdown.toggle()

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        onVisibleChanged: if (visible) {
            WireGuard.error = "";
            WireGuard.refresh();
        }

        ColumnLayout {
            x: 12
            y: 12
            width: 320
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                BarText {
                    Layout.fillWidth: true
                    text: "WireGuard"
                }
                IconButton {
                    visible: WireGuard.installed
                    icon: Icons.plus
                    onClicked: {
                        dropdown.visible = false;
                        WireGuard.create();
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.popupBorder
            }

            // Fixed height: mango doesn't resize an open popup, so the widget must not grow.
            Item {
                Layout.fillWidth: true
                implicitHeight: 5 * 44 + 4 * 2

                BarText {
                    anchors.centerIn: parent
                    width: parent.width - 20
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: !WireGuard.installed || WireGuard.tunnels.length === 0
                    color: Theme.textDim
                    text: !WireGuard.installed ? "Run ./install.sh to install the WireGuard helper" : WireGuard.listed ? "No tunnels in /etc/wireguard" : "Loading…"
                }

                ListView {
                    anchors.fill: parent
                    visible: WireGuard.installed
                    clip: true
                    spacing: 2
                    model: WireGuard.tunnels
                    delegate: TunnelRow {}
                    boundsBehavior: Flickable.StopAtBounds
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    implicitHeight: errorText.implicitHeight + 12
                    visible: WireGuard.error !== ""
                    color: Theme.popup
                    border.color: Theme.urgent
                    border.width: 1

                    BarText {
                        id: errorText
                        anchors.fill: parent
                        anchors.margins: 6
                        anchors.rightMargin: 28
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontPixelSize - 1
                        color: Theme.urgent
                        text: WireGuard.error
                    }
                    IconButton {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        icon: Icons.x
                        onClicked: WireGuard.error = ""
                    }
                }
            }
        }
    }

    Timer {
        interval: 5000
        running: dropdown.visible
        repeat: true
        onTriggered: WireGuard.refresh()
    }

    component TunnelRow: Rectangle {
        id: row

        required property var modelData
        readonly property var tunnel: modelData
        readonly property string busy: WireGuard.busy[tunnel.name] ?? ""
        // WireGuard re-handshakes every two minutes while traffic flows; older means the peer is unreachable.
        readonly property bool stale: tunnel.up && WireGuard.listed && !tunnel.unmanaged && (tunnel.handshake === 0 || Date.now() / 1000 - tunnel.handshake > 180)

        function status() {
            if (busy === "up")
                return "Connecting…";
            if (busy === "down")
                return "Disconnecting…";
            if (busy === "save")
                return "Saving…";
            if (busy === "delete")
                return "Deleting…";
            if (tunnel.unmanaged)
                return "Up · not in /etc/wireguard";
            if (!tunnel.up)
                return "Off";
            if (!WireGuard.listed)
                return "Connected";
            if (tunnel.handshake === 0)
                return "Connected · no handshake yet";
            return `Handshake ${root.humanAge(tunnel.handshake)} ago · ↓${root.humanBytes(tunnel.rx)} ↑${root.humanBytes(tunnel.tx)}`;
        }

        width: ListView.view.width
        implicitHeight: 44
        color: tunnel.up ? Theme.active : hover.hovered ? Theme.hover : "transparent"
        opacity: busy !== "" ? 0.7 : 1

        HoverHandler {
            id: hover
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Icon {
                text: row.stale ? Icons.shieldAlert : row.tunnel.up ? Icons.shieldCheck : Icons.shield
                color: row.stale ? Theme.urgent : Theme.text
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                BarText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: row.tunnel.name
                }
                BarText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: 11
                    color: row.stale ? Theme.urgent : Theme.textDim
                    text: row.status()
                }
            }
            IconButton {
                visible: !row.tunnel.unmanaged && WireGuard.installed
                icon: Icons.pencil
                onClicked: {
                    dropdown.visible = false;
                    WireGuard.edit(row.tunnel.name);
                }
            }
            Toggle {
                visible: !row.tunnel.unmanaged && WireGuard.installed
                checked: row.tunnel.up
                onToggled: WireGuard.setUp(row.tunnel.name, !row.tunnel.up)
            }
        }
    }
}
