pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Laptop battery state from UPower's display device; present is false on machines without one.
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool present: device.ready && device.isLaptopBattery
    readonly property int percent: Math.round(device.percentage * 100)
    readonly property bool charging: device.state === UPowerDeviceState.Charging
    readonly property bool plugged: !UPower.onBattery
    readonly property bool low: present && !plugged && percent <= 15
    readonly property real watts: device.changeRate

    readonly property string icon: charging ? Icons.batteryCharging : plugged ? Icons.plug : percent <= 15 ? Icons.batteryLow : percent <= 60 ? Icons.batteryMedium : Icons.batteryFull

    readonly property string status: {
        switch (device.state) {
        case UPowerDeviceState.Charging:
            return "Charging";
        case UPowerDeviceState.FullyCharged:
            return "Fully charged";
        case UPowerDeviceState.PendingCharge:
            return "Plugged in, not charging";
        default:
            return plugged ? "Plugged in" : "On battery";
        }
    }

    readonly property string remaining: charging && device.timeToFull > 0 ? `${duration(device.timeToFull)} until full` : !plugged && device.timeToEmpty > 0 ? `${duration(device.timeToEmpty)} left` : ""

    function duration(seconds) {
        const h = Math.floor(seconds / 3600);
        const m = Math.round(seconds % 3600 / 60);
        return h > 0 ? `${h}h ${m}m` : `${m}m`;
    }
}
