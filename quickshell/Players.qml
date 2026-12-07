pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Tracks MPRIS players and which one the bar and media keys control.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    // The last player that started playing, or the one picked in the media dropdown.
    property var current: null
    // Browsers expose a player per tab even with nothing loaded, so prefer ones with a track.
    readonly property var active: players.includes(current) ? current : players.find(p => p.isPlaying) ?? players.find(p => p.trackTitle) ?? players[0] ?? null

    function formatTime(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        const pad = n => String(n).padStart(2, "0");
        const h = Math.floor(s / 3600);
        return h > 0 ? `${h}:${pad(Math.floor(s / 60) % 60)}:${pad(s % 60)}` : `${Math.floor(s / 60)}:${pad(s % 60)}`;
    }

    Instantiator {
        model: Mpris.players

        Connections {
            required property var modelData

            target: modelData
            function onIsPlayingChanged() {
                if (modelData.isPlaying)
                    root.current = modelData;
            }
        }
    }

    IpcHandler {
        target: "media"

        function playPause(): void {
            if (root.active?.canTogglePlaying)
                root.active.togglePlaying();
        }
        function next(): void {
            if (root.active?.canGoNext)
                root.active.next();
        }
        function previous(): void {
            if (root.active?.canGoPrevious)
                root.active.previous();
        }
    }
}
