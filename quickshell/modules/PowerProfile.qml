import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import ".."

// Power profile switcher, backed by the power-profiles D-Bus API (tuned-ppd on this machine).
// The dropdown also shows CPU, temperature and memory; the module turns red when the CPU runs hot
// or the battery is low.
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

    // Laptops show the battery here and keep the profile in the dropdown, like GNOME's power menu.
    icon: Battery.present ? Battery.icon : current.icon
    text: Battery.present ? `${Battery.percent}%` : ""
    color: degraded || Stats.hot || Battery.low ? Theme.urgent : Battery.present || PowerProfiles.profile !== PowerProfile.Balanced ? Theme.text : Theme.textDim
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
                visible: !Battery.present
                text: "Power profile"
            }

            RowLayout {
                Layout.fillWidth: true
                visible: Battery.present

                BarText {
                    Layout.fillWidth: true
                    text: Battery.status
                }
                BarText {
                    color: Battery.low ? Theme.urgent : Theme.text
                    text: `${Battery.percent}%`
                }
            }

            BarText {
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                visible: Battery.present
                color: Theme.textDim
                font.pixelSize: Theme.fontPixelSize - 1
                // A blank line keeps the height fixed: mango doesn't resize an open popup.
                text: [Battery.remaining, Battery.watts > 0 ? `${Battery.watts.toFixed(1)} W` : ""].filter(Boolean).join(" · ") || " "
            }

            Separator {}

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

            Separator {
                Layout.topMargin: 6
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 20
                Layout.rightMargin: 20
                spacing: 0

                Stat {
                    icon: Icons.cpu
                    text: `${Stats.cpu}%`
                }
                Spacer {}
                Stat {
                    visible: Stats.sensorPath !== ""
                    icon: Icons.thermometer
                    text: `${Stats.celsius}°C`
                    color: Stats.hot ? Theme.urgent : Theme.text
                }
                Spacer {
                    visible: Stats.sensorPath !== ""
                }
                Stat {
                    icon: Icons.memory
                    text: `${Stats.memory}%`
                }
            }
        }
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        Layout.bottomMargin: 6
        implicitHeight: 1
        color: Theme.popupBorder
    }

    component Spacer: Item {
        Layout.fillWidth: true
    }

    component Stat: Row {
        property string icon
        property string text
        property color color: Theme.text

        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.icon
            color: parent.color
        }
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.text
            color: parent.color
        }
    }
}
