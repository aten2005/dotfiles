import QtQuick
import Quickshell.Bluetooth
import ".."

Module {
    id: root

    required property var panel

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    readonly property var connected: (adapter?.devices.values ?? []).filter(d => d.connected)

    icon: !adapter ? "" : !powered ? Icons.bluetoothOff : connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
    text: connected.length === 1 ? connected[0].name : connected.length > 1 ? connected.length : ""
    color: powered ? Theme.text : Theme.textDim
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton && adapter)
            adapter.enabled = !adapter.enabled;
        else
            dropdown.toggle();
    }

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        onVisibleChanged: if (!visible && root.adapter)
            root.adapter.discovering = false

        BluetoothWidget {
            x: 12
            y: 12
            adapter: root.adapter
        }
    }
}
