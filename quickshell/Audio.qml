pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Pipewire devices and app streams for the volume icon and the sound page.
Singleton {
    id: root

    readonly property real maxVolume: 1.5

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var output: sink?.audio ?? null
    readonly property var input: source?.audio ?? null

    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: devices(PwNodeType.AudioSink)
    readonly property var sources: devices(PwNodeType.AudioSource)
    // Streams without an app name are internal (filter outputs, loopbacks).
    readonly property var streams: nodes.filter(n => n.type === PwNodeType.AudioOutStream && n.properties["application.name"])

    readonly property string outputIcon: !output || output.muted ? Icons.volumeX : [Icons.volume, Icons.volume1, Icons.volume2][Math.min(2, Math.floor(output.volume * 3))] ?? Icons.volume2

    // Filter sinks (e.g. spotifast's) are hidden; AirPlay sinks go after local hardware.
    function devices(type) {
        const isNetwork = n => n.name.startsWith("raop_sink.");
        return nodes.filter(n => n.type === type && !n.properties["node.link-group"])
            .sort((a, b) => isNetwork(a) - isNetwork(b) || deviceName(a).localeCompare(deviceName(b)));
    }

    function deviceName(node) {
        return node.description || node.nickname || node.name;
    }

    function nudge(audio, delta) {
        if (audio)
            audio.volume = Math.max(0, Math.min(maxVolume, audio.volume + delta));
    }

    function toggleMute(audio) {
        if (audio)
            audio.muted = !audio.muted;
    }

    // Node properties (used to filter the lists) are only filled in once a node is bound.
    PwObjectTracker {
        objects: root.nodes
    }
}
