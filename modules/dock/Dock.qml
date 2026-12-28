import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// The dock: pinned apps plus anything else that's running. Click to open, focus or
// minimise; middle-click for a new window; right-click for the app's menu. Drag an icon to
// reorder the pinned apps, drag a running app in among them to pin it, or pull a pinned app
// up off the dock to unpin it.
//
// It can also get out of the way (Bloom Settings → Panels & dock): "dodge" slides it away while
// a window overlaps it (the KWin bridge reports that), "hide" keeps it away; either way, the
// pointer at the bottom edge under it brings it back.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    // App groups keyed by desktop-entry id: { entry, pinned, windows }.
    readonly property var groups: {
        const g = {};
        void Apps.list;  // regroup when applications are (re)scanned
        for (const id of Config.s.pinned) {
            const e = Apps.entry(id);
            if (e)
                g[e.id] = { entry: e, pinned: true, windows: [] };
        }
        for (const w of Bridge.windows) {
            const e = Apps.entryForWindow(w);
            const k = e ? e.id : (w.app || w.cls);
            if (!k)
                continue;   // not an app's window (the bridge filters these too)
            if (!g[k])
                g[k] = { entry: e ?? { id: k, name: w.title, icon: w.cls }, pinned: false, windows: [] };
            g[k].windows.push(w);
        }
        return g;
    }
    readonly property var pinnedKeys: Object.keys(groups).filter(k => groups[k].pinned)
    readonly property var runningKeys: Object.keys(groups).filter(k => !groups[k].pinned)
    readonly property var allKeys: pinnedKeys.concat(runningKeys)

    // ---- out of the way
    readonly property string mode: Config.s.dockMode      // "always" | "dodge" | "hide"
    readonly property bool covered: mode !== "always" && (Bridge.dockCovered[screen?.name ?? ""] ?? false)
    // Held open while you drag an icon or use its menu.
    readonly property bool busy: dragKey !== "" || (Ui.appMenu?.from === "dock" && Ui.appMenu?.screen === (screen?.name ?? ""))
    property bool revealed: false                          // the pointer brought it back
    readonly property bool hidden: mode !== "always" && !revealed && !busy && (mode === "hide" || covered)
    property real slide: hidden ? 1 : 0                    // 0 shown … 1 below the screen edge
    Behavior on slide { Anim { spec: Motion.spatial } }

    // Where the dock sits on the screen, so KWin can tell us when a window overlaps it.
    readonly property var area: mode === "always" || !screen ? null : ({
        x: screen.x + Math.round((screen.width - rowWidth - 24) / 2),
        y: screen.y + screen.height - dock.height - Theme.edge,
        width: Math.round(rowWidth + 24),
        height: dock.height + Theme.edge
    })
    readonly property string screenName: screen?.name ?? ""
    onAreaChanged: areaSync.restart()
    Timer {
        id: areaSync
        interval: 120
        onTriggered: Bridge.setDockArea(win.screenName, win.area)
    }
    Component.onCompleted: areaSync.start()
    Component.onDestruction: Bridge.setDockArea(screenName, null)

    HoverHandler { id: hover }
    Timer {
        id: showTimer
        interval: 150     // a moment at the edge, so passing by doesn't pop it up
        onTriggered: win.revealed = true
    }
    Timer {
        id: hideTimer
        interval: 700
        onTriggered: win.revealed = false
    }
    Connections {
        target: hover
        function onHoveredChanged() {
            if (hover.hovered) {
                hideTimer.stop();
                if (!win.revealed)
                    showTimer.restart();
            } else {
                showTimer.stop();
                hideTimer.restart();
            }
        }
    }
    // After a menu or a drag, stay a moment longer instead of vanishing at once.
    onBusyChanged: if (!busy && !hover.hovered) {
        revealed = true;
        hideTimer.restart();
    }

    // ---- drag to reorder
    readonly property int step: 58          // icon slot (50) + spacing (8)
    readonly property int sepW: 17          // spacing + 1 px line + spacing
    property string dragKey: ""
    property real dragX: 0                  // the dragged icon's centre, in row coordinates
    property real dragLift: 0               // how far it has been pulled up off the dock
    readonly property bool dragPinned: dragKey !== "" && pinnedKeys.indexOf(dragKey) >= 0
    readonly property bool dragUnpin: dragPinned && dragLift > 44
    readonly property bool dragPinnable: dragKey !== "" && Apps.installed(groups[dragKey]?.entry)
    // Where the dragged icon would land among the pinned apps (-1: it stays unpinned).
    readonly property int dropIndex: {
        if (!dragKey || dragUnpin || !dragPinnable)
            return -1;
        const others = pinnedKeys.filter(k => k !== dragKey).length;
        const i = Math.round((dragX - 25) / step);
        if (!dragPinned && i > others)
            return -1;
        return Math.max(0, Math.min(others, i));
    }
    // The order shown (live while dragging).
    readonly property var shownPinned: {
        const p = pinnedKeys.filter(k => k !== dragKey);
        if (dropIndex >= 0)
            p.splice(dropIndex, 0, dragKey);
        return p;
    }
    readonly property var shownRunning: runningKeys.filter(k => shownPinned.indexOf(k) < 0)
    readonly property bool showSep: shownPinned.length > 0 && shownRunning.length > 0
    readonly property real rowWidth: Math.max(50, (shownPinned.length + shownRunning.length) * step - 8 + (showSep ? sepW : 0))

    function slotX(key) {
        const p = shownPinned.indexOf(key);
        if (p >= 0)
            return p * step;
        const r = shownRunning.indexOf(key);
        return shownPinned.length * step + (showSep ? sepW : 0) + Math.max(0, r) * step;
    }

    function endDrag() {
        const key = dragKey;
        if (!key)
            return;
        // Config.s.pinned holds desktop ids as they were pinned; map our keys back to them.
        const ids = {};
        for (const id of Config.s.pinned) {
            const e = Apps.entry(id);
            if (e)
                ids[e.id] = id;
        }
        if (dragUnpin) {
            Config.s.pinned = Config.s.pinned.filter(id => id !== ids[key]);
        } else if (dropIndex >= 0) {
            const order = shownPinned.map(k => ids[k] ?? groups[k].entry.id);
            if (JSON.stringify(order) !== JSON.stringify(Config.s.pinned))
                Config.s.pinned = order;
        }
        dragKey = "";
        dragLift = 0;
    }

    // Meta+1…9 act like clicking the Nth dock app.
    Connections {
        target: Bridge
        function onScriptReady() { areaSync.restart(); }
        function onDockRequested(index) {
            if (win.modelData !== Quickshell.screens[0])
                return;
            const g = win.groups[win.allKeys[index]];
            if (!g)
                return;
            if (g.windows.length === 0)
                Apps.launch(g.entry);
            else if (g.windows.length === 1)
                Bridge.toggleWindow(g.windows[0].id);
            else
                Bridge.activate(g.windows[(g.windows.findIndex(w => w.active) + 1) % g.windows.length].id);
        }
    }

    Connections {
        target: Ui
        function onDockMenuRequested(index) {
            if (win.modelData !== Quickshell.screens[0])
                return;
            for (let i = 0; i < icons.count; i++) {
                const it = icons.itemAt(i);
                if (it && it.key === win.allKeys[index])
                    it.openMenu();
            }
        }
    }

    anchors.bottom: true
    // Wider than the dock, so tooltips over the outer icons fit (only the dock takes input).
    readonly property int tipMax: 300
    implicitWidth: dock.width + 2 * (tipMax / 2 + 12)
    implicitHeight: dock.height + Theme.edge + 52
    // Only a dock that's always there keeps windows above it; otherwise they get the full height.
    exclusiveZone: mode === "always" ? dock.height + Theme.edge + 4 : 0
    color: "transparent"

    WlrLayershell.namespace: "bloom-dock"
    WlrLayershell.layer: WlrLayer.Top

    // Input: the dock and the gap below it (so the pointer at the edge keeps it out), or while
    // it's hidden a 1 px strip along the bottom edge under it.
    mask: hidden ? edgeStrip : dockArea
    Region { id: dockArea; x: dock.x; y: dock.y; width: dock.width; height: Math.max(0, win.height - dock.y) }
    Region { id: edgeStrip; x: dock.x; y: win.height - 1; width: dock.width; height: 1 }

    BackgroundEffect.blurRegion: Config.s.blur ? blur : null
    Region {
        id: blur
        BlurShape { target: dock.backdrop ? null : dock; cornerRadius: dock.radius; inset: win.covered ? 2 : 1 }
    }

    Pill {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.edge - win.slide * (height + Theme.edge + 24)
        width: row.width + 24
        height: 68
        radius: 28
        // Frosted glass from the blurred wallpaper (the window is centred at the bottom). In
        // front of a window that would show the wallpaper, not the window: KWin blurs instead,
        // with an opaque rim over its stepped edge (as pop-ups do).
        backdrop: win.covered ? "" : Wallpaper.backdrop(win.screen)
        rim: win.covered && Config.s.blur ? 3.5 : 0
        screenSize: Qt.size(win.screen?.width ?? 0, win.screen?.height ?? 0)
        screenPos: Qt.point(((win.screen?.width ?? 0) - win.width) / 2 + x, (win.screen?.height ?? 0) - win.height + y)
        Behavior on width { Anim { spec: Motion.spatial } }

        Item {
            id: row
            anchors.centerIn: parent
            width: win.rowWidth
            height: 50

            Rectangle {
                x: win.shownPinned.length * win.step
                width: 1
                height: 30
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.outlineVariant
                opacity: win.showSep ? 1 : 0
                Behavior on x { Anim { spec: Motion.spatial } }
                Behavior on opacity { Anim { spec: Motion.effects } }
            }

            Repeater {
                id: icons
                // Sorted, so reordering or pinning never recreates an icon; slotX places them.
                model: ScriptModel { values: win.allKeys.slice().sort() }
                delegate: DockItem {
                    required property string modelData
                    key: modelData
                    group: win.groups[modelData] ?? null
                }
            }
        }
    }

    component DockItem: Item {
        id: item

        property string key
        property var group: null
        readonly property var windows: group?.windows ?? []
        readonly property bool running: windows.length > 0
        readonly property bool focused: windows.some(w => w.active)
        readonly property bool dragging: win.dragKey === key
        property bool bouncing: false

        width: 50
        height: 50
        z: dragging ? 10 : 0
        // The dragged icon follows the pointer; the rest slide into their new slots.
        x: dragging ? Math.max(0, Math.min(win.rowWidth - 50, win.dragX - 25)) : win.slotX(key)
        Behavior on x {
            enabled: !item.dragging
            Anim { spec: Motion.spatial }
        }

        // Pop in when an app starts running.
        scale: 0
        Component.onCompleted: scale = 1
        Behavior on scale { Anim { spec: Motion.spatial } }

        AppIcon {
            id: icon
            anchors.centerIn: parent
            width: 46
            height: 46
            entry: item.group?.entry ?? null
            hovered: area.containsMouse || item.dragging
            opacity: item.dragging && win.dragUnpin ? 0.45 : 1
            scale: item.dragging ? (win.dragUnpin ? 0.8 : 1.12) : area.pressed ? 0.88 : area.containsMouse ? 1.1 : 1
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            Behavior on opacity { Anim { spec: Motion.effectsFast } }
            transform: Translate {
                y: item.dragging ? -Math.min(win.dragLift, 52) : item.bouncing ? -10 : 0
                Behavior on y {
                    enabled: !item.dragging
                    Anim { spec: Motion.spatialFast }
                }
            }
        }

        // "Remove" badge while a pinned icon is pulled up off the dock.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -Math.min(win.dragLift, 52) - 4
            width: 20
            height: 20
            radius: 10
            color: Theme.err
            scale: item.dragging && win.dragUnpin ? 1 : 0
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            Icon {
                anchors.centerIn: parent
                icon: "remove"
                size: 16
                color: Theme.fgErr
            }
        }

        // Running indicator; stretches into a pill for the focused app.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -5
            height: 4
            radius: 2
            width: item.focused ? 18 : 6
            color: item.focused ? Theme.primary : Theme.fgSurfaceVariant
            opacity: item.running && !item.dragging ? 1 : 0
            Behavior on width { Anim { spec: Motion.spatial } }
            Behavior on opacity { Anim { spec: Motion.effects } }
            Behavior on color { CAnim {} }
        }

        // Tooltip: the window's title (or the app's name), cut short with "…" when long, and
        // kept inside the dock's window.
        Rectangle {
            id: tip
            readonly property bool show: area.containsMouse && !win.dragKey && Ui.appMenu === null
            readonly property real iconX: dock.x + row.x + item.x     // this icon, in the window
            x: Math.max(8 - iconX, Math.min(win.width - 8 - width - iconX, (item.width - width) / 2))
            anchors.bottom: parent.top
            anchors.bottomMargin: 18
            width: Math.min(tipText.implicitWidth, win.tipMax) + 24
            height: 30
            radius: 12
            color: Theme.inverseSurface
            opacity: show ? 1 : 0
            scale: show ? 1 : 0.85
            transformOrigin: Item.Bottom
            Behavior on opacity { Anim { spec: Motion.effectsFast } }
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            Txt {
                id: tipText
                anchors.centerIn: parent
                text: item.windows.length === 1 ? item.windows[0].title : (item.group?.entry?.name ?? "")
                width: parent.width - 24
                font.pixelSize: 12
                font.weight: Font.Medium
                color: Theme.inverseFgSurface
            }
        }

        Timer {
            id: unbounce
            interval: 180
            onTriggered: item.bouncing = false
        }

        function openMenu() {
            // The icon's top centre in screen coordinates (the dock window is centred at the
            // bottom of the screen).
            const p = item.mapToItem(null, item.width / 2, 0);
            Ui.openAppMenu({
                entry: item.group?.entry ?? null,
                windows: item.windows.map(w => ({ id: w.id, title: w.title, active: w.active })),
                screen: win.screen?.name ?? "",
                from: "dock",
                x: Math.round((win.screen.width - win.width) / 2 + p.x),
                y: Math.round(win.screen.height - win.height + p.y)
            });
        }

        MouseArea {
            id: area
            property point press
            property bool moved: false

            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: item.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

            onPressed: m => {
                press = Qt.point(m.x, m.y);
                moved = false;
            }
            onPositionChanged: m => {
                if (!(m.buttons & Qt.LeftButton))
                    return;
                if (!moved && Math.hypot(m.x - press.x, m.y - press.y) < 8)
                    return;
                if (!moved) {
                    moved = true;
                    if (Ui.appMenu)
                        Ui.closePopups();
                    win.dragKey = item.key;
                }
                const p = mapToItem(row, m.x, m.y);
                win.dragX = p.x;
                win.dragLift = Math.max(0, -p.y);
            }
            onReleased: win.endDrag()
            onCanceled: win.endDrag()
            onClicked: m => {
                if (moved)
                    return;
                const e = item.group?.entry;
                if (m.button === Qt.RightButton) {
                    item.openMenu();
                    return;
                }
                if (Ui.appMenu)
                    Ui.closePopups();
                if (m.button === Qt.MiddleButton || !item.running) {
                    item.bouncing = true;
                    unbounce.restart();
                    Apps.launch(e);
                } else if (item.windows.length === 1) {
                    Bridge.toggleWindow(item.windows[0].id);
                } else {
                    // Several windows: cycle through them.
                    const i = item.windows.findIndex(w => w.active);
                    Bridge.activate(item.windows[(i + 1) % item.windows.length].id);
                }
            }
        }
    }

    // Title-bar icons for the Bloom window decoration (one exporter is enough).
    Loader {
        active: win.modelData === Quickshell.screens[0]
        sourceComponent: IconExporter {}
    }
}
