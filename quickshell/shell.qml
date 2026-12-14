// Quickshell port of the mangobar config (../mangobar).
import QtQuick
import Quickshell
import "modules"

ShellRoot {
    // Hide the "config reloaded" popup; failed reloads still show theirs.
    Connections {
        target: Quickshell
        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup();
        }
    }

    KeybindsPopup {
        id: keybinds
    }

    Launcher {
        keybinds: keybinds
    }

    LockScreen {
        id: lockScreen
    }

    Idle {
        lockScreen: lockScreen
    }

    PolkitDialog {}

    WireGuardEditor {}

    ScreenPicker {}

    NotificationPopups {}

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel

            required property var modelData
            readonly property var monitor: Mango.monitor(modelData.name)

            screen: modelData
            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: Theme.barHeight
            color: Theme.strip

            Row {
                anchors.left: parent.left
                height: parent.height

                Workspaces {
                    monitor: panel.monitor
                }
                HiddenClients {
                    monitor: panel.monitor
                }
            }

            BarText {
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width / 2)
                elide: Text.ElideRight
                text: panel.monitor?.active_client?.title ?? ""
            }

            Row {
                anchors.right: parent.right
                height: parent.height

                Media {
                    panel: panel
                }
                Tray {
                    panel: panel
                }
                Network {}
                WireGuardIndicator {
                    panel: panel
                }
                BluetoothIndicator {
                    panel: panel
                }
                Volume {
                    panel: panel
                }
                PowerProfile {
                    panel: panel
                }
                NotificationsIndicator {
                    panel: panel
                }
                Clock {
                    panel: panel
                }
            }
        }
    }
}
