import QtQuick
import ".."

Rectangle {
    id: root

    property string icon
    property bool checked: false
    signal clicked

    implicitWidth: 26
    implicitHeight: 26
    color: checked || hover.hovered ? Theme.active : "transparent"

    // Lightens on hover even where the background is already Theme.active, like an active row.
    Rectangle {
        anchors.fill: parent
        visible: hover.hovered
        color: Theme.hover
    }

    Icon {
        anchors.centerIn: parent
        text: root.icon
    }
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.clicked()
    }
}
