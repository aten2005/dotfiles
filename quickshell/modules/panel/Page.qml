import QtQuick
import QtQuick.Layouts
import "../.."
import ".."

// A detail page of the control center: back button, title, optional header actions.
ColumnLayout {
    id: root

    property string title
    default property alias content: body.data
    property alias actions: actionRow.data

    signal back

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        IconButton {
            icon: Icons.arrowLeft
            onClicked: root.back()
        }
        BarText {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: root.title
        }
        RowLayout {
            id: actionRow
            spacing: 8
        }
    }

    Separator {}

    ColumnLayout {
        id: body
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 6
    }
}
