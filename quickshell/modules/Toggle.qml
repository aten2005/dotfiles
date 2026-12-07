import QtQuick
import ".."

Rectangle {
    id: toggle

    property bool checked
    signal toggled

    implicitWidth: 36
    implicitHeight: 20
    radius: height / 2
    color: checked ? Theme.accent : Theme.active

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
