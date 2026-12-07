import QtQuick
import Quickshell
import Quickshell.Bluetooth
import ".."

// Status icons that open the control center. Scrolling changes the volume.
Item {
    id: root

    required property var panel
    required property var controlCenter
    required property var idle

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btPowered: adapter?.enabled ?? false
    readonly property bool btConnected: (adapter?.devices.values ?? []).some(d => d.connected)
    readonly property bool open: controlCenter.open && (controlCenter.screen === null || controlCenter.screen === panel.screen)
    property bool showVolume: false

    implicitWidth: icons.implicitWidth + Theme.modulePadding * 2
    implicitHeight: Theme.barHeight

    Rectangle {
        anchors.fill: parent
        color: root.open ? Theme.active : mouse.containsMouse ? Theme.hover : "transparent"
    }

    Row {
        id: icons

        anchors.centerIn: parent
        spacing: 12

        StatusIcon {
            visible: Players.active?.isPlaying ?? false
            text: Icons.audioLines
        }
        StatusIcon {
            text: Net.icon
            color: Net.connected ? Theme.text : Theme.textDim
        }
        StatusIcon {
            visible: root.btPowered
            text: root.btConnected ? Icons.bluetoothConnected : Icons.bluetooth
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: Audio.output !== null
            spacing: 6

            StatusIcon {
                text: Audio.outputIcon
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.showVolume
                text: `${Math.round((Audio.output?.volume ?? 0) * 100)}%`
            }
        }
        StatusIcon {
            visible: Audio.input?.muted ?? false
            text: Icons.micOff
            color: Theme.textDim
        }
        StatusIcon {
            visible: root.idle.inhibited
            text: Icons.coffee
        }
        StatusIcon {
            visible: !Power.balanced
            text: Power.current.icon
            color: Power.degraded ? Theme.urgent : Theme.text
        }
        StatusIcon {
            visible: Stats.hot
            text: Icons.thermometer
            color: Theme.urgent
        }
        StatusIcon {
            text: Notifs.dnd ? Icons.bellOff : Notifs.history.length > 0 ? Icons.bellDot : Icons.bell
            color: Notifs.dnd || Notifs.history.length === 0 ? Theme.textDim : Theme.text
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.controlCenter.toggle(root.panel.screen)
        onWheel: wheel => {
            Audio.nudge(Audio.output, wheel.angleDelta.y > 0 ? 0.05 : -0.05);
            root.showVolume = true;
            hideVolume.restart();
        }
    }

    Timer {
        id: hideVolume
        interval: 1500
        onTriggered: root.showVolume = false
    }

    component StatusIcon: Icon {
        anchors.verticalCenter: parent.verticalCenter
    }
}
