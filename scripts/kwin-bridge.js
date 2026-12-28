// Bloom ⇄ KWin bridge script.
//
// Loaded into KWin by scripts/bridge.py. It reports windows and virtual desktops to the
// dev.bloom.Bridge D-Bus service and long-polls that service for commands (activate,
// minimise, switch desktop…). It also registers Bloom's global shortcuts, which then show
// up (and can be rebound) in System Settings → Shortcuts → KWin.

const SVC = "dev.bloom.Bridge", OBJ = "/Bridge", IFACE = "dev.bloom.Bridge";
const watched = {};

function send(obj) {
    callDBus(SVC, OBJ, IFACE, "Event", JSON.stringify(obj));
}

// An app's window, for the dock. KWin's own windows (its tooltips, e.g. on title bar
// buttons, and the outline shown while dragging a window to a screen edge) also count as
// "normal" windows, but have no app: no class, no desktop file.
function isTask(w) {
    return w && w.normalWindow && !w.skipTaskbar && !w.deleted && !w.popupWindow && !w.outline
        && !!(w.resourceClass || w.desktopFileName);
}

function idOf(w) {
    return w.internalId.toString();
}

function snapshot() {
    const active = workspace.activeWindow;
    const windows = workspace.windowList().filter(isTask).map(w => ({
        id: idOf(w),
        app: w.desktopFileName || "",
        cls: w.resourceClass || "",
        title: w.caption,
        min: w.minimized,
        active: w === active,
        desktops: w.onAllDesktops ? [] : w.desktops.map(d => d.id),
        pid: w.pid
    }));
    send({
        type: "state",
        windows: windows,
        desktops: workspace.desktops.map(d => ({ id: d.id, name: d.name })),
        current: workspace.currentDesktop ? workspace.currentDesktop.id : ""
    });
}

// The dock can get out of the way of windows (Bloom Settings → Panels & dock). Bloom says
// where each screen's dock sits (global logical px); we say whether a window overlaps it.
const dockAreas = {};      // screen name → { x, y, width, height }
let dockCovered = {};      // screen name → bool, as last sent

// KWin's stacking layers that hold apps' windows: below, normal, keep-above, fullscreen.
// (Layer-shell surfaces such as Bloom's own dock and wallpaper also report normalWindow.)
const APP_LAYERS = [1, 2, 4, 6];

function blocksDock(w, gone) {
    if (!w || w === gone || w.deleted || w.minimized || w.popupWindow || w.outline || !w.resourceClass)
        return false;
    if ((!w.normalWindow && !w.dialog) || APP_LAYERS.indexOf(w.layer) < 0)
        return false;
    if (!w.onAllDesktops && w.desktops.indexOf(workspace.currentDesktop) < 0)
        return false;
    return w.activities.length === 0 || w.activities.indexOf(workspace.currentActivity) >= 0;
}

