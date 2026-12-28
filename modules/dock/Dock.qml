import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// The dock: pinned apps plus anything else that's running. Click to open, focus or
// minimise; middle-click for a new window; right-click to pin or unpin.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    // App groups keyed by desktop-entry id: { entry, pinned, windows }.
    readonly property var groups: {
        const g = {};
        for (const id of Config.s.pinned) {
            const e = Apps.entry(id);
            if (e)
                g[e.id] = { entry: e, pinned: true, windows: [] };
        }
        for (const w of Bridge.windows) {
            const e = Apps.entryForWindow(w);
            const k = e ? e.id : (w.app || w.cls);
            if (!g[k])
                g[k] = { entry: e ?? { id: k, name: w.title, icon: w.cls }, pinned: false, windows: [] };
            g[k].windows.push(w);
        }
        return g;
    }
    readonly property var pinnedKeys: Config.s.pinned.map(id => Apps.entry(id)?.id).filter(k => k && groups[k])
    readonly property var runningKeys: Object.keys(groups).filter(k => pinnedKeys.indexOf(k) < 0)

    // Meta+1…9 act like clicking the Nth dock app.
    Connections {
        target: Bridge
        function onDockRequested(index) {
            if (win.modelData !== Quickshell.screens[0])
                return;
            const keys = win.pinnedKeys.concat(win.runningKeys);
            const g = win.groups[keys[index]];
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

    anchors.bottom: true
    implicitWidth: dock.width + 80
    implicitHeight: dock.height + Theme.edge + 52
    exclusiveZone: dock.height + Theme.edge + 4
    color: "transparent"

    WlrLayershell.namespace: "bloom-dock"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: dock }
    BackgroundEffect.blurRegion: Config.s.blur ? blur : null
    Region {
        id: blur
        Region { item: dock; radius: dock.radius }
    }

    Pill {
        id: dock
        readonly property real radius: 28
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.edge
        width: row.width + 24
        height: 68
        Behavior on width { Anim { spec: Motion.spatial } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: ScriptModel { values: win.pinnedKeys }
                delegate: DockItem {
                    required property string modelData
                    group: win.groups[modelData] ?? null
                }
            }
            Rectangle {
                visible: win.runningKeys.length > 0
                width: 1
                height: 30
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.outlineVariant
            }
            Repeater {
                model: ScriptModel { values: win.runningKeys }
                delegate: DockItem {
                    required property string modelData
                    group: win.groups[modelData] ?? null
                }
            }
        }
    }

    component DockItem: Item {
        id: item

        property var group: null
        readonly property var windows: group?.windows ?? []
        readonly property bool running: windows.length > 0
        readonly property bool focused: windows.some(w => w.active)
        property bool bouncing: false

        width: 50
        height: 50
        anchors.verticalCenter: parent?.verticalCenter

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
            hovered: area.containsMouse
            scale: area.pressed ? 0.88 : area.containsMouse ? 1.1 : 1
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            transform: Translate {
                y: item.bouncing ? -10 : 0
                Behavior on y { Anim { spec: Motion.spatialFast } }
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
            opacity: item.running ? 1 : 0
            Behavior on width { Anim { spec: Motion.spatial } }
            Behavior on opacity { Anim { spec: Motion.effects } }
            Behavior on color { CAnim {} }
        }

        // Tooltip.
        Rectangle {
            id: tip
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 18
            width: tipText.implicitWidth + 24
            height: 30
            radius: 12
            color: Theme.inverseSurface
            opacity: area.containsMouse ? 1 : 0
            scale: area.containsMouse ? 1 : 0.85
            transformOrigin: Item.Bottom
            Behavior on opacity { Anim { spec: Motion.effectsFast } }
            Behavior on scale { Anim { spec: Motion.spatialFast } }
            Txt {
                id: tipText
                anchors.centerIn: parent
                text: item.windows.length === 1 ? item.windows[0].title : (item.group?.entry?.name ?? "")
                width: Math.min(implicitWidth, 320)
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

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: m => {
                const e = item.group?.entry;
                if (m.button === Qt.RightButton) {
                    if (e)
                        Apps.togglePin(e.id);
                } else if (m.button === Qt.MiddleButton || !item.running) {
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
