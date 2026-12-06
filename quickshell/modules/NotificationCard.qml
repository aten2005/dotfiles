import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import ".."

// One notification. Left click runs its default action, right click dismisses it.
Rectangle {
    id: root

    required property var notification
    property int maxBodyLines: 3
    readonly property bool hovered: hover.hovered
    readonly property bool critical: notification.urgency === NotificationUrgency.Critical
    readonly property var buttons: notification.actions.filter(a => a.identifier !== "default" && a.text !== "")

    function iconSource(n) {
        if (n.image)
            return n.image;
        const icon = n.appIcon || DesktopEntries.heuristicLookup(n.desktopEntry || n.appName)?.icon || "";
        if (icon === "" || icon.includes("://"))
            return icon;
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true);
    }

    implicitWidth: 320
    implicitHeight: content.implicitHeight + 16
    color: Theme.popup
    border.color: critical ? Theme.urgent : Theme.popupBorder
    border.width: 1

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? root.notification.dismiss() : Notifs.activate(root.notification)
    }

    Row {
        id: content

        x: 10
        y: 8
        width: parent.width - 20
        spacing: 10

        Image {
            id: icon

            width: 32
            height: 32
            visible: status === Image.Ready
            source: root.iconSource(root.notification)
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        Column {
            width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
            spacing: 2

            Item {
                width: parent.width
                height: close.height

                BarText {
                    anchors.left: parent.left
                    anchors.right: close.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    color: root.critical ? Theme.urgent : Theme.textDim
                    font.pixelSize: Theme.fontPixelSize - 1
                    text: root.notification.appName
                }

                Rectangle {
                    id: close

                    anchors.right: parent.right
                    width: 18
                    height: 18
                    color: closeArea.containsMouse ? Theme.active : "transparent"

                    Icon {
                        anchors.centerIn: parent
                        font.pixelSize: Theme.iconPixelSize - 2
                        text: Icons.x
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.notification.dismiss()
                    }
                }
            }

            BarText {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                font.bold: true
                textFormat: Text.PlainText
                text: root.notification.summary
            }

            BarText {
                width: parent.width
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: root.maxBodyLines
                elide: Text.ElideRight
                textFormat: Text.StyledText
                linkColor: Theme.match
                text: root.notification.body.replace(/\n/g, "<br>")
                onLinkActivated: link => Qt.openUrlExternally(link)
            }

            Flow {
                width: parent.width
                topPadding: 4
                bottomPadding: 2
                spacing: 6
                visible: root.buttons.length > 0

                Repeater {
                    model: root.buttons

                    Rectangle {
                        id: button

                        required property var modelData

                        width: label.implicitWidth + 16
                        height: 22
                        color: buttonArea.containsMouse ? Theme.active : "transparent"
                        border.color: Theme.popupBorder
                        border.width: 1

                        BarText {
                            id: label
                            anchors.centerIn: parent
                            text: button.modelData.text
                        }
                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: button.modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
