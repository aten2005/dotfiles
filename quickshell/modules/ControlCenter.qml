import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "panel"

// Sidebar with quick settings, volume, media, stats and notifications.
// Opened from the bar's status icons or `qs ipc call panel toggle`; Esc or a click outside closes it.
Scope {
    id: root

    required property var idle

    property bool open: false
    property var screen: null
    property real progress: open ? 1 : 0

    // A null screen lets the compositor pick (the focused output).
    function toggle(screen) {
        if (open && (screen === null || screen === root.screen)) {
            open = false;
            return;
        }
        root.screen = screen;
        content.page = "";
        open = true;
    }

    Behavior on progress {
        NumberAnimation {
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    IpcHandler {
        target: "panel"

        function toggle(): void {
            root.toggle(null);
        }
    }

    PanelWindow {
        id: window

        screen: root.screen
        visible: root.open || root.progress > 0
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "quickshell-panel"

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Rectangle {
            id: sidebar

            x: parent.width - width * root.progress
            width: 400
            height: parent.height
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            FocusScope {
                id: keys
                anchors.fill: parent
                focus: root.open
                Keys.onEscapePressed: content.page !== "" ? content.page = "" : root.open = false

                // Swallows clicks so they don't reach the close-on-click area.
                MouseArea {
                    anchors.fill: parent
                }

                Sidebar {
                    id: content
                    anchors.fill: parent
                    idle: root.idle
                    open: root.open
                }
            }
        }
    }
}
