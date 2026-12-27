pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Installed applications, search, and matching KWin windows back to their apps.
Singleton {
    id: root

    // Plain JS copies of the desktop entries. Views never hold the live DesktopEntry
    // objects, which get replaced whenever applications are (re)scanned.
    readonly property var list: DesktopEntries.applications.values.filter(a => !a.noDisplay).map(plain).sort((a, b) => a.name.localeCompare(b.name))

    function plain(e) {
        return e ? {
            id: e.id,
            name: e.name,
            icon: e.icon,
            genericName: e.genericName || "",
            comment: e.comment || "",
            keywords: Array.from(e.keywords || []),
            categories: Array.from(e.categories || [])
        } : null;
    }
    function launch(app) {
        const e = app ? (DesktopEntries.byId(app.id) ?? DesktopEntries.heuristicLookup(app.id)) : null;
        if (e)
            e.execute();
    }

    function search(query) {
        const q = query.trim().toLowerCase();
        if (!q)
            return list;
        const scored = [];
        for (const a of list) {
            const name = a.name.toLowerCase();
            let s = 0;
            if (name.startsWith(q))
                s = 100;
            else if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
                s = 80;
            else if (name.includes(q))
                s = 60;
            else if ((a.genericName || "").toLowerCase().includes(q))
                s = 40;
            else if ((a.keywords || []).some(k => k.toLowerCase().startsWith(q)))
                s = 30;
            else if ((a.comment || "").toLowerCase().includes(q))
                s = 10;
            if (s)
                scored.push({ a: a, s: s });
        }
        return scored.sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name)).map(x => x.a);
    }

    function entry(id) {
        if (!id)
            return null;
        return plain(DesktopEntries.byId(id) ?? DesktopEntries.byId(id.toLowerCase()) ?? DesktopEntries.heuristicLookup(id));
    }
    function entryForWindow(w) {
        return entry(w.app) ?? entry(w.cls);
    }
    function keyForWindow(w) {
        const e = entryForWindow(w);
        return e ? e.id : (w.app || w.cls);
    }
    function icon(e, fallback) {
        return Quickshell.iconPath(e?.icon ?? fallback ?? "", "application-x-executable");
    }

    function isPinned(id) {
        return Config.s.pinned.indexOf(id) >= 0;
    }
    function togglePin(id) {
        const p = Config.s.pinned.slice();
        const i = p.indexOf(id);
        if (i >= 0)
            p.splice(i, 1);
        else
            p.push(id);
        Config.s.pinned = p;
    }
}
