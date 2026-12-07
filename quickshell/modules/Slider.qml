import QtQuick
import ".."

// Horizontal slider. `moved` fires while dragging, or only on release when `live` is false.
Item {
    id: root

    property real value
    property real from: 0
    property real to: 1
    // Wheel step; 0 ignores the wheel.
    property real step: 0.05
    property bool live: true
    property color fill: Theme.text

    signal moved(real value)

    property real dragValue: value
    readonly property real shown: mouse.pressed ? dragValue : value
    readonly property real ratio: Math.max(0, Math.min(1, (shown - from) / (to - from)))

    function clamp(v) {
        return Math.max(from, Math.min(to, v));
    }

    implicitWidth: 160
    implicitHeight: 16
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Theme.active

        Rectangle {
            width: parent.width * root.ratio
            height: parent.height
            radius: parent.radius
            color: root.fill
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.ratio * (root.width - width)
        width: 12
        height: 12
        radius: 6
        color: root.fill
        visible: root.enabled && (mouse.containsMouse || mouse.pressed)
    }

    MouseArea {
        id: mouse

        function valueAt(x) {
            return root.from + Math.max(0, Math.min(1, x / width)) * (root.to - root.from);
        }

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        onPressed: m => {
            root.dragValue = valueAt(m.x);
            if (root.live)
                root.moved(root.dragValue);
        }
        onPositionChanged: m => {
            if (!pressed)
                return;
            root.dragValue = valueAt(m.x);
            if (root.live)
                root.moved(root.dragValue);
        }
        onReleased: if (!root.live)
            root.moved(root.dragValue)
        onWheel: w => {
            if (root.step > 0)
                root.moved(root.clamp(root.value + (w.angleDelta.y > 0 ? root.step : -root.step)));
        }
    }
}
