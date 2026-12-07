import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../.."
import ".."

Page {
    title: "Power profile"

    Repeater {
        model: Power.profiles

        Rectangle {
            id: option

            required property var modelData
            readonly property bool selected: PowerProfiles.profile === modelData.value

            Layout.fillWidth: true
            implicitHeight: 32
            color: selected ? Theme.active : optionHover.hovered ? Theme.hover : "transparent"

            Icon {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: option.modelData.icon
            }
            BarText {
                x: 36
                anchors.verticalCenter: parent.verticalCenter
                text: option.modelData.label
            }
            Icon {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: option.selected
                text: Icons.check
            }

            HoverHandler {
                id: optionHover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: Power.set(option.modelData.value)
            }
        }
    }

    BarText {
        Layout.fillWidth: true
        Layout.topMargin: 6
        visible: Power.degraded
        wrapMode: Text.WordWrap
        color: Theme.urgent
        font.pixelSize: Theme.fontPixelSize - 1
        text: `Performance limited: ${Power.degradedReason}`
    }

    Item {
        Layout.fillHeight: true
    }
}
