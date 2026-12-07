import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Now playing, from MPRIS. Click for controls, right click plays or pauses.
Module {
    id: root

    required property var panel

    readonly property var player: Players.active
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""

    icon: !player ? "" : player.isPlaying ? Icons.audioLines : Icons.disc
    text: !player ? "" : artist && title ? `${artist} – ${title}` : title || player.identity
    maxTextWidth: 240
    color: player?.isPlaying ? Theme.text : Theme.textDim
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton)
            dropdown.toggle();
        else if (player?.canTogglePlaying)
            player.togglePlaying();
    }

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        ColumnLayout {
            x: 12
            y: 12
            width: 320
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 72
                    implicitHeight: 72
                    color: Theme.active

                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(144, 144)
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: !art.visible
                        font.pixelSize: 28
                        color: Theme.textDim
                        text: Icons.disc
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    BarText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.bold: true
                        text: root.title || "Nothing playing"
                    }
                    BarText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.artist
                    }
                    BarText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: Theme.textDim
                        font.pixelSize: Theme.fontPixelSize - 1
                        text: root.player?.trackAlbum ?? ""
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                // Kept in the layout when hidden so the popup height doesn't change.
                opacity: root.player?.lengthSupported && root.player.length > 0 ? 1 : 0

                Slider {
                    Layout.fillWidth: true
                    enabled: root.player?.canSeek ?? false
                    live: false
                    step: 0
                    to: Math.max(1, root.player?.length ?? 1)
                    value: root.player?.position ?? 0
                    onMoved: v => root.player.position = v
                }
                RowLayout {
                    Layout.fillWidth: true

                    TimeText {
                        Layout.fillWidth: true
                        text: Players.formatTime(root.player?.position ?? 0)
                    }
                    TimeText {
                        text: Players.formatTime(root.player?.length ?? 0)
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 12

                IconButton {
                    enabled: root.player?.canGoPrevious ?? false
                    opacity: enabled ? 1 : 0.4
                    icon: Icons.skipBack
                    onClicked: root.player.previous()
                }
                IconButton {
                    implicitWidth: 34
                    implicitHeight: 34
                    enabled: root.player?.canTogglePlaying ?? false
                    opacity: enabled ? 1 : 0.4
                    checked: true
                    icon: root.player?.isPlaying ? Icons.pause : Icons.play
                    onClicked: root.player.togglePlaying()
                }
                IconButton {
                    enabled: root.player?.canGoNext ?? false
                    opacity: enabled ? 1 : 0.4
                    icon: Icons.skipForward
                    onClicked: root.player.next()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: Players.players.length > 1
                spacing: 2

                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 6
                    implicitHeight: 1
                    color: Theme.popupBorder
                }

                Repeater {
                    model: Players.players

                    Rectangle {
                        id: option

                        required property var modelData
                        readonly property bool selected: modelData === root.player

                        Layout.fillWidth: true
                        implicitHeight: 30
                        color: selected ? Theme.active : optionHover.hovered ? Theme.hover : "transparent"

                        Icon {
                            id: stateIcon
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            color: option.modelData.isPlaying ? Theme.text : Theme.textDim
                            text: option.modelData.isPlaying ? Icons.audioLines : Icons.disc
                        }
                        BarText {
                            anchors.left: stateIcon.right
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: option.modelData.identity
                        }

                        HoverHandler {
                            id: optionHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: Players.current = option.modelData
                        }
                    }
                }
            }
        }
    }

    // MPRIS doesn't push position updates, so poll while the controls are open.
    Timer {
        running: dropdown.visible && (root.player?.isPlaying ?? false)
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }

    component TimeText: BarText {
        color: Theme.textDim
        font.pixelSize: Theme.fontPixelSize - 2
    }
}
