import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../.."
import ".."

// The control center's content: quick settings, volume, media, stats and notifications,
// with detail pages for sound, Bluetooth and power.
Item {
    id: root

    required property var idle
    property bool open: true
    property string page: ""

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btConnected: (adapter?.devices.values ?? []).filter(d => d.connected)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        visible: root.page === ""
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Stat {
                icon: Icons.cpu
                text: `${Stats.cpu}%`
            }
            Stat {
                icon: Icons.memory
                text: `${Stats.memory}%`
            }
            Stat {
                visible: Stats.celsius > 0
                icon: Icons.thermometer
                text: `${Stats.celsius}°C`
                color: Stats.hot ? Theme.urgent : Theme.text
            }
            Item {
                Layout.fillWidth: true
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Tile {
                interactive: false
                active: Net.connected
                icon: Net.icon
                title: Net.connected ? Net.name : "Disconnected"
                subtitle: Net.connected ? `↓${Net.humanRate(Net.downRate)} ↑${Net.humanRate(Net.upRate)}` : ""
            }
            Tile {
                readonly property bool powered: root.adapter?.enabled ?? false

                active: powered
                hasPage: true
                icon: !powered ? Icons.bluetoothOff : root.btConnected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
                title: "Bluetooth"
                subtitle: !root.adapter ? "Unavailable" : !powered ? "Off" : root.btConnected.length === 1 ? root.btConnected[0].name : root.btConnected.length > 1 ? `${root.btConnected.length} devices` : "On"
                onClicked: if (root.adapter)
                    root.adapter.enabled = !powered
                onOpenPage: root.page = "bluetooth"
            }
            Tile {
                active: Notifs.dnd
                icon: Notifs.dnd ? Icons.bellOff : Icons.bell
                title: "Do not disturb"
                subtitle: Notifs.dnd ? "On" : "Off"
                onClicked: Notifs.dnd = !Notifs.dnd
            }
            Tile {
                active: root.idle.inhibited
                icon: Icons.coffee
                title: "Keep awake"
                subtitle: root.idle.inhibited ? "On" : "Off"
                onClicked: root.idle.inhibited = !root.idle.inhibited
            }
            Tile {
                active: !Power.balanced
                hasPage: true
                icon: Power.current.icon
                title: "Power"
                subtitle: Power.current.label
                onClicked: Power.cycle(1)
                onOpenPage: root.page = "power"
            }
            Tile {
                readonly property bool muted: Audio.input?.muted ?? true

                active: !muted
                icon: muted ? Icons.micOff : Icons.mic
                title: "Microphone"
                subtitle: !Audio.input ? "Unavailable" : muted ? "Muted" : `${Math.round(Audio.input.volume * 100)}%`
                onClicked: Audio.toggleMute(Audio.input)
            }
        }

        VolumeRow {
            audio: Audio.output
            icon: Audio.outputIcon
            hasPage: true
            onOpenPage: root.page = "sound"
        }

        MediaCard {
            live: root.open
        }

        Separator {}

        NotificationList {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    Loader {
        anchors.fill: parent
        anchors.margins: 12
        active: root.page !== ""
        sourceComponent: root.page === "sound" ? soundPage : root.page === "bluetooth" ? bluetoothPage : powerPage
    }

    Component {
        id: soundPage
        SoundPage {
            onBack: root.page = ""
        }
    }
    Component {
        id: bluetoothPage
        BluetoothPage {
            onBack: root.page = ""
        }
    }
    Component {
        id: powerPage
        PowerPage {
            onBack: root.page = ""
        }
    }

    component Stat: Row {
        property alias icon: statIcon.text
        property alias text: statText.text
        property color color: Theme.text

        spacing: 6

        Icon {
            id: statIcon
            anchors.verticalCenter: parent.verticalCenter
            color: parent.color
        }
        BarText {
            id: statText
            anchors.verticalCenter: parent.verticalCenter
            color: parent.color
        }
    }
}
