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
            categories: Array.from(e.categories || []),
            // The entry's own jump-list actions ("New Window", "New Private Window", …).
            actions: Array.from(e.actions || []).map(a => ({ id: a.id, name: a.name }))
        } : null;
    }
    function live(app) {
        return app ? (DesktopEntries.byId(app.id) ?? DesktopEntries.heuristicLookup(app.id)) : null;
    }
    // Each app runs in its own systemd scope, as Plasma does it, never inside bloom.service:
    // restarting Bloom then can't take your apps down with it, and their memory isn't
    // counted as Bloom's.
    function spawn(cmd, id, workingDirectory) {
        if (!cmd || cmd.length === 0)
            return;
        const unit = "app-bloom-" + String(id).replace(/[^A-Za-z0-9:_.-]/g, "_") + "-" + Math.floor(Math.random() * 0xffffffff).toString(16) + ".scope";
        const ctx = {
            command: ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "--unit=" + unit, "--"].concat(cmd)
        };
        if (workingDirectory)
            ctx.workingDirectory = workingDirectory;
        Quickshell.execDetached(ctx);
    }
    function launch(app) {
        const e = live(app);
        if (!e)
            return;
        const cmd = Array.from(e.command);
        spawn(e.runInTerminal ? ["konsole", "-e"].concat(cmd) : cmd, e.id, e.workingDirectory);
    }
    function runAction(app, actionId) {
        const e = live(app);
        const a = Array.from(e?.actions ?? []).find(x => x.id === actionId);
        if (a)
            spawn(Array.from(a.command), e.id, e.workingDirectory);
    }
    // Whether this is a real installed app (something we can pin and launch again).
    function installed(app) {
        return !!(app && DesktopEntries.byId(app.id));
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
