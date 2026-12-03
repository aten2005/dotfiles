import QtQuick
import Quickshell
import ".."

// A popup hanging below a bar module. No focus grab (mango can't be relied on for it),
// so it closes shortly after the pointer leaves it, or when its module is clicked again.
PopupWindow {
    id: root

    required property var panel
    required property Item module
    default property alias content: frame.data

    function toggle() {
        visible = !visible;
    }

    anchor.window: panel
    anchor.item: module
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    implicitWidth: frame.implicitWidth
    implicitHeight: frame.implicitHeight
    color: "transparent"

    Rectangle {
        id: frame

        implicitWidth: childrenRect.width + 24
        implicitHeight: childrenRect.height + 24
        color: Theme.popup
        border.color: Theme.popupBorder
        border.width: 1

        HoverHandler {
            onHoveredChanged: hovered ? closeTimer.stop() : closeTimer.restart()
        }
    }

    Timer {
        id: closeTimer
        interval: 600
        onTriggered: root.visible = false
    }
}
