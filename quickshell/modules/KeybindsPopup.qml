import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "keybinds.js" as Keybinds

// Cheat sheet of mango's binds, read live from its config, plus the launcher's own keys.
// `qs ipc call keybinds toggle` opens it.
Scope {
    id: root

    property bool open: false
    property string query: ""
    property var groups: []

    readonly property var launcherGroup: ({
            title: "Launcher",
            rows: [
                {
                    keys: ["Ctrl", "Tab"],
                    desc: "Next tab"
                },
                {
                    keys: ["Alt", "J / K"],
                    desc: "Next / previous result"
                },
                {
                    keys: ["Shift", "Enter"],
                    desc: "Paste or type the result"
                },
                {
                    keys: ["Ctrl", "Enter"],
                    desc: "Run command in terminal"
                },
                {
                    keys: ["Shift", "Del"],
                    desc: "Remove clipboard entry"
                },
                {
                    keys: ["Ctrl", "O"],
                    desc: "Show in file manager"
                },
                {
                    keys: ["Ctrl", "T"],
                    desc: "Open terminal here"
                },
                {
                    keys: ["Ctrl", "H"],
                    desc: "Toggle dotfiles"
                },
                {
                    keys: ["!"],
                    desc: "Run a command (All tab)"
                },
                {
                    keys: ["'"],
                    desc: "Search subfolders (Files tab)"
                },
                {
                    keys: ["g"],
                    desc: "Search Google"
                },
                {
                    keys: ["gh"],
                    desc: "Search GitHub"
                },
                {
                    keys: ["yt"],
                    desc: "Search YouTube"
                }
            ]
        })
    readonly property var allGroups: groups.concat([launcherGroup])
    readonly property var shown: Keybinds.filter(allGroups, query.trim().toLowerCase())
    readonly property int count: allGroups.reduce((n, g) => n + g.rows.length, 0)

    IpcHandler {
        target: "keybinds"

        function toggle(): void {
            root.open = !root.open;
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/mango/config.conf"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.groups = Keybinds.parse(text())
    }

    component KeyChip: Rectangle {
        property alias text: label.text

        implicitWidth: Math.max(22, label.implicitWidth + 12)
        implicitHeight: 20
        color: Theme.active
        border.color: Theme.popupBorder
        border.width: 1

        BarText {
            id: label
            anchors.centerIn: parent
            font.pixelSize: Theme.fontPixelSize - 1
        }
    }

    PanelWindow {
        visible: root.open
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-keybinds"

        onVisibleChanged: {
            if (!visible)
                return;
            search.text = "";
            flick.contentY = 0;
            search.forceActiveFocus();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Rectangle {
            id: frame

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round((parent.height - height) / 2)
            width: Math.min(1080, parent.width - 80)
            height: column.implicitHeight + 24
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: column

                x: 12
                y: 12
                width: parent.width - 24
                spacing: 8

                Item {
                    width: parent.width
                    height: Theme.barHeight

                    Icon {
                        id: searchIcon
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 4
                        text: Icons.keyboard
                        color: Theme.textDim
                    }

                    TextInput {
                        id: search

                        anchors.left: searchIcon.right
                        anchors.leftMargin: 10
                        anchors.right: countLabel.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        selectionColor: Theme.active
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontPixelSize + 1
                        clip: true
                        onTextChanged: {
                            root.query = text;
                            flick.contentY = 0;
                        }

                        BarText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: "Search keybinds…"
                            color: Theme.textDim
                            font.pixelSize: search.font.pixelSize
                        }

                        Keys.onPressed: event => {
                            const step = event.key === Qt.Key_PageDown ? flick.height * 0.8 : event.key === Qt.Key_PageUp ? -flick.height * 0.8 : event.key === Qt.Key_Down ? 60 : event.key === Qt.Key_Up ? -60 : 0;
                            if (event.key === Qt.Key_Escape)
                                root.open = false;
                            else if (step !== 0)
                                flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + step));
                            else
                                return;
                            event.accepted = true;
                        }
                    }

                    BarText {
                        id: countLabel
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.textDim
                        text: root.query.trim() === "" ? root.count : root.shown.reduce((n, g) => n + g.rows.length, 0)
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.popupBorder
                }

                Flickable {
                    id: flick

                    width: parent.width
                    height: Math.min(Math.max(columns.implicitHeight, Theme.barHeight), (frame.parent?.height ?? 800) * 0.8 - Theme.barHeight - 41)
                    contentHeight: columns.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    BarText {
                        visible: root.shown.length === 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textDim
                        text: "No matches"
                    }

                    Row {
                        id: columns

                        readonly property int count: width >= 900 ? 3 : 2

                        width: flick.width
                        spacing: 28

                        Repeater {
                            model: Keybinds.columns(root.shown, columns.count)

                            Column {
                                required property var modelData

                                width: (columns.width - columns.spacing * (columns.count - 1)) / columns.count
                                spacing: 14

                                Repeater {
                                    model: parent.modelData

                                    Column {
                                        id: group

                                        required property var modelData

                                        width: parent.width
                                        spacing: 2

                                        BarText {
                                            height: 24
                                            color: Theme.textDim
                                            font.pixelSize: Theme.fontPixelSize - 2
                                            font.bold: true
                                            text: group.modelData.title
                                        }

                                        Repeater {
                                            model: group.modelData.rows

                                            Item {
                                                id: bind

                                                required property var modelData

                                                width: group.width
                                                height: 26

                                                BarText {
                                                    anchors.left: parent.left
                                                    anchors.right: chips.left
                                                    anchors.rightMargin: 10
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    elide: Text.ElideRight
                                                    color: bind.modelData.raw ? Theme.textDim : Theme.text
                                                    font.pixelSize: Theme.fontPixelSize - 1
                                                    text: bind.modelData.desc
                                                }

                                                Row {
                                                    id: chips
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    spacing: 3

                                                    Repeater {
                                                        model: bind.modelData.keys

                                                        KeyChip {
                                                            required property var modelData
                                                            text: modelData
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
