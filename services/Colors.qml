pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Regenerates the Material colour scheme whenever its inputs change, and keeps your KDE
// apps (via kde-material-you-colors) on the same colours.
Singleton {
    id: root

    readonly property bool fromWallpaper: Config.s.colorSource !== "custom"
    readonly property string key: (fromWallpaper ? "image:" + Wallpaper.current : "color:" + Config.s.customColor) + "|" + Config.s.scheme
    property bool pending: false

    onKeyChanged: debounce.restart()
    Component.onCompleted: debounce.restart()

    Timer {
        id: debounce
        interval: 150
        onTriggered: root.generate()
    }

    function generate() {
        if (!Config.loaded || (fromWallpaper && !Wallpaper.current))
            return;
        if (gen.running) {
            pending = true;
            return;
        }
        const args = ["python3", Quickshell.shellDir + "/scripts/colors.py", "--scheme", Config.s.scheme];
        if (fromWallpaper)
            args.push("--image", Wallpaper.current);
        else
            args.push("--color", Config.s.customColor);
        gen.command = args;
        gen.running = true;
        syncApps();
    }

    function syncApps() {
        if (!Config.loaded || !Config.s.matchApps)
            return;
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/sync-apps.py", "--color", fromWallpaper ? "" : Config.s.customColor, "--light", Config.s.dark ? "false" : "true"]);
    }

    Connections {
        target: Config.s
        function onDarkChanged() { root.syncApps(); }
        function onMatchAppsChanged() { root.syncApps(); }
    }
    Connections {
        target: Config
        function onLoadedChanged() { debounce.restart(); }
    }

    Process {
        id: gen
        stderr: SplitParser {
            onRead: line => console.warn("colors.py:", line)
        }
        onExited: {
            Theme.reloadColors();
            if (root.pending) {
                root.pending = false;
                root.generate();
            }
        }
    }
}
