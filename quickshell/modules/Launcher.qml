import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Replaces rofi: apps, cliphist history and a file browser in one window.
// `qs ipc call launcher <toggle|clipboard|files>` opens it in that mode.
Scope {
    id: root

    readonly property var modes: [
        {
            mode: "apps",
            label: "Apps"
        },
        {
            mode: "files",
            label: "Files"
        },
        {
            mode: "clipboard",
            label: "Clipboard"
        }
    ]

    property bool open: false
    property string mode: "apps"
    property string query: ""
    property var clipEntries: []
    property var fileEntries: []
    property bool showHidden: false

    readonly property string home: Quickshell.env("HOME")
    property string cwd: home

    readonly property bool wide: mode !== "apps"
    readonly property string q: query.trim().toLowerCase()
    readonly property var results: mode === "clipboard" ? filterClips(clipEntries, q) : mode === "files" ? filterFiles(fileEntries, q) : rankApps(DesktopEntries.applications.values, q)
    readonly property var current: results[list.currentIndex] ?? null

    readonly property string previewDir: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-clipboard"

    function toggle(newMode) {
        if (open && mode === newMode)
            open = false;
        else
            show(newMode);
    }

    function show(newMode) {
        mode = newMode;
        open = true;
        if (mode === "clipboard")
            restart(clipList);
        else if (mode === "files")
            restart(fileList);
    }

    function cycleMode(step) {
        const i = modes.findIndex(m => m.mode === mode);
        show(modes[(i + step + modes.length) % modes.length].mode);
    }

    function resetInput() {
        query = "";
        search.text = "";
        list.currentIndex = 0;
        list.positionViewAtBeginning();
        search.forceActiveFocus();
    }

    // Restarting a running Process in the same tick is unreliable, so wait for it to stop.
    function restart(proc) {
        if (proc.running) {
            proc.running = false;
            Qt.callLater(() => proc.running = true);
        } else {
            proc.running = true;
        }
    }

    function isSubsequence(q, s) {
        let i = 0;
        for (let j = 0; j < s.length && i < q.length; j++)
            if (s[j] === q[i])
                i++;
        return i === q.length;
    }

    // Apps

    function rankApps(entries, q) {
        const uses = history.counts;
        const scored = [];
        for (const app of entries) {
            if (app.noDisplay)
                continue;
            const score = q === "" ? 0 : appScore(app, q);
            if (score < 0)
                continue;
            scored.push({
                app,
                score: score + Math.log2(1 + (uses[app.id] ?? 0)) * 8
            });
        }
        scored.sort((a, b) => b.score - a.score || a.app.name.localeCompare(b.app.name));
        return scored.map(s => s.app);
    }

    // -1 means no match. Name matches beat matches on secondary fields.
    function appScore(app, q) {
        const name = app.name.toLowerCase();
        if (name.startsWith(q))
            return 100;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 80;
        if (name.includes(q))
            return 60;
        const extra = [app.genericName, app.comment, app.id, ...(app.keywords ?? [])].join(" ").toLowerCase();
        if (extra.includes(q))
            return 40;
        return isSubsequence(q, name) ? 20 : -1;
    }

    // Clipboard

    // `cliphist list` prints "<id>\t<preview>"; images preview as "[[ binary data 48 KiB png 1193x589 ]]".
    function parseClips(text) {
        const entries = [];
        for (const line of text.split("\n")) {
            const tab = line.indexOf("\t");
            if (tab < 0)
                continue;
            const preview = line.slice(tab + 1);
            const image = preview.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
            entries.push({
                id: line.slice(0, tab),
                text: preview,
                image: image !== null,
                size: image?.[1] ?? "",
                format: image?.[2] ?? "",
                dims: image ? `${image[3]}×${image[4]}` : ""
            });
        }
        return entries;
    }

    function filterClips(entries, q) {
        if (q === "")
            return entries;
        const words = q.split(/\s+/);
        return entries.filter(e => {
            const hay = (e.image ? `image ${e.format} ${e.dims}` : e.text).toLowerCase();
            return words.every(w => hay.includes(w));
        });
    }

    function deleteClip(item) {
        if (mode !== "clipboard" || !item)
            return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete', "sh", item.id]);
        const index = list.currentIndex;
        clipEntries = clipEntries.filter(e => e.id !== item.id);
        list.currentIndex = Math.min(index, list.count - 1);
    }

    // Files

    function prettyPath(path) {
        if (path === home)
            return "~";
        return path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }

    function joinPath(dir, name) {
        return dir === "/" ? "/" + name : `${dir}/${name}`;
    }

    function parentOf(path) {
        const i = path.lastIndexOf("/");
        return i <= 0 ? "/" : path.slice(0, i);
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function humanSize(bytes) {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let i = 0;
        while (bytes >= 1024 && i < units.length - 1) {
            bytes /= 1024;
            i++;
        }
        return `${i === 0 ? bytes : bytes.toFixed(1)} ${units[i]}`;
    }

    function fileGlyph(entry) {
        if (entry.dir)
            return Icons.folder;
        const ext = entry.name.includes(".") ? entry.name.split(".").pop().toLowerCase() : "";
        if (["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "avif", "heic"].includes(ext))
            return Icons.fileImage;
        if (["zip", "tar", "gz", "xz", "zst", "bz2", "7z", "rar", "rpm", "deb"].includes(ext))
            return Icons.fileArchive;
        if (["mp3", "flac", "wav", "ogg", "opus", "m4a"].includes(ext))
            return Icons.fileMusic;
        if (["c", "h", "cpp", "hpp", "rs", "go", "py", "js", "ts", "tsx", "jsx", "qml", "sh", "zsh", "lua", "java", "json", "toml", "yaml", "yml", "kdl", "conf", "html", "css"].includes(ext))
            return Icons.fileCode;
        if (["txt", "md", "pdf", "doc", "docx", "odt", "log", "csv", "tex"].includes(ext))
            return Icons.fileText;
        return Icons.file;
    }

    // Lines come from `find -printf '%Y\t%s\t%T@\t%f\n'`: type, size, mtime, name.
    function parseFiles(dir, text) {
        const entries = [];
        for (const line of text.split("\n")) {
            const parts = line.split("\t");
            if (parts.length < 4)
                continue;
            const name = parts.slice(3).join("\t");
            entries.push({
                name,
                path: joinPath(dir, name),
                dir: parts[0] === "d",
                size: Number(parts[1]),
                mtime: Number(parts[2])
            });
        }
        return entries;
    }

    function fileScore(name, q) {
        if (name.startsWith(q))
            return 3;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 2;
        if (name.includes(q))
            return 1;
        return isSubsequence(q, name) ? 0 : -1;
    }

    function filterFiles(entries, q) {
        const hidden = showHidden || q.startsWith(".");
        const scored = [];
        for (const entry of entries) {
            if (!hidden && entry.name.startsWith("."))
                continue;
            const score = q === "" ? 0 : fileScore(entry.name.toLowerCase(), q);
            if (score >= 0)
                scored.push({
                    entry,
                    score
                });
        }
        scored.sort((a, b) => b.score - a.score || b.entry.dir - a.entry.dir || a.entry.name.localeCompare(b.entry.name, undefined, {
            numeric: true,
            sensitivity: "base"
        }));
        return scored.map(s => s.entry);
    }

    function navigate(dir) {
        cwd = dir;
        fileEntries = [];
        resetInput();
        restart(fileList);
    }

    // Typing "/" or "~" jumps there; ending a name with "/" enters the best matching folder.
    function handleFileQuery(text) {
        if (text === "/" || text === "~" || text === "~/") {
            navigate(text === "/" ? "/" : home);
            return true;
        }
        if (text.length > 1 && text.endsWith("/")) {
            const name = text.slice(0, -1).toLowerCase();
            const dirs = results.filter(e => e.dir);
            const target = dirs.find(e => e.name.toLowerCase() === name) ?? dirs[0];
            if (target) {
                navigate(target.path);
                return true;
            }
        }
        return false;
    }

    function targetDir(item) {
        return !item ? cwd : item.dir ? item.path : parentOf(item.path);
    }

    function openInFileManager(item) {
        const showFile = item && !item.dir;
        const uri = fileUrl(showFile ? item.path : targetDir(item));
        Quickshell.execDetached(["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path", "/org/freedesktop/FileManager1", "--method", showFile ? "org.freedesktop.FileManager1.ShowItems" : "org.freedesktop.FileManager1.ShowFolders", `['${uri.replace(/'/g, "%27")}']`, ""]);
        open = false;
    }

    function openInTerminal(item) {
        Quickshell.execDetached(["kitty", "--directory", targetDir(item)]);
        open = false;
    }

    // Shared

    function activate(item) {
        if (!item)
            return;
        if (mode === "files") {
            if (item.dir)
                return navigate(item.path);
            Quickshell.execDetached(["xdg-open", item.path]);
        } else if (mode === "clipboard") {
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", item.id]);
        } else {
            history.counts[item.id] = (history.counts[item.id] ?? 0) + 1;
            history.countsChanged();
            historyFile.writeAdapter();
            item.execute();
        }
        open = false;
    }

    onOpenChanged: {
        if (!open)
            Quickshell.execDetached(["rm", "-rf", previewDir]);
    }

    onShowHiddenChanged: list.currentIndex = 0

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle("apps");
        }
        function clipboard(): void {
            root.toggle("clipboard");
        }
        function files(): void {
            root.toggle("files");
        }
        function show(): void {
            root.show("apps");
        }
        function hide(): void {
            root.open = false;
        }
    }

    FileView {
        id: historyFile
        path: Quickshell.statePath("launcher-history.json")
        watchChanges: false
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: history
            property var counts: ({})
        }
    }

    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clipEntries = root.parseClips(text)
        }
    }

    Process {
        id: fileList
        // The first output line echoes the directory, so a late result from a previous one is ignored.
        command: ["sh", "-c", 'printf "%s\\n" "$1"; find -H "$1" -mindepth 1 -maxdepth 1 -printf "%Y\\t%s\\t%T@\\t%f\\n" 2>/dev/null', "sh", root.cwd]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n");
                const dir = text.slice(0, nl);
                if (dir === root.cwd)
                    root.fileEntries = root.parseFiles(dir, text.slice(nl + 1));
            }
        }
    }

    // Loads what the preview pane shows for the selected clipboard entry or file.
    QtObject {
        id: preview

        property string key: ""
        property string text: ""
        property string imageSource: ""
        property string mime: ""
        property bool loading: false

        function load() {
            const item = root.open && root.wide ? root.current : null;
            const newKey = !item ? "" : root.mode === "clipboard" ? "clip:" + item.id : "file:" + item.path;
            if (newKey === key)
                return;
            key = newKey;
            text = "";
            imageSource = "";
            mime = "";
            loading = item !== null;
            if (!item)
                return;
            if (root.mode === "files") {
                previewReader.args = [key, "file", item.path];
            } else if (item.image) {
                previewReader.args = [key, "image", item.id, `${root.previewDir}/${item.id}.${item.format}`];
            } else {
                previewReader.args = [key, "clip", item.id];
            }
            root.restart(previewReader);
        }
    }

    Timer {
        id: previewDebounce
        interval: 40
        onTriggered: preview.load()
    }

    Connections {
        target: root
        function onCurrentChanged() {
            previewDebounce.restart();
        }
        function onOpenChanged() {
            previewDebounce.restart();
        }
    }

    // Output: the request key, a mime type, then a body (text, a listing, or an image path).
    Process {
        id: previewReader

        property var args: []

        command: ["sh", "-c", `
key=$1 kind=$2
printf '%s\\n' "$key"
case $kind in
clip) echo text/plain; cliphist decode "$3" | head -c 4096 ;;
image)
    mkdir -p "$(dirname "$4")" && { [ -s "$4" ] || cliphist decode "$3" > "$4"; }
    echo image/clipboard; printf '%s' "$4" ;;
file)
    if [ -d "$3" ]; then
        echo inode/directory
        ls -A --group-directories-first -p -- "$3" 2>&1 | head -200
        exit
    fi
    mime=$(file -b -L --mime-type -- "$3")
    echo "$mime"
    case $mime in
    text/*|application/json|application/xml|application/javascript|application/x-*script|application/toml|application/yaml|inode/x-empty)
        head -c 4096 -- "$3" ;;
    esac ;;
esac`, "sh", ...args]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                if (lines[0] !== preview.key)
                    return;
                const mime = lines[1] ?? "";
                const body = lines.slice(2).join("\n");
                preview.mime = mime;
                preview.loading = false;
                if (mime === "image/clipboard")
                    preview.imageSource = "file://" + body;
                else if (mime.startsWith("image/"))
                    preview.imageSource = root.fileUrl(previewReader.args[2]);
                else
                    preview.text = body.length >= 4096 ? body + "…" : body;
            }
        }
    }

    component ActionButton: Rectangle {
        id: button

        property string icon
        property string label
        property string shortcut
        signal clicked

        implicitWidth: buttonRow.implicitWidth + 16
        implicitHeight: 26
        color: buttonHover.hovered ? Theme.active : "transparent"
        border.color: Theme.popupBorder
        border.width: 1

        Row {
            id: buttonRow
            anchors.centerIn: parent
            spacing: 6

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: button.icon
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Theme.fontPixelSize - 1
                text: button.label
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.shortcut !== ""
                color: Theme.textDim
                font.pixelSize: Theme.fontPixelSize - 2
                text: button.shortcut
            }
        }

        HoverHandler {
            id: buttonHover
        }
        TapHandler {
            onTapped: button.clicked()
        }
    }

    PanelWindow {
        id: window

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
        WlrLayershell.namespace: "quickshell-launcher"

        onVisibleChanged: if (visible)
            root.resetInput()

        Connections {
            target: root
            function onModeChanged() {
                root.resetInput();
            }
        }

        // Click outside the menu to dismiss.
        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Rectangle {
            id: frame

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.2)
            width: root.wide ? 920 : 560
            height: column.implicitHeight + 24
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            // Swallow clicks so they don't reach the dismiss area.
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
                        text: root.mode === "files" ? Icons.folderOpen : Icons.search
                        color: Theme.textDim
                    }

                    BarText {
                        id: pathLabel

                        anchors.left: searchIcon.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.mode === "files"
                        width: visible ? Math.min(pathMetrics.advanceWidth + 1, 320) : 0
                        elide: Text.ElideLeft
                        color: pathHover.hovered ? Theme.text : Theme.textDim
                        font.pixelSize: Theme.fontPixelSize + 1
                        text: root.cwd === "/" ? "/" : root.prettyPath(root.cwd) + "/"

                        TextMetrics {
                            id: pathMetrics
                            font: pathLabel.font
                            text: pathLabel.text
                        }
                        HoverHandler {
                            id: pathHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: root.navigate(root.parentOf(root.cwd))
                        }
                    }

                    TextInput {
                        id: search

                        anchors.left: pathLabel.visible ? pathLabel.right : searchIcon.right
                        anchors.leftMargin: pathLabel.visible ? 0 : 10
                        anchors.right: count.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        selectionColor: Theme.active
                        selectedTextColor: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontPixelSize + 1
                        clip: true
                        focus: true

                        onTextChanged: {
                            if (root.mode === "files" && root.handleFileQuery(text))
                                return;
                            root.query = text;
                            list.currentIndex = 0;
                        }

                        BarText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: root.mode === "clipboard" ? "Search clipboard history…" : root.mode === "files" ? "" : "Search applications…"
                            color: Theme.textDim
                            font.pixelSize: search.font.pixelSize
                        }

                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier;
                            const shift = event.modifiers & Qt.ShiftModifier;
                            const files = root.mode === "files";
                            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                            if (event.key === Qt.Key_Escape) {
                                root.open = false;
                            } else if (files && (ctrl && (enter || event.key === Qt.Key_T))) {
                                root.openInTerminal(root.current);
                            } else if (files && ctrl && (event.key === Qt.Key_O || event.key === Qt.Key_E)) {
                                root.openInFileManager(root.current);
                            } else if (files && ctrl && event.key === Qt.Key_H) {
                                root.showHidden = !root.showHidden;
                            } else if (files && ((event.key === Qt.Key_Backspace && search.text === "") || (event.key === Qt.Key_Left && search.cursorPosition === 0 && search.selectedText === ""))) {
                                if (root.cwd !== "/")
                                    root.navigate(root.parentOf(root.cwd));
                            } else if (files && event.key === Qt.Key_Right && search.cursorPosition === search.text.length && (root.current?.dir ?? false)) {
                                root.navigate(root.current.path);
                            } else if (enter) {
                                root.activate(root.current);
                            } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                                root.cycleMode(event.key === Qt.Key_Backtab ? -1 : 1);
                            } else if (shift && event.key === Qt.Key_Delete) {
                                root.deleteClip(root.current);
                            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_N))) {
                                list.incrementCurrentIndex();
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_K || event.key === Qt.Key_P))) {
                                list.decrementCurrentIndex();
                            } else if (event.key === Qt.Key_PageDown) {
                                list.currentIndex = Math.min(list.count - 1, list.currentIndex + 8);
                            } else if (event.key === Qt.Key_PageUp) {
                                list.currentIndex = Math.max(0, list.currentIndex - 8);
                            } else {
                                return;
                            }
                            event.accepted = true;
                        }
                    }

                    BarText {
                        id: count
                        anchors.right: tabs.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.results.length
                        color: Theme.textDim
                    }

                    Row {
                        id: tabs
                        anchors.right: parent.right
                        height: parent.height

                        Repeater {
                            model: root.modes

                            Module {
                                required property var modelData
                                text: modelData.label
                                padding: Theme.tagPadding
                                background: root.mode === modelData.mode ? Theme.active : "transparent"
                                color: root.mode === modelData.mode ? Theme.text : Theme.textDim
                                onClicked: root.show(modelData.mode)
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.popupBorder
                }

                Item {
                    width: parent.width
                    height: (root.wide ? 10 : Math.max(1, Math.min(list.count, 10))) * list.rowHeight

                    BarText {
                        width: list.width
                        height: Theme.barHeight
                        visible: list.count === 0
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textDim
                        text: root.q !== "" ? "No matches" : root.mode === "clipboard" ? "Clipboard history is empty" : root.mode === "files" ? "Empty folder" : "No applications"
                    }

                    ListView {
                        id: list

                        readonly property int rowHeight: 36

                        width: root.wide ? parent.width - previewPane.width - 13 : parent.width
                        height: parent.height
                        clip: true
                        model: root.results
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        keyNavigationWraps: true

                        delegate: Rectangle {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool selected: ListView.isCurrentItem
                            readonly property var item: modelData

                            width: list.width
                            height: list.rowHeight
                            color: selected ? Theme.active : hover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                            Rectangle {
                                visible: row.selected
                                width: 2
                                height: parent.height
                                color: Theme.text
                            }

                            Image {
                                id: icon

                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                sourceSize: Qt.size(44, 44)
                                asynchronous: true
                                source: root.mode === "apps" ? Quickshell.iconPath(row.item.icon, true) : ""
                            }

                            Icon {
                                anchors.centerIn: icon
                                visible: icon.status !== Image.Ready
                                text: root.mode === "files" ? root.fileGlyph(row.item) : root.mode === "clipboard" ? (row.item.image ? Icons.image : Icons.text) : Icons.appFallback
                                color: root.mode === "files" && row.item.dir ? Theme.text : Theme.textDim
                            }

                            BarText {
                                id: name

                                anchors.left: icon.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, parent.width - 60)
                                elide: Text.ElideRight
                                text: {
                                    const item = row.item;
                                    if (root.mode === "files")
                                        return item.dir ? item.name + "/" : item.name;
                                    if (root.mode === "clipboard")
                                        return item.image ? "Image" : item.text.replace(/\s+/g, " ");
                                    return item.name;
                                }
                            }

                            BarText {
                                anchors.left: name.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: root.mode === "files" ? Text.AlignRight : Text.AlignLeft
                                elide: Text.ElideRight
                                color: Theme.textDim
                                font.pixelSize: Theme.fontPixelSize - 1
                                text: {
                                    const item = row.item;
                                    if (root.mode === "files")
                                        return item.dir ? "" : root.humanSize(item.size);
                                    if (root.mode === "clipboard")
                                        return item.image ? `${item.format} · ${item.dims} · ${item.size}` : "";
                                    return item.genericName || item.comment;
                                }
                            }

                            HoverHandler {
                                id: hover
                            }
                            TapHandler {
                                onTapped: list.currentIndex = row.index
                                onDoubleTapped: root.activate(row.item)
                            }
                        }
                    }

                    Rectangle {
                        visible: root.wide
                        x: list.width + 6
                        width: 1
                        height: parent.height
                        color: Theme.popupBorder
                    }

                    Item {
                        id: previewPane

                        readonly property var item: root.current
                        readonly property bool showsImage: preview.imageSource !== "" || (root.mode === "clipboard" && (item?.image ?? false))
                        readonly property bool fileMode: root.mode === "files"

                        visible: root.wide
                        anchors.right: parent.right
                        width: 360
                        height: parent.height

                        Item {
                            id: previewBody
                            anchors.top: parent.top
                            width: parent.width
                            height: parent.height - previewFooter.height - 10
                        }

                        Image {
                            anchors.fill: previewBody
                            visible: previewPane.showsImage
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            smooth: true
                            mipmap: true
                            sourceSize.width: width * 2
                            source: preview.imageSource

                            BarText {
                                anchors.centerIn: parent
                                visible: parent.status !== Image.Ready
                                color: Theme.textDim
                                text: parent.status === Image.Error ? "Can't preview this image" : "Loading…"
                            }
                        }

                        Text {
                            anchors.fill: previewBody
                            visible: !previewPane.showsImage && preview.text !== ""
                            text: preview.text
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            elide: Text.ElideRight
                            clip: true
                            color: preview.mime === "inode/directory" ? Theme.textDim : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontPixelSize - 1
                            lineHeight: 1.15
                        }

                        // Files with nothing to show: a large type glyph instead of an empty pane.
                        Column {
                            anchors.centerIn: previewBody
                            visible: previewPane.fileMode && !previewPane.showsImage && preview.text === "" && previewPane.item !== null
                            spacing: 10

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.pixelSize: 48
                                color: Theme.textDim
                                text: previewPane.item ? root.fileGlyph(previewPane.item) : ""
                            }
                            BarText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: Theme.textDim
                                text: preview.loading ? "" : preview.mime === "inode/directory" ? "Empty folder" : "No preview"
                            }
                        }

                        Column {
                            id: previewFooter

                            anchors.bottom: parent.bottom
                            width: parent.width
                            spacing: 8

                            BarText {
                                width: parent.width
                                elide: Text.ElideRight
                                color: Theme.textDim
                                font.pixelSize: Theme.fontPixelSize - 1
                                text: {
                                    const item = previewPane.item;
                                    if (!item)
                                        return "";
                                    if (root.mode === "clipboard") {
                                        if (item.image)
                                            return `${item.format.toUpperCase()} · ${item.dims} · ${item.size}`;
                                        const body = preview.text.replace(/\n$/, "");
                                        const lines = body.split("\n").length;
                                        return `${body.length} chars · ${lines} line${lines === 1 ? "" : "s"}`;
                                    }
                                    const modified = Qt.formatDateTime(new Date(item.mtime * 1000), "yyyy-MM-dd HH:mm");
                                    if (item.dir) {
                                        const n = preview.text === "" ? 0 : preview.text.replace(/\n$/, "").split("\n").length;
                                        return `${preview.loading ? "…" : n === 200 ? "200+ items" : `${n} item${n === 1 ? "" : "s"}`} · ${modified}`;
                                    }
                                    return [preview.mime, root.humanSize(item.size), modified].filter(Boolean).join(" · ");
                                }
                            }

                            Row {
                                visible: previewPane.fileMode
                                spacing: 6

                                ActionButton {
                                    icon: Icons.folderOpen
                                    label: "Files"
                                    shortcut: "^O"
                                    onClicked: root.openInFileManager(root.current)
                                }
                                ActionButton {
                                    icon: Icons.terminal
                                    label: "Terminal"
                                    shortcut: "^T"
                                    onClicked: root.openInTerminal(root.current)
                                }
                                ActionButton {
                                    icon: Icons.eyeOff
                                    label: root.showHidden ? "Hide dotfiles" : "Dotfiles"
                                    shortcut: "^H"
                                    onClicked: root.showHidden = !root.showHidden
                                }
                            }
                        }
                    }
                }

                BarText {
                    width: parent.width
                    visible: root.wide
                    elide: Text.ElideRight
                    color: Theme.textDim
                    font.pixelSize: Theme.fontPixelSize - 2
                    text: root.mode === "files" ? "Enter open  ·  ← up  ·  → into folder  ·  ~ or / jump  ·  Ctrl+Tab switch mode" : "Enter copy  ·  Shift+Del remove  ·  Ctrl+Tab switch mode"
                }
            }
        }
    }
}
