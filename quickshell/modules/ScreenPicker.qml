import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Screen share source picker for xdg-desktop-portal-wlr, driven by
// ../xdg-desktop-portal-wlr/chooser. Gets the portal's dmenu lines and writes the
// picked line (or nothing, to decline) to the chooser's reply fifo.
Scope {
    id: root

    property var sources: []
    property string replyPath: ""
    property string pendingOptions: ""
    property string snapshotDir: ""
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") + "/screen-chooser"
    readonly property bool open: replyPath !== "" && sources.length > 0

    // Portal lines are "Monitor: <output>", and "Window: <id>" or "Window: <title> (<id>)"
    // where <id> is the ext-foreign-toplevel identifier mango reports per client.
    function parse(line, clients) {
        const monitor = line.match(/^Monitor: (\S+)/);
        if (monitor) {
            const screen = Quickshell.screens.find(s => s.name === monitor[1]) ?? null;
            return {
                line,
                screen,
                client: null,
                title: monitor[1],
                subtitle: screen ? `${screen.width}×${screen.height}` : "",
                icon: ""
            };
        }
        const window = line.match(/^Window: (?:(.*) \()?([0-9a-f]+)\)?$/);
        const client = window ? clients[window[2]] ?? null : null;
        const entry = client ? DesktopEntries.heuristicLookup(client.appid) : null;
        const visible = client?.is_visible && !client.is_minimized;
        return {
            line,
            screen: visible ? Quickshell.screens.find(s => s.name === client.monitor) ?? null : null,
            client,
            title: client?.title || window?.[1] || "Unknown window",
            subtitle: entry?.name ?? client?.appid ?? "",
            icon: entry?.icon ?? ""
        };
    }

    function finish(line) {
        if (replyPath === "")
            return;
        writer.command = ["sh", "-c", '[ -p "$2" ] && timeout 2 sh -c \'printf "%s\\n" "$1" > "$2"\' sh "$1" "$2"', "sh", line, replyPath];
        writer.running = true;
        replyPath = "";
        sources = [];
    }

    IpcHandler {
        target: "screenpicker"

        function pick(options: string, reply: string): void {
            root.finish("");
            root.pendingOptions = options;
            root.replyPath = reply;
            // Snapshots are taken before the picker opens so previews don't show the picker.
            root.snapshotDir = `${root.runtimeDir}/previews/${Date.now()}`;
            clientList.command = ["sh", "-c", 'dir=$1; shift; rm -rf "${dir%/*}"; mkdir -p "$dir"; for o; do grim -o "$o" "$dir/$o.png" & done; wait; mmsg get all-clients', "sh", root.snapshotDir, ...Quickshell.screens.map(s => s.name)];
            clientList.running = true;
        }

        function cancel(reply: string): void {
            if (reply === root.replyPath) {
                root.replyPath = "";
                root.sources = [];
            }
        }
    }

    Process {
        id: clientList
        stdout: StdioCollector {
            onStreamFinished: {
                const clients = {};
                try {
                    for (const c of JSON.parse(text).clients)
                        clients[c.foreign_toplevel_id] = c;
                } catch (e) {
                    console.warn("screenpicker: bad mango client list:", e);
                }
                root.sources = root.pendingOptions.split("\n").filter(l => l.trim() !== "").map(l => root.parse(l, clients));
            }
        }
    }

    Process {
        id: writer
    }

    PanelWindow {
        visible: root.open
        color: "#80000000"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-screenpicker"

        onVisibleChanged: if (visible) {
            grid.currentIndex = 0;
            grid.forceActiveFocus();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.finish("")
        }

        Rectangle {
            id: frame

            readonly property int columns: Math.max(1, Math.min(root.sources.length, 4))

            anchors.centerIn: parent
            width: columns * grid.cellWidth + 24
            height: Math.min(header.height + grid.contentHeight + 36, parent.height * 0.8)
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            MouseArea {
                anchors.fill: parent
            }

            BarText {
                id: header
                x: 16
                y: 12
                height: Theme.barHeight
                text: "Share your screen"
                font.bold: true
            }

            GridView {
                id: grid

                x: 12
                y: header.y + header.height
                width: frame.columns * cellWidth
                height: parent.height - y - 12
                clip: true
                cellWidth: 296
                cellHeight: 214
                model: root.sources
                keyNavigationWraps: true
                focus: true
                highlightFollowsCurrentItem: false

                Keys.onReturnPressed: root.finish(root.sources[currentIndex]?.line ?? "")
                Keys.onEnterPressed: root.finish(root.sources[currentIndex]?.line ?? "")
                Keys.onEscapePressed: root.finish("")
                Keys.onTabPressed: moveCurrentIndexRight()
                Keys.onBacktabPressed: moveCurrentIndexLeft()

                delegate: Item {
                    id: card

                    required property var modelData
                    required property int index
                    readonly property bool selected: GridView.isCurrentItem

                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        color: card.selected ? Theme.active : hover.hovered ? Theme.hover : "transparent"
                        border.color: card.selected ? Theme.match : "transparent"
                        border.width: 1

                        Rectangle {
                            id: preview

                            x: 8
                            y: 8
                            width: parent.width - 16
                            height: 158
                            color: "#1e2229"

                            // Windows are previewed by cropping their monitor's snapshot to the
                            // window's rectangle, so only windows on screen get a preview.
                            Item {
                                id: crop

                                readonly property var client: card.modelData.client
                                readonly property var screen: card.modelData.screen
                                readonly property rect area: client && screen ? Qt.rect(client.x - screen.x, client.y - screen.y, client.width, client.height) : Qt.rect(0, 0, screen?.width ?? 16, screen?.height ?? 9)
                                readonly property real scale: Math.min(preview.width / area.width, preview.height / area.height)

                                anchors.centerIn: parent
                                width: area.width * scale
                                height: area.height * scale
                                clip: true
                                visible: screen !== null

                                Image {
                                    id: capture
                                    x: -crop.area.x * crop.scale
                                    y: -crop.area.y * crop.scale
                                    width: (crop.screen?.width ?? 0) * crop.scale
                                    height: (crop.screen?.height ?? 0) * crop.scale
                                    source: crop.screen ? `file://${root.snapshotDir}/${crop.screen.name}.png` : ""
                                    smooth: true
                                    mipmap: true
                                    asynchronous: true
                                }
                            }

                            Image {
                                id: bigIcon
                                anchors.centerIn: parent
                                width: 48
                                height: 48
                                visible: !crop.visible && card.modelData.icon !== ""
                                source: visible ? Quickshell.iconPath(card.modelData.icon, true) : ""
                                sourceSize: Qt.size(96, 96)
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: crop.visible ? capture.status !== Image.Ready : bigIcon.status !== Image.Ready
                                text: card.modelData.client ? Icons.appFallback : Icons.laptop
                                color: Theme.textDim
                                font.pixelSize: 32
                            }
                        }

                        Image {
                            id: appIcon
                            x: 8
                            anchors.top: preview.bottom
                            anchors.topMargin: 8
                            width: visible ? 16 : 0
                            height: 16
                            visible: card.modelData.icon !== ""
                            source: visible ? Quickshell.iconPath(card.modelData.icon, true) : ""
                            sourceSize: Qt.size(32, 32)
                        }

                        Column {
                            anchors.left: appIcon.right
                            anchors.leftMargin: appIcon.visible ? 6 : 0
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.top: preview.bottom
                            anchors.topMargin: 6

                            BarText {
                                width: parent.width
                                elide: Text.ElideRight
                                text: card.modelData.title
                            }
                            BarText {
                                width: parent.width
                                elide: Text.ElideRight
                                visible: text !== "" && text !== card.modelData.title
                                text: card.modelData.subtitle
                                color: Theme.textDim
                                font.pixelSize: Theme.fontPixelSize - 1
                            }
                        }
                    }

                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: root.finish(card.modelData.line)
                    }
                }
            }
        }
    }
}
