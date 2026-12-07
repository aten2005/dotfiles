import QtQuick
import QtQuick.Layouts
import "../.."
import ".."

RowLayout {
    id: root

    property var audio
    property string icon
    property bool hasPage: false

    signal openPage

    Layout.fillWidth: true
    spacing: 8

    IconButton {
        enabled: root.audio !== null
        checked: root.audio?.muted ?? false
        icon: root.icon
        onClicked: Audio.toggleMute(root.audio)
    }
    Slider {
        Layout.fillWidth: true
        enabled: root.audio !== null
        to: Audio.maxVolume
        value: root.audio?.volume ?? 0
        fill: root.audio?.muted ? Theme.textDim : Theme.text
        onMoved: v => root.audio.volume = v
    }
    BarText {
        Layout.preferredWidth: 40
        horizontalAlignment: Text.AlignRight
        text: `${Math.round((root.audio?.volume ?? 0) * 100)}%`
    }
    IconButton {
        visible: root.hasPage
        icon: Icons.chevronRight
        onClicked: root.openPage()
    }
}