function overlaps(a, b) {
    return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

// Called on every window move and resize, so it stays cheap and only talks on a change.
function checkDock(gone, force) {
    const names = Object.keys(dockAreas);
    if (!names.length && !force) return;
    const windows = workspace.windowList().filter(w => blocksDock(w, gone));
    const next = {};
    let changed = !!force;
    for (const n of names) {
        next[n] = windows.some(w => overlaps(w.frameGeometry, dockAreas[n]));
        if (next[n] !== dockCovered[n]) changed = true;
    }
    dockCovered = next;
    if (changed) send({ type: "dockCovered", screens: next });
}

function watch(w) {
    if (!w || watched[idOf(w)]) return;
    watched[idOf(w)] = true;
    w.captionChanged.connect(snapshot);
    w.minimizedChanged.connect(snapshot);
    w.desktopsChanged.connect(snapshot);
    w.skipTaskbarChanged.connect(snapshot);
    w.frameGeometryChanged.connect(() => checkDock());
    w.minimizedChanged.connect(() => checkDock());
    w.desktopsChanged.connect(() => checkDock());
    w.activitiesChanged.connect(() => checkDock());
}

function find(id) {
    return workspace.windowList().find(w => idOf(w) === id);
}

function activate(w) {
    if (!w) return;
    if (!w.onAllDesktops && w.desktops.length && w.desktops.indexOf(workspace.currentDesktop) < 0)
        workspace.currentDesktop = w.desktops[0];
    w.minimized = false;
    workspace.activeWindow = w;
}

function handle(c) {
    const w = c.id ? find(c.id) : null;
    switch (c.cmd) {
    case "snapshot": snapshot(); break;
    case "activate": activate(w); break;
    case "minimize": if (w) w.minimized = true; break;
    case "toggle":
        if (!w) break;
        if (w === workspace.activeWindow && !w.minimized) w.minimized = true;
        else activate(w);
        break;
    case "close": if (w) w.closeWindow(); break;
    case "desktop": {
        const d = workspace.desktops[c.index];
        if (d) workspace.currentDesktop = d;
        break;
    }
    case "dockArea":
        if (c.area) dockAreas[c.screen] = c.area;
        else delete dockAreas[c.screen];
        checkDock(null, true);
        break;
    }
}

function poll() {
    callDBus(SVC, OBJ, IFACE, "WaitCommand", function (reply) {
        try {
            const c = JSON.parse(reply);
            if (c.cmd !== "noop") handle(c);
        } catch (e) {
            print("bloom-bridge: bad command: " + e);
        }
        poll();
    });
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); snapshot(); checkDock(); });
workspace.windowRemoved.connect(w => { delete watched[idOf(w)]; snapshot(); checkDock(w); });
workspace.windowActivated.connect(snapshot);
workspace.currentDesktopChanged.connect(snapshot);
workspace.desktopsChanged.connect(snapshot);
workspace.currentDesktopChanged.connect(() => checkDock());
workspace.currentActivityChanged.connect(() => checkDock());

registerShortcut("Bloom: Launcher", "Bloom: Open the app launcher", "Meta+Space",
                 () => send({ type: "toggle", name: "launcher" }));
registerShortcut("Bloom: Quick settings", "Bloom: Open quick settings", "Meta+N",
                 () => send({ type: "toggle", name: "quicksettings" }));
registerShortcut("Bloom: Settings", "Bloom: Open Bloom settings", "Meta+Alt+S",
                 () => send({ type: "toggle", name: "settings" }));
registerShortcut("Bloom: Clipboard", "Bloom: Clipboard history", "Meta+V",
                 () => send({ type: "toggle", name: "clipboard" }));
registerShortcut("Bloom: Launcher (Alt+F1)", "Bloom: Open the app launcher (Meta tap, Alt+F1)", "Alt+F1",
                 () => send({ type: "toggle", name: "launcher" }));
registerShortcut("Bloom: Power", "Bloom: Power menu", "Meta+Escape",
                 () => send({ type: "power", focus: "toggle" }));
// Hardware keys. Plasma handles these inside plasmashell's applets, so Bloom takes them over
// (scripts/session.py moves the keys from the kmix/mediacontrol components to these actions).
const keys = [
    ["Bloom: Volume up", "Volume Up", "volup"],
    ["Bloom: Volume down", "Volume Down", "voldown"],
    ["Bloom: Volume up (small)", "Shift+Volume Up", "volupSmall"],
    ["Bloom: Volume down (small)", "Shift+Volume Down", "voldownSmall"],
    ["Bloom: Mute", "Volume Mute", "mute"],
    ["Bloom: Mic mute", "Microphone Mute", "micmute"],
    ["Bloom: Play/pause", "Media Play", "playpause"],
    ["Bloom: Pause", "Media Pause", "pause"],
    ["Bloom: Next track", "Media Next", "next"],
    ["Bloom: Previous track", "Media Previous", "previous"],
    ["Bloom: Stop media", "Media Stop", "stop"],
];
keys.forEach(([name, key, id]) =>
    registerShortcut(name, name, key, () => send({ type: "key", name: id })));
for (let i = 1; i <= 9; i++)
    registerShortcut("Bloom: Dock app " + i, "Bloom: Open dock app " + i, "Meta+" + i,
                     () => send({ type: "dock", index: i - 1 }));

// Bloom sends its dock areas again when it hears this (after KWin reloads the script).
send({ type: "scriptReady" });
snapshot();
poll();
