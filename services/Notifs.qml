pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.config

// Bloom's notification server. While plasmashell runs, Plasma owns notifications, so this
// only switches on once Bloom is your shell.
Singleton {
    id: root

    readonly property bool active: !Bridge.plasmashell
    property var popups: []
    property int unread: 0
    readonly property var history: loader.item ? loader.item.trackedNotifications.values : []

    function dismiss(n) {
        popups = popups.filter(p => p !== n);
    }

    LazyLoader {
        id: loader
        active: root.active

        NotificationServer {
            keepOnReload: false
            actionsSupported: true
            imageSupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: true
            persistenceSupported: true

            onNotification: n => {
                n.tracked = true;
                root.unread++;
                if (!Config.s.dnd || n.urgency === NotificationUrgency.Critical)
                    root.popups = [n].concat(root.popups).slice(0, 4);
                n.closed.connect(() => root.dismiss(n));
            }
        }
    }
}
