import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import "../.."
import ".."

// The mixer: output and input devices with their volume, and per-app volume.
Page {
    id: root

    title: "Sound"

    Heading {
        text: "Output"
    }
    VolumeRow {
        audio: Audio.output
        icon: Audio.outputIcon
    }
    DeviceList {
        devices: Audio.sinks
        current: Audio.sink
        onPicked: node => Pipewire.preferredDefaultAudioSink = node
    }

    Separator {
        Layout.topMargin: 4
        Layout.bottomMargin: 4
    }

    Heading {
        text: "Input"
    }
    VolumeRow {
        audio: Audio.input
        icon: Audio.input?.muted ?? true ? Icons.micOff : Icons.mic
    }
    DeviceList {
        devices: Audio.sources
        current: Audio.source
        onPicked: node => Pipewire.preferredDefaultAudioSource = node
    }

    Separator {
        Layout.topMargin: 4
        Layout.bottomMargin: 4
    }

    Heading {
        text: "Apps"
    }
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        BarText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 16
            visible: Audio.streams.length === 0
            color: Theme.textDim
            text: "No apps playing audio"
        }

        ListView {
            anchors.fill: parent
            clip: true
            model: Audio.streams
            boundsBehavior: Flickable.StopAtBounds
            delegate: StreamRow {}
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
                text: Audio.deviceName(device.modelData)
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
                        text: stream.props["application.name"] ?? Audio.deviceName(stream.node)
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
                    to: Audio.maxVolume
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
            IconButton {
                checked: stream.node.audio.muted
                icon: stream.node.audio.muted ? Icons.volumeX : Icons.volume2
                onClicked: Audio.toggleMute(stream.node.audio)
            }
        }
    }
}
