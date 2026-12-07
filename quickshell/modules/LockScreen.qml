import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import ".."

// Session lock (ext-session-lock-v1), replacing swaylock. If quickshell dies while
// locked, the compositor keeps the session locked. `qs ipc call lock lock`.
Scope {
    id: root

    // True once the compositor confirms every output is covered. WlSessionLock.locked
    // can't be bound to: it only emits a change signal on unlock, never on lock.
    readonly property bool locked: sessionLock.secure

    property string message: ""
    property bool messageIsError: false
    property string pendingPassword: ""

    function lock() {
        sessionLock.locked = true;
    }

    function submit(password) {
        if (password === "")
            return;
        // PAM may ask for more than one response (e.g. an OTP after the password).
        if (pam.active && pam.responseRequired) {
            pam.respond(password);
            return;
        }
        if (pam.active)
            return;
        pendingPassword = password;
        message = "";
        if (!pam.start()) {
            pendingPassword = "";
            message = "Could not start authentication";
            messageIsError = true;
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }

        function isLocked(): bool {
            return root.locked;
        }
    }

    PamContext {
        id: pam

        // Same stack swaylock uses (/etc/pam.d/swaylock includes login).
        config: "login"

        onPamMessage: {
            if (responseRequired && root.pendingPassword !== "") {
                respond(root.pendingPassword);
                root.pendingPassword = "";
            } else if (message !== "") {
                root.message = message;
                root.messageIsError = messageIsError;
            }
        }

        onCompleted: result => {
            root.pendingPassword = "";
            if (result === PamResult.Success) {
                root.message = "";
                sessionLock.locked = false;
            } else {
                root.message = result === PamResult.MaxTries ? "Too many attempts" : "Wrong password";
                root.messageIsError = true;
            }
        }

        onError: error => {
            root.pendingPassword = "";
            root.message = "Authentication error: " + PamError.toString(error);
            root.messageIsError = true;
        }
    }

    WlSessionLock {
        id: sessionLock

        onSecureChanged: if (secure) {
            root.message = "";
        }

        WlSessionLockSurface {
            id: surface

            color: "black"

            Image {
                id: wallpaper

                anchors.fill: parent
                source: "file://" + Theme.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: wallpaper
                blurEnabled: true
                blur: 1
                blurMax: 64
                brightness: -0.25
            }

            SystemClock {
                id: clock
                precision: SystemClock.Minutes
            }

            Column {
                anchors.centerIn: parent
                spacing: 12

                BarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.pixelSize: 96
                    font.bold: true
                }

                BarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                    font.pixelSize: 20
                }

                Item {
                    width: 1
                    height: 24
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 320
                    height: 40
                    radius: height / 2
                    color: Theme.popup
                    border.color: root.messageIsError && root.message !== "" ? Theme.urgent : password.activeFocus ? Theme.match : Theme.popupBorder
                    border.width: 1

                    TextInput {
                        id: password

                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontPixelSize + 2
                        echoMode: pam.responseVisible ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "●"
                        clip: true
                        focus: true
                        enabled: !pam.active || pam.responseRequired

                        Component.onCompleted: forceActiveFocus()
                        onEnabledChanged: if (enabled)
                            forceActiveFocus()
                        onTextChanged: if (text !== "" && root.messageIsError)
                            root.message = ""

                        BarText {
                            anchors.centerIn: parent
                            visible: password.text === ""
                            text: pam.active && !pam.responseRequired ? "Checking…" : "Password"
                            color: Theme.textDim
                            font.pixelSize: password.font.pixelSize
                        }

                        Keys.onReturnPressed: submitText()
                        Keys.onEnterPressed: submitText()
                        Keys.onEscapePressed: text = ""

                        function submitText() {
                            root.submit(text);
                            text = "";
                        }
                    }
                }

                BarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Reserve the line so the field doesn't jump when a message appears.
                    text: root.message || " "
                    color: root.messageIsError ? Theme.urgent : Theme.textDim
                }
            }
        }
    }
}
