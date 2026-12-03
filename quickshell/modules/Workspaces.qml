import QtQuick
import ".."

Row {
    id: root

    required property var monitor

    readonly property var tags: monitor?.tags ?? []
    // Mango reports active_tags [0] while the overview is open.
    readonly property bool overview: (monitor?.active_tags ?? []).includes(0)

    Repeater {
        model: root.overview ? [] : root.tags

        Module {
            required property var modelData

            text: modelData.index
            padding: Theme.tagPadding
            clickable: true
            background: modelData.is_urgent ? Theme.urgent : modelData.is_active ? Theme.active : "transparent"
            color: modelData.client_count > 0 || modelData.is_active ? Theme.text : Theme.textDim

            onClicked: mouse => Mango.dispatch(
                (mouse.button === Qt.RightButton ? "toggleview," : "view,") + modelData.index)
        }
    }

    Module {
        text: root.overview ? "OVERVIEW" : ""
        background: Theme.active
        clickable: true
        onClicked: Mango.dispatch("toggleoverview")
    }
}
