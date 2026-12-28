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
    // The buttons to show. "default" is what clicking the notification does, not a button, and
    // some apps (e.g. Shelly) send it with no label at all.
    function actionsOf(n) {
        return (n?.actions ?? []).filter(a => a.identifier !== "default" && (a.text ?? "").trim() !== "");
    }
    // Clicking a notification: its default action if it has one, otherwise bring up its app.
    function open(n) {
        if (!n)
            return;
        const def = (n.actions ?? []).find(a => a.identifier === "default");
        if (def) {
            def.invoke();              // also dismisses it, unless the app asked to keep it
        } else {
            const e = Apps.entry(n.desktopEntry) ?? Apps.entry(n.appName);
            const w = Bridge.windows.find(w => e ? Apps.keyForWindow(w) === e.id
                                                 : (w.cls || "").toLowerCase() === (n.appName || "").toLowerCase());
            if (w)
                Bridge.activate(w.id);
            else if (e)
                Apps.launch(e);
            n.dismiss();
        }
        Ui.closePopups();
    }
    function timeOf(n) {
        if (!n)
            return "";
        const t = times[n.id];
        if (!t)
            return "";
        const mins = Math.floor((Date.now() - t) / 60000);
        return mins < 1 ? I18n.tr("now", "how long ago a notification came: just now") : mins < 60 ? I18n.tr("%1 min", "how long ago a notification came: %1 minutes (short)").arg(mins) : I18n.date(new Date(t), "HH:mm");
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
