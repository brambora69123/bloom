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

    // Blurred copies of the wallpaper for the bar and dock, one per screen size
    // (scripts/backdrop.py): { "1920x1080": "file:///…png" }.
    property var backdrops: ({})
    readonly property var screenSizes: Quickshell.screens.map(s => Math.round(s.width) + "x" + Math.round(s.height)).filter((v, i, a) => a.indexOf(v) === i)
    // "" while blur is off, or while Plasma draws the wallpaper (then KWin blurs instead).
    function backdrop(screen) {
        if (!screen || !Config.s.blur || Bridge.plasmashell)
            return "";
        return backdrops[Math.round(screen.width) + "x" + Math.round(screen.height)] ?? "";
    }
    readonly property string backdropKey: current + "|" + screenSizes.join(",")
    onBackdropKeyChanged: backdropTimer.restart()
    Timer {
        id: backdropTimer
        interval: 50
        running: true
        onTriggered: {
            if (!root.current)
                return;
            if (blurGen.running) {
                restart();
                return;
            }
            const args = ["python3", Quickshell.shellDir + "/scripts/backdrop.py", "--image", root.current];
            for (const s of root.screenSizes)
                args.push("--size", s);
            blurGen.command = args;
            blurGen.running = true;
        }
    }
    Process {
        id: blurGen
        stdout: StdioCollector {
            onStreamFinished: {
                const b = {};
                for (const line of text.split("\n")) {
                    const i = line.indexOf(" ");
                    if (i > 0)
                        b[line.slice(0, i)] = "file://" + line.slice(i + 1);
                }
                root.backdrops = b;
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn(line)
        }
    }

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
