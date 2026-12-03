import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import ".."

ColumnLayout {
    id: root

    required property var adapter

    readonly property bool powered: adapter?.enabled ?? false
    // Connected first, then paired, then (while scanning) nearby devices with a name.
    readonly property var devices: (adapter?.devices.values ?? [])
        .filter(d => d.paired || (adapter.discovering && d.deviceName !== ""))
        .sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name))

    function rank(device) {
        return device.connected ? 0 : device.paired ? 1 : 2;
    }

    width: 300
    spacing: 8

    RowLayout {
        Layout.fillWidth: true

        BarText {
            Layout.fillWidth: true
            text: "Bluetooth"
        }
        IconButton {
            enabled: root.powered
            opacity: root.powered ? 1 : 0
            icon: root.adapter?.discovering ? Icons.bluetoothSearching : Icons.refresh
            checked: root.adapter?.discovering ?? false
            onClicked: root.adapter.discovering = !root.adapter.discovering
        }
        Toggle {
            checked: root.powered
            onToggled: root.adapter.enabled = !root.powered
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
            visible: root.devices.length === 0
            color: Theme.textDim
            text: !root.adapter ? "No Bluetooth adapter" : !root.powered ? "Bluetooth is off" : root.adapter.discovering ? "Searching…" : "No paired devices"
        }

        ListView {
            anchors.fill: parent
            clip: true
            spacing: 2
            model: root.devices
            delegate: DeviceRow {}
            boundsBehavior: Flickable.StopAtBounds
        }
    }

    component DeviceRow: Rectangle {
        id: row

        required property BluetoothDevice modelData
        readonly property var device: modelData
        readonly property bool busy: device.pairing || device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting

        function activate() {
            if (busy)
                return;
            if (device.connected)
                device.disconnect();
            else if (device.paired)
                device.connect();
            else {
                device.trusted = true;
                device.pair();
            }
        }

        function iconFor(name) {
            if (name.startsWith("audio-head"))
                return Icons.headphones;
            if (name.startsWith("audio"))
                return Icons.speaker;
            if (name === "input-keyboard")
                return Icons.keyboard;
            if (name === "input-mouse" || name === "input-tablet")
                return Icons.mouse;
            if (name === "input-gaming")
                return Icons.gamepad;
            if (name === "phone")
                return Icons.smartphone;
            if (name === "computer")
                return Icons.laptop;
            return Icons.bluetooth;
        }

        function status() {
            if (device.pairing)
                return "Pairing…";
            if (device.state === BluetoothDeviceState.Connecting)
                return "Connecting…";
            if (device.state === BluetoothDeviceState.Disconnecting)
                return "Disconnecting…";
            if (device.connected)
                return device.batteryAvailable ? `Connected · ${Math.round(device.battery * 100)}%` : "Connected";
            return device.paired ? "Paired" : "Click to pair";
        }

        width: ListView.view.width
        implicitHeight: 44
        color: device.connected ? Theme.active : hover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        opacity: busy ? 0.7 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Icon {
                text: row.iconFor(row.device.icon)
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                BarText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: row.device.name
                }
                BarText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: 11
                    color: Theme.textDim
                    text: row.status()
                }
            }
        }

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: row.activate()
        }
    }

    component Toggle: Rectangle {
        id: toggle

        property bool checked
        signal toggled

        implicitWidth: 36
        implicitHeight: 20
        radius: height / 2
        color: checked ? "#5e81ac" : Theme.active

        Rectangle {
            width: 14
            height: 14
            radius: 7
            y: 3
            x: toggle.checked ? toggle.width - width - 3 : 3
            color: Theme.text

            Behavior on x {
                NumberAnimation {
                    duration: 120
                }
            }
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: toggle.toggled()
        }
    }
}
