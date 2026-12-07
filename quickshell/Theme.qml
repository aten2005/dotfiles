pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property int barHeight: 30
    readonly property int modulePadding: 10
    readonly property int tagPadding: 11

    // Qt colors are #AARRGGBB.
    readonly property color strip: "#802b303b"
    readonly property color popup: "#2b303b"
    readonly property color popupBorder: "#64727d"
    readonly property color active: "#4c566a"
    readonly property color hover: "#1affffff"
    readonly property color urgent: "#eb4d4b"
    readonly property color text: "#ffffff"
    readonly property color textDim: "#a0a6ae"
    readonly property color match: "#88c0d0"
    readonly property color accent: "#5e81ac"
    readonly property color tile: "#0fffffff"

    readonly property string wallpaper: Quickshell.env("HOME") + "/.local/share/wallpapers/bear2better.png"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontPixelSize: 13
    readonly property string iconFamily: lucide.name
    readonly property int iconPixelSize: 15

    FontLoader {
        id: lucide
        source: Qt.resolvedUrl("fonts/lucide.ttf")
    }
}
