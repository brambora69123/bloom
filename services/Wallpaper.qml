pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// The current wallpaper and the wallpapers you can pick from. While plasmashell is
// running it draws the wallpaper, so Bloom sets it through Plasma; otherwise Bloom draws it.
Singleton {
    id: root

    property string plasmaWallpaper: ""
    readonly property string current: Config.s.wallpaper || plasmaWallpaper
    property var list: []

    function set(path) {
        Config.s.wallpaper = path;
        if (Bridge.plasmashell)
            Quickshell.execDetached(["plasma-apply-wallpaperimage", path]);
    }
    function refresh() {
        scan.running = true;
    }

    Connections {
        target: Bridge
        function onWallpaperRequested(path) {
            root.set(path);
        }
    }

    // Adopt wallpapers changed from Plasma's own settings while Plasma's shell is running.
    onPlasmaWallpaperChanged: if (Bridge.plasmashell && plasmaWallpaper && Config.loaded && plasmaWallpaper !== Config.s.wallpaper)
        Config.s.wallpaper = plasmaWallpaper

    FileView {
        path: Config.home + "/.config/plasma-org.kde.plasma.desktop-appletsrc"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const m = text().match(/\[Wallpaper\]\[org\.kde\.image\]\[General\][^\[]*?\nImage=([^\n]+)/);
            if (m)
                root.plasmaWallpaper = m[1].replace(/^file:\/\//, "");
        }
    }

    Process {
        id: scan
        running: true
        command: ["sh", "-c", "for d in \"$@\"; do [ -d \"$d\" ] && find -L \"$d\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\); done | sort", "sh"].concat(Config.s.wallpaperDirs)
        stdout: StdioCollector {
            onStreamFinished: root.list = text.split("\n").filter(Boolean)
        }
    }
}
