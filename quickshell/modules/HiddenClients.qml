import QtQuick
import ".."

Module {
    required property var monitor

    readonly property int count: monitor?.hide_clients ?? 0

    icon: count > 0 ? Icons.eyeOff : ""
    text: count > 0 ? count : ""
    clickable: true
    onClicked: Mango.dispatch("restore_minimized")
}
