import QtQuick
import QtQuick.Layouts
import Quickshell
import "../.."
import ".."

ColumnLayout {
    id: root

    readonly property int count: Notifs.history.length

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Heading {
            text: root.count > 0 ? `Notifications (${root.count})` : "Notifications"
        }
        IconButton {
            visible: root.count > 0
            icon: Icons.clearAll
            onClicked: Notifs.dismissAll()
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        BarText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 16
            visible: root.count === 0
            color: Theme.textDim
            text: "No notifications"
        }

        Flickable {
            anchors.fill: parent
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: list

                width: parent.width
                spacing: 8

                Repeater {
                    model: ScriptModel {
                        values: Notifs.history
                    }

                    NotificationCard {
                        required property var modelData

                        notification: modelData
                        width: list.width
                        maxBodyLines: 8
                    }
                }
            }
        }
    }
}
