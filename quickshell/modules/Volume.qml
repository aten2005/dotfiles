import QtQuick
import Quickshell.Services.Pipewire
import ".."

Module {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property int percent: Math.round((audio?.volume ?? 0) * 100)
    readonly property var icons: [Icons.volume, Icons.volume1, Icons.volume2]
    readonly property real maxVolume: 1.5

    icon: !audio ? "" : audio.muted ? Icons.volumeX : icons[Math.min(2, Math.floor(percent / 100 * 3))]
    text: audio ? `${percent}%` : ""

    clickable: true
    onClicked: if (audio)
        audio.muted = !audio.muted

    onWheel: wheel => {
        if (!audio)
            return;
        const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
        audio.volume = Math.max(0, Math.min(maxVolume, audio.volume + step));
    }

    PwObjectTracker {
        objects: [root.sink]
    }
}
