import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Editor for a tunnel's wg-quick config, opened from the WireGuard dropdown.
// Popups get no keyboard focus under mango, so this is its own layer surface.
Scope {
    id: root

    readonly property var editing: WireGuard.editing
    readonly property bool isNew: editing?.isNew ?? false
    readonly property string name: isNew ? nameInput.text.trim() : editing?.name ?? ""
    readonly property bool nameValid: /^[a-zA-Z0-9_=+.-]{1,15}$/.test(name)
    readonly property bool nameTaken: isNew && WireGuard.tunnels.some(t => t.name === name)

    property bool saving: false
    property bool confirmDelete: false
    property string error: ""

    function close() {
        WireGuard.editing = null;
    }

    function save() {
        if (saving)
            return;
        if (!nameValid) {
            error = "Name the tunnel with up to 15 letters, digits or _=+.-";
            nameInput.forceActiveFocus();
            return;
        }
        if (nameTaken) {
            error = `A tunnel named ${name} already exists`;
            return;
        }
        saving = true;
        error = "";
        WireGuard.save(name, editor.text, isNew, (ok, message) => {
            saving = false;
            if (ok)
                close();
            else
                error = message;
        });
    }

    function remove() {
        if (!confirmDelete) {
            confirmDelete = true;
            return;
        }
        saving = true;
        error = "";
        WireGuard.remove(name, (ok, message) => {
            saving = false;
            confirmDelete = false;
            if (ok)
                close();
            else
                error = message;
        });
    }

    onEditingChanged: if (editing) {
        nameInput.text = "";
        editor.text = editing.text;
        error = "";
        confirmDelete = false;
        saving = false;
    }

    PanelWindow {
        visible: root.editing !== null
        color: "#80000000"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        // Let go of the keyboard while saving, so the polkit prompt above can take it.
        WlrLayershell.keyboardFocus: root.saving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-wireguard"

        onVisibleChanged: if (visible)
            (root.isNew ? nameInput : editor).forceActiveFocus()

        Rectangle {
            anchors.centerIn: parent
            width: 640
            height: 520
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            FontMetrics {
                id: fontMetrics
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontPixelSize
            }

            Keys.onEscapePressed: root.close()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_S && event.modifiers & Qt.ControlModifier) {
                    root.save();
                    event.accepted = true;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Icon {
                        text: Icons.shield
                    }
                    BarText {
                        visible: !root.isNew
                        Layout.fillWidth: true
                        font.bold: true
                        text: root.name
                    }
                    Field {
                        visible: root.isNew
                        Layout.fillWidth: true
                        implicitHeight: Theme.barHeight
                        focused: nameInput.activeFocus

                        TextInput {
                            id: nameInput

                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            selectionColor: Theme.active
                            selectedTextColor: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontPixelSize
                            maximumLength: 15
                            clip: true
                            KeyNavigation.tab: editor

                            BarText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: nameInput.text === ""
                                color: Theme.textDim
                                text: "Tunnel name, e.g. wg1"
                            }
                        }
                    }
                }

                Field {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    focused: editor.activeFocus

                    Flickable {
                        id: flick

                        anchors.fill: parent
                        anchors.margins: 8
                        clip: true
                        contentWidth: editor.contentWidth
                        contentHeight: editor.contentHeight
                        boundsBehavior: Flickable.StopAtBounds

                        function ensureVisible(r) {
                            if (contentX >= r.x)
                                contentX = r.x;
                            else if (contentX + width <= r.x + r.width)
                                contentX = r.x + r.width - width;
                            if (contentY >= r.y)
                                contentY = r.y;
                            else if (contentY + height <= r.y + r.height)
                                contentY = r.y + r.height - height;
                        }

                        TextEdit {
                            id: editor

                            width: Math.max(implicitWidth, flick.width)
                            height: Math.max(implicitHeight, flick.height)
                            color: Theme.text
                            selectionColor: Theme.active
                            selectedTextColor: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontPixelSize
                            selectByMouse: true
                            tabStopDistance: 4 * fontMetrics.averageCharacterWidth
                            onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    BarText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontPixelSize - 1
                        color: root.error !== "" ? Theme.urgent : Theme.textDim
                        text: root.error !== "" ? root.error : root.saving ? "Saving…" : ""
                    }
                    Button {
                        visible: !root.isNew
                        icon: Icons.trash
                        label: root.confirmDelete ? "Delete for good" : "Delete"
                        danger: root.confirmDelete
                        onClicked: root.remove()
                    }
                    Button {
                        label: "Cancel"
                        shortcut: "Esc"
                        onClicked: root.close()
                    }
                    Button {
                        icon: Icons.save
                        label: "Save"
                        shortcut: "Ctrl+S"
                        onClicked: root.save()
                    }
                }
            }
        }
    }

    component Field: Rectangle {
        property bool focused

        color: "transparent"
        border.color: focused ? Theme.match : Theme.popupBorder
        border.width: 1
    }

    component Button: Rectangle {
        id: button

        property string icon
        property string label
        property string shortcut
        property bool danger
        signal clicked

        implicitWidth: buttonRow.implicitWidth + 16
        implicitHeight: 28
        opacity: root.saving ? 0.5 : 1
        color: danger ? Theme.urgent : buttonHover.hovered ? Theme.active : "transparent"
        border.color: Theme.popupBorder
        border.width: 1

        Row {
            id: buttonRow
            anchors.centerIn: parent
            spacing: 6

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.icon !== ""
                text: button.icon
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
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
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            enabled: !root.saving
            onTapped: button.clicked()
        }
    }
}
