import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import ".."

// Popup stack in the bottom-right corner, newest at the bottom. No screen is set, so
// mango puts it on the focused output. `qs ipc call notifications <clear|dismissAll|toggleDnd>`.
Scope {
    id: root

    readonly property int maxVisible: 5
    readonly property int defaultTimeout: 5000

    IpcHandler {
        target: "notifications"

        function clear(): void {
            Notifs.clearPopups();
        }

        function dismissAll(): void {
            Notifs.dismissAll();
        }

        function toggleDnd(): void {
            Notifs.dnd = !Notifs.dnd;
        }
    }

    PanelWindow {
        visible: Notifs.popups.length > 0
        anchors {
            bottom: true
            right: true
        }
        margins {
            bottom: 16
            right: 16
        }
        implicitWidth: 320
        implicitHeight: stack.implicitHeight
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"

        Column {
            id: stack

            width: parent.width
            spacing: 6

            Repeater {
                model: ScriptModel {
                    values: Notifs.popups.slice(0, root.maxVisible).reverse()
                }

                NotificationCard {
                    id: card

                    required property var modelData

                    notification: modelData
                    width: stack.width

                    Timer {
                        // expireTimeout is in seconds: -1 means the server picks, 0 means never.
                        readonly property real requested: card.notification.expireTimeout

                        interval: requested > 0 ? requested * 1000 : root.defaultTimeout
                        running: !card.hovered && requested !== 0 && !card.critical
                        onTriggered: Notifs.hidePopup(card.notification)
                    }
                }
            }
        }
    }
}
