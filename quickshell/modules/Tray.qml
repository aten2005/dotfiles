import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."

Item {
    id: root

    required property var panel

    // Each cell carries 4px either side, keeping the 8px gap between icons.
    implicitWidth: icons.implicitWidth + (Theme.modulePadding - 4) * 2
    implicitHeight: Theme.barHeight
    visible: SystemTray.items.values.length > 0

    Row {
        id: icons
        anchors.centerIn: parent
        spacing: 0

        Repeater {
            model: SystemTray.items

            MouseArea {
                id: cell
                required property SystemTrayItem modelData

                width: 18 + 8
                height: Theme.barHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                function showMenu() {
                    const pos = cell.mapToItem(root.panel.contentItem, 0, cell.height);
                    modelData.display(root.panel, pos.x, root.panel.height);
                }

                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && modelData.onlyMenu))
                        showMenu();
                    else if (mouse.button === Qt.MiddleButton)
                        modelData.secondaryActivate();
                    else
                        modelData.activate();
                }
                onWheel: wheel => modelData.scroll(wheel.angleDelta.y / 120, false)

                Rectangle {
                    anchors.fill: parent
                    color: Theme.hover
                    visible: cell.containsMouse
                }

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 18
                    source: cell.modelData.icon
                }
            }
        }
    }
}
