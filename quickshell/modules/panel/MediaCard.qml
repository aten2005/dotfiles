import QtQuick
import QtQuick.Layouts
import "../.."
import ".."

// Now playing, from MPRIS. With several players, the player name cycles through them.
Rectangle {
    id: root

    // Polls the position while true; MPRIS doesn't push position updates.
    property bool live: false
    readonly property var player: Players.active

    function cyclePlayer() {
        const list = Players.players;
        Players.current = list[(list.indexOf(player) + 1) % list.length];
    }

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight + 24
    visible: player !== null
    color: Theme.tile

    ColumnLayout {
        id: content

        x: 12
        y: 12
        width: parent.width - 24
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                implicitWidth: 56
                implicitHeight: 56
                color: Theme.active

                Image {
                    id: art
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(112, 112)
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !art.visible
                    font.pixelSize: 24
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
                    text: root.player?.trackTitle || "Nothing playing"
                }
                BarText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    elide: Text.ElideRight
                    text: root.player?.trackArtist ?? ""
                }
                BarText {
                    id: playerName

                    readonly property bool switchable: Players.players.length > 1

                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: switchable && nameHover.hovered ? Theme.text : Theme.textDim
                    font.pixelSize: Theme.fontPixelSize - 2
                    text: (root.player?.identity ?? "") + (switchable ? ` · ${Players.players.indexOf(root.player) + 1}/${Players.players.length}` : "")

                    HoverHandler {
                        id: nameHover
                        enabled: playerName.switchable
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: playerName.switchable
                        onTapped: root.cyclePlayer()
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: (root.player?.lengthSupported ?? false) && root.player.length > 0
            spacing: 2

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
    }

    Timer {
        running: root.live && root.visible && (root.player?.isPlaying ?? false)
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
