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
        id: idleMonitor
        lockScreen: lockScreen
    }

    ControlCenter {
        id: sidebar
        idle: idleMonitor
    }

    PolkitDialog {}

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

                Tray {
                    panel: panel
                }
                StatusCluster {
                    panel: panel
                    controlCenter: sidebar
                    idle: idleMonitor
                }
                Clock {
                    panel: panel
                }
            }
        }
    }
}
