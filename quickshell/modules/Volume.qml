import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import ".."

// Output volume. Click for the mixer (devices and per-app volume), right click mutes.
Module {
    id: root

    required property var panel

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var audio: sink?.audio ?? null
    readonly property int percent: Math.round((audio?.volume ?? 0) * 100)
    readonly property var icons: [Icons.volume, Icons.volume1, Icons.volume2]
    readonly property real maxVolume: 1.5

    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: devices(PwNodeType.AudioSink)
    readonly property var sources: devices(PwNodeType.AudioSource)
    // Streams without an app name are internal (filter outputs, loopbacks).
    readonly property var streams: nodes.filter(n => n.type === PwNodeType.AudioOutStream && n.properties["application.name"])

    // Filter sinks (e.g. spotifast's) are hidden; AirPlay sinks go after local hardware.
    function devices(type) {
        const isNetwork = n => n.name.startsWith("raop_sink.");
        return nodes.filter(n => n.type === type && !n.properties["node.link-group"])
            .sort((a, b) => isNetwork(a) - isNetwork(b) || deviceName(a).localeCompare(deviceName(b)));
    }

    function nudge(audio, delta) {
        audio.volume = Math.max(0, Math.min(maxVolume, audio.volume + delta));
    }

    function deviceName(node) {
        return node.description || node.nickname || node.name;
    }

    icon: !audio ? "" : audio.muted ? Icons.volumeX : icons[Math.min(2, Math.floor(percent / 100 * 3))]
    text: audio ? `${percent}%` : ""
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton) {
            if (audio)
                audio.muted = !audio.muted;
        } else {
            dropdown.toggle();
        }
    }

    onWheel: wheel => {
        if (audio)
            nudge(audio, wheel.angleDelta.y > 0 ? 0.05 : -0.05);
    }

    // Node properties (used to filter the lists) are only filled in once a node is bound.
    PwObjectTracker {
        objects: root.nodes
    }

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        ColumnLayout {
            x: 12
            y: 12
            width: 340
            spacing: 6

            Heading {
                text: "Output"
            }
            VolumeRow {
                node: root.sink
                icon: !root.audio || root.audio.muted ? Icons.volumeX : Icons.volume2
            }
            DeviceList {
                devices: root.sinks
                current: root.sink
                onPicked: node => Pipewire.preferredDefaultAudioSink = node
            }

            Separator {}

            Heading {
                text: "Input"
            }
            VolumeRow {
                node: root.source
                icon: root.source?.audio?.muted ?? true ? Icons.micOff : Icons.mic
            }
            DeviceList {
                devices: root.sources
                current: root.source
                onPicked: node => Pipewire.preferredDefaultAudioSource = node
            }

            Separator {}

            Heading {
                text: "Apps"
            }
            // Fixed height: mango doesn't resize an open popup.
            Item {
                Layout.fillWidth: true
                implicitHeight: 4 * 48

                BarText {
                    anchors.centerIn: parent
                    visible: root.streams.length === 0
                    color: Theme.textDim
                    text: "No apps playing audio"
                }

                ListView {
                    anchors.fill: parent
                    clip: true
                    model: root.streams
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: StreamRow {}
                }
            }
        }
    }

    component Heading: BarText {
        Layout.fillWidth: true
        color: Theme.textDim
        font.pixelSize: Theme.fontPixelSize - 1
    }

    component Separator: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Theme.popupBorder
    }

    component MuteButton: IconButton {
        property var audio
        checked: audio?.muted ?? false
        onClicked: if (audio)
            audio.muted = !audio.muted
    }

    component VolumeRow: RowLayout {
        id: volumeRow

        property var node
        property alias icon: mute.icon
        readonly property var audio: node?.audio ?? null

        Layout.fillWidth: true
        spacing: 8
        enabled: audio !== null

        MuteButton {
            id: mute
            audio: volumeRow.audio
        }
        Slider {
            Layout.fillWidth: true
            to: root.maxVolume
            value: volumeRow.audio?.volume ?? 0
            fill: volumeRow.audio?.muted ? Theme.textDim : Theme.text
            onMoved: v => volumeRow.audio.volume = v
        }
        BarText {
            Layout.preferredWidth: 40
            horizontalAlignment: Text.AlignRight
            text: `${Math.round((volumeRow.audio?.volume ?? 0) * 100)}%`
        }
    }

    // Only shown when there is more than one device to pick from.
    component DeviceList: ListView {
        id: list

        property var devices
        property var current
        signal picked(var node)

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(devices.length, 5) * 30 - 2
        visible: devices.length > 1
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: devices

        delegate: Rectangle {
            id: device

            required property var modelData
            readonly property bool selected: modelData === list.current

            width: ListView.view.width
            implicitHeight: 28
            color: selected ? Theme.active : deviceHover.hovered ? Theme.hover : "transparent"

            BarText {
                anchors.left: parent.left
                anchors.right: check.left
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.deviceName(device.modelData)
            }
            Icon {
                id: check
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: device.selected
                text: Icons.check
            }

            HoverHandler {
                id: deviceHover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: list.picked(device.modelData)
            }
        }
    }

    component StreamRow: Item {
        id: stream

        required property var modelData
        readonly property var node: modelData
        readonly property var props: node.properties
        readonly property string iconName: props["application.icon-name"] ?? ""
        readonly property string media: props["media.name"] ?? ""

        width: ListView.view.width
        implicitHeight: 48

        RowLayout {
            anchors.fill: parent
            spacing: 8

            Item {
                implicitWidth: 26
                implicitHeight: 26

                IconImage {
                    id: appIcon
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: stream.iconName ? Quickshell.iconPath(stream.iconName, true) : ""
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !appIcon.visible
                    text: Icons.appFallback
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    BarText {
                        text: stream.props["application.name"] ?? root.deviceName(stream.node)
                    }
                    BarText {
                        Layout.fillWidth: true
                        visible: stream.media !== ""
                        elide: Text.ElideRight
                        color: Theme.textDim
                        font.pixelSize: Theme.fontPixelSize - 2
                        text: stream.media
                    }
                }
                Slider {
                    Layout.fillWidth: true
                    to: root.maxVolume
                    value: stream.node.audio.volume
                    fill: stream.node.audio.muted ? Theme.textDim : Theme.text
                    onMoved: v => stream.node.audio.volume = v
                }
            }

            BarText {
                Layout.preferredWidth: 40
                horizontalAlignment: Text.AlignRight
                text: `${Math.round(stream.node.audio.volume * 100)}%`
            }
            MuteButton {
                audio: stream.node.audio
                icon: stream.node.audio.muted ? Icons.volumeX : Icons.volume2
            }
        }
    }
}
