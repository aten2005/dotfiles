import QtQuick
import QtQuick.Layouts
import "../.."
import ".."

// A quick-settings tile. The body runs `clicked`; the chevron, when `hasPage`, opens a page.
Rectangle {
    id: root

    property string icon
    property string title
    property string subtitle
    property bool active: false
    property bool interactive: true
    property bool hasPage: false

    signal clicked
    signal openPage

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 52
    color: active ? Theme.accent : Theme.tile

    Item {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: chevron.visible ? chevron.left : parent.right

        Rectangle {
            anchors.fill: parent
            color: Theme.hover
            visible: bodyHover.hovered
        }

        Icon {
            id: icon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
        }

        Column {
            anchors.left: icon.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            BarText {
                width: parent.width
                elide: Text.ElideRight
                text: root.title
            }
            BarText {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                font.pixelSize: Theme.fontPixelSize - 2
                color: root.active ? "#ccffffff" : Theme.textDim
                text: root.subtitle
            }
        }

        HoverHandler {
            id: bodyHover
            enabled: root.interactive
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            enabled: root.interactive
            onTapped: root.clicked()
        }
    }

    Item {
        id: chevron

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 32
        visible: root.hasPage

        Rectangle {
            anchors.fill: parent
            color: Theme.hover
            visible: chevronHover.hovered
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: parent.height - 20
            color: "#1fffffff"
        }
        Icon {
            anchors.centerIn: parent
            text: Icons.chevronRight
        }

        HoverHandler {
            id: chevronHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: root.openPage()
        }
    }
}
