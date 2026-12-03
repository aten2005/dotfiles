import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

Item {
    id: root

    property date today: new Date()
    property int month: today.getMonth()
    property int year: today.getFullYear()

    function reset() {
        month = today.getMonth();
        year = today.getFullYear();
    }

    function shiftMonth(delta) {
        const d = new Date(year, month + delta, 1);
        month = d.getMonth();
        year = d.getFullYear();
    }

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.shiftMonth(event.angleDelta.y > 0 ? -1 : 1)
    }

    ColumnLayout {
        id: layout
        spacing: 8

        RowLayout {
            Layout.fillWidth: true

            IconButton {
                icon: Icons.chevronLeft
                onClicked: root.shiftMonth(-1)
            }
            BarText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM yyyy")

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.reset()
                }
            }
            IconButton {
                icon: Icons.chevronRight
                onClicked: root.shiftMonth(1)
            }
        }

        DayOfWeekRow {
            Layout.fillWidth: true
            locale: grid.locale
            delegate: BarText {
                required property string shortName
                text: shortName.slice(0, 2)
                color: Theme.textDim
                horizontalAlignment: Text.AlignHCenter
            }
        }

        MonthGrid {
            id: grid
            month: root.month
            year: root.year
            spacing: 2

            delegate: Rectangle {
                required property var model

                readonly property bool isToday: model.today
                readonly property bool inMonth: model.month === grid.month

                implicitWidth: 30
                implicitHeight: 26
                color: isToday ? Theme.active : "transparent"

                BarText {
                    anchors.centerIn: parent
                    text: parent.model.day
                    color: parent.inMonth ? Theme.text : Theme.textDim
                    opacity: parent.inMonth ? 1 : 0.5
                }
            }
        }
    }
}
