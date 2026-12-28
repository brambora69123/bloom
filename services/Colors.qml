pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Regenerates the Material colour scheme whenever its inputs change, and gives KDE and GTK
// apps the same colours (scripts/kde-colors.py writes and applies a KDE colour scheme).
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
    }

    // Apps' colours, and the lock screen's copy of Bloom's colours (it can't read Bloom's files
    // from inside KDE's locker, so it gets its own; kde-colors.py writes both).
    function syncApps() {
        if (!Config.loaded)
            return;
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/kde-colors.py"]
            .concat(Config.s.dark ? [] : ["--light"]).concat(Config.s.matchApps ? [] : ["--palette-only"]));
    }

    // System icon theme, in its dark or light variant when it has both (e.g. Colloid-Dark).
    function syncIcons() {
        if (!Config.loaded || !Config.s.iconTheme)
            return;
        Quickshell.execDetached(["sh", "-c", "n=$1; v=$1-$2; for d in \"$HOME/.local/share/icons\" /usr/share/icons; do [ -d \"$d/$v\" ] && n=$v; done; exec /usr/lib/plasma-changeicons \"$n\"",
                                 "sh", Config.s.iconTheme, Config.s.dark ? "Dark" : "Light"]);
    }

    Connections {
        target: Config.s
        function onDarkChanged() { root.syncApps(); root.syncIcons(); }
        function onMatchAppsChanged() { root.syncApps(); }
        function onIconThemeChanged() { root.syncIcons(); }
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
            root.syncApps();
            if (root.pending) {
                root.pending = false;
                root.generate();
            }
        }
    }
}
