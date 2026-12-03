import QtQuick
import Quickshell
import ".."

Module {
    id: root

    required property var panel

    text: Qt.formatDateTime(clock.date, "ddd dd HH:mm")
    clickable: true
    background: dropdown.visible ? Theme.active : "transparent"

    onClicked: dropdown.toggle()

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Dropdown {
        id: dropdown
        panel: root.panel
        module: root

        onVisibleChanged: if (visible) calendar.reset()

        Calendar {
            id: calendar
            x: 12
            y: 12
            today: clock.date
        }
    }
}
