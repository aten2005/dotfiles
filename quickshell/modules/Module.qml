import QtQuick
import ".."

// A padded icon + text cell, like a mangobar/waybar module.
Item {
    id: root

    property string icon: ""
    property alias text: label.text
    property color color: Theme.text
    property color background: "transparent"
    property int padding: Theme.modulePadding
    // Shows hover feedback and a hand cursor.
    property bool clickable: false
    // Elides the text past this width; 0 means no limit.
    property int maxTextWidth: 0

    signal clicked(var mouse)
    signal wheel(var wheel)

    implicitWidth: content.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight
    visible: icon !== "" || label.text !== ""

    Rectangle {
        anchors.fill: parent
        color: root.background
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.hover
        visible: mouseArea.containsMouse
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: root.icon
            color: root.color
        }

        BarText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: root.maxTextWidth > 0 ? Math.min(implicitWidth, root.maxTextWidth) : implicitWidth
            elide: Text.ElideRight
            visible: text !== ""
            color: root.color
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: root.clickable
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => root.clicked(mouse)
        onWheel: wheel => root.wheel(wheel)
    }
}
