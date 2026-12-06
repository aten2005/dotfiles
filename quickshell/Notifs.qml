pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon (org.freedesktop.Notifications). Only one daemon can own the bus
// name, so mako/dunst must not be running alongside this.
Singleton {
    id: root

    property bool dnd: false
    // Notifications currently shown as popups; the rest stay in `history` until dismissed.
    property var popups: []
    // Newest first.
    readonly property var history: [...server.trackedNotifications.values].reverse()

    function hidePopup(n) {
        popups = popups.filter(p => p !== n);
        // Transient notifications don't belong in history.
        if (n.transient)
            n.expire();
    }

    function clearPopups() {
        for (const n of popups)
            hidePopup(n);
    }

    function dismissAll() {
        for (const n of [...server.trackedNotifications.values])
            n.dismiss();
    }

    // Runs the "default" action (what clicking the notification should do), then closes it.
    function activate(n) {
        const action = n.actions.find(a => a.identifier === "default");
        if (action)
            action.invoke();
        else
            n.dismiss();
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true;
            n.closed.connect(() => root.popups = root.popups.filter(p => p !== n));
            if (root.popups.includes(n))
                return;
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [n, ...root.popups];
            else if (n.transient)
                n.expire();
        }
    }
}
