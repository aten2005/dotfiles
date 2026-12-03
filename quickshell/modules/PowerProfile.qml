import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import ".."

// Power profile switcher, backed by the power-profiles D-Bus API (tuned-ppd on this machine).
Module {
    id: root

    required property var panel

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Power saver",
            icon: Icons.leaf
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced",
            icon: Icons.scale
        },
        {
            value: PowerProfile.Performance,
            label: "Performance",
            icon: Icons.rocket
        }
    ].filter(p => p.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
    readonly property int currentIndex: profiles.findIndex(p => p.value === PowerProfiles.profile)
    readonly property var current: profiles[currentIndex] ?? profiles[1]
    readonly property bool degraded: PowerProfiles.profile === PowerProfile.Performance && PowerProfiles.degradationReason !== PerformanceDegradationReason.None

    function cycle(step) {
        const n = profiles.length;
        PowerProfiles.profile = profiles[(currentIndex + step + n) % n].value;
    }

    icon: current.icon
    color: degraded ? Theme.urgent : PowerProfiles.profile === PowerProfile.Balanced ? Theme.textDim : Theme.text
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: mouse => mouse.button === Qt.RightButton ? cycle(1) : dropdown.toggle()
    onWheel: wheel => cycle(wheel.angleDelta.y > 0 ? 1 : -1)

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        ColumnLayout {
            x: 12
            y: 12
            width: 220
            spacing: 2

            BarText {
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                text: "Power profile"
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                implicitHeight: 1
                color: Theme.popupBorder
            }

            Repeater {
                model: root.profiles

                Rectangle {
                    id: option

                    required property var modelData
                    readonly property bool selected: PowerProfiles.profile === modelData.value

                    Layout.fillWidth: true
                    implicitHeight: 30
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
                        onTapped: PowerProfiles.profile = option.modelData.value
                    }
                }
            }

            BarText {
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: root.degraded
                wrapMode: Text.WordWrap
                color: Theme.urgent
                font.pixelSize: Theme.fontPixelSize - 1
                text: `Performance limited: ${PerformanceDegradationReason.toString(PowerProfiles.degradationReason)}`
            }
        }
    }
}
