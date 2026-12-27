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
    property var times: ({})          // notification id → arrival time
    readonly property var history: loader.item ? loader.item.trackedNotifications.values.slice().reverse() : []

    function dismiss(n) {
        popups = popups.filter(p => p !== n);
    }
    function clearAll() {
        for (const n of history.slice())
            n.dismiss();
        popups = [];
        unread = 0;
    }
    function timeOf(n) {
        const t = times[n.id];
        if (!t)
            return "";
        const mins = Math.floor((Date.now() - t) / 60000);
        return mins < 1 ? "now" : mins < 60 ? mins + " min" : Qt.formatTime(new Date(t), "HH:mm");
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
                root.times[n.id] = Date.now();
                root.unread++;
                if (!Config.s.dnd || n.urgency === NotificationUrgency.Critical)
                    root.popups = [n].concat(root.popups).slice(0, 4);
                n.closed.connect(() => root.dismiss(n));
            }
        }
    }
}
