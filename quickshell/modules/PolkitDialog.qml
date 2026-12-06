import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import ".."

// Polkit authentication agent. Only one agent can register per session, so no other
// polkit agent (hyprpolkitagent, polkit-kde, …) should be running alongside this.
Scope {
    id: root

    readonly property var flow: agent.flow

    PolkitAgent {
        id: agent
    }

    PanelWindow {
        visible: agent.isActive && root.flow !== null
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
        WlrLayershell.namespace: "quickshell-polkit"

        onVisibleChanged: if (visible) {
            password.text = "";
            password.forceActiveFocus();
        }

        Rectangle {
            anchors.centerIn: parent
            width: 420
            height: column.implicitHeight + 32
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            Column {
                id: column

                x: 16
                y: 16
                width: parent.width - 32
                spacing: 12

                Row {
                    width: parent.width
                    spacing: 10

                    BarText {
                        id: lockIcon
                        text: ""
                        font.pixelSize: 18
                    }
                    BarText {
                        width: parent.width - lockIcon.width - parent.spacing
                        anchors.verticalCenter: lockIcon.verticalCenter
                        text: "Authentication required"
                        font.bold: true
                    }
                }

                BarText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: root.flow?.message ?? ""
                }

                Rectangle {
                    width: parent.width
                    height: Theme.barHeight
                    color: "transparent"
                    border.color: password.activeFocus ? Theme.match : Theme.popupBorder
                    border.width: 1
                    opacity: password.enabled ? 1 : 0.5

                    TextInput {
                        id: password

                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.active
                        selectedTextColor: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontPixelSize + 1
                        clip: true
                        focus: true
                        enabled: root.flow?.isResponseRequired ?? false
                        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password

                        onEnabledChanged: if (enabled)
                            forceActiveFocus()

                        BarText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: password.text === ""
                            text: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password"
                            color: Theme.textDim
                            font.pixelSize: password.font.pixelSize
                        }

                        Keys.onReturnPressed: submit()
                        Keys.onEnterPressed: submit()
                        Keys.onEscapePressed: root.flow?.cancelAuthenticationRequest()

                        function submit() {
                            if (!root.flow || !enabled)
                                return;
                            root.flow.submit(text);
                            text = "";
                        }
                    }
                }

                BarText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    visible: text !== ""
                    text: root.flow?.supplementaryMessage || (root.flow?.failed ? "Authentication failed, try again" : "")
                    color: root.flow?.supplementaryIsError || root.flow?.failed ? Theme.urgent : Theme.textDim
                }
            }
        }
    }
}
