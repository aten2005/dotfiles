pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Power profiles from the power-profiles D-Bus API (tuned-ppd on this machine).
Singleton {
    id: root

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Power saver",
            icon: Icons.leaf
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced",
            icon: Icons.scale
        },
        {
            value: PowerProfile.Performance,
            label: "Performance",
            icon: Icons.rocket
        }
    ].filter(p => p.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
    readonly property int currentIndex: profiles.findIndex(p => p.value === PowerProfiles.profile)
    readonly property var current: profiles[currentIndex] ?? profiles[1]
    readonly property bool balanced: PowerProfiles.profile === PowerProfile.Balanced
    readonly property bool degraded: PowerProfiles.profile === PowerProfile.Performance && PowerProfiles.degradationReason !== PerformanceDegradationReason.None
    readonly property string degradedReason: PerformanceDegradationReason.toString(PowerProfiles.degradationReason)

    function set(value) {
        PowerProfiles.profile = value;
    }

    function cycle(step) {
        const n = profiles.length;
        PowerProfiles.profile = profiles[(currentIndex + step + n) % n].value;
    }
}
