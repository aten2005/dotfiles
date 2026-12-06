import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Bell with the notification count. Click for history, right click toggles do not disturb.
Module {
    id: root

    required property var panel

    readonly property int count: Notifs.history.length

    icon: Notifs.dnd ? Icons.bellOff : count > 0 ? Icons.bellDot : Icons.bell
    text: count > 0 ? count : ""
    color: Notifs.dnd || count === 0 ? Theme.textDim : Theme.text
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: mouse => mouse.button === Qt.RightButton ? Notifs.dnd = !Notifs.dnd : dropdown.toggle()

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        ColumnLayout {
            x: 12
            y: 12
            width: 384
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                BarText {
                    Layout.fillWidth: true
                    text: "Notifications"
                }
                IconButton {
                    icon: Notifs.dnd ? Icons.bellOff : Icons.bell
                    checked: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                IconButton {
                    visible: root.count > 0
                    icon: Icons.clearAll
                    onClicked: Notifs.dismissAll()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.popupBorder
            }

            BarText {
                Layout.fillWidth: true
                Layout.topMargin: 12
                Layout.bottomMargin: 12
                visible: root.count === 0
                horizontalAlignment: Text.AlignHCenter
                color: Theme.textDim
                text: "No notifications"
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(list.implicitHeight, 560)
                visible: root.count > 0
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
}
