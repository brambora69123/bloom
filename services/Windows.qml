pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Window decorations. Bloom ships its own (decoration/, the bloom-decoration package): it reads
// Bloom's colours and Config.s.windowRadius live. KDecoration has no stable ABI, so after a
// Plasma update the package's pacman hook disables it until it is rebuilt here.
Singleton {
    id: root

    property string library: ""           // kwinrc [org.kde.kdecoration2] library
    property bool installed: false        // the plugin file exists
    property bool upToDate: false         // built for the installed KDecoration
    readonly property bool active: library === "dev.bloom.decoration" && installed
    readonly property bool needsRebuild: !installed || !upToDate
    readonly property bool roundedContent: Config.s.roundedWindows
    property bool rebuilding: false
    property string rebuildError: ""

    function setRoundedContent(on) {
        Config.s.roundedWindows = on;
        run(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSize", on ? "None" : "Normal"]);
        run(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSizeAuto", "false"]);
        reconfigure.restart();
    }
    function setRadius(r) {
        Config.s.windowRadius = Math.round(r);   // the decoration picks this up by itself
    }
    function useBloomDecoration() {
        run(["python3", Quickshell.shellDir + "/scripts/session.py", "look"]);
        refreshLater.restart();
    }
    function rebuild() {
        rebuilding = true;
        rebuildError = "";
        builder.running = true;
    }
    function openDecorationSettings() {
        Quickshell.execDetached(["kcmshell6", "kcm_kwindecoration"]);
    }
    function refresh() {
        reader.running = true;
    }

    // Commands run one after another.
    property var queue: []
    function run(cmd) {
        queue = queue.concat([cmd]);
        if (!writer.running)
            next();
    }
    function next() {
        if (queue.length === 0)
            return;
        writer.command = queue[0];
        queue = queue.slice(1);
        writer.running = true;
    }
    Process {
        id: writer
        onExited: root.next()
    }

    // Window motion (effect/, a KWin effect) follows the Motion settings. Only while Bloom is
    // the desktop: otherwise these are Plasma's effects to keep.
    readonly property string motionKey: [Config.s.feel, Config.s.animSpeed, Config.s.windowMotion, Config.s.wobblyWindows].join("|")
    onMotionKeyChanged: if (Config.loaded) motionSync.restart()
    Timer {
        id: motionSync
        interval: 400
        onTriggered: {
            if (Session.bloomIsDesktop)
                root.run(["python3", Quickshell.shellDir + "/scripts/session.py", "effects"]);
        }
    }
    // Lock screen and Alt+Tab, the same way.
    // The lock screen and Alt+Tab get their strings from session.py, so a language change counts too.
    readonly property string partsKey: [Config.s.bloomSwitcher, Config.s.bloomLockScreen, Config.s.language].join("|")
    onPartsKeyChanged: if (Config.loaded) partsSync.restart()
    Timer {
        id: partsSync
        interval: 400
        onTriggered: {
            if (Session.bloomIsDesktop)
                root.run(["python3", Quickshell.shellDir + "/scripts/session.py", "parts"]);
        }
    }
    // Locks the screen for real in KDE's locker, in its testing mode: same password check, but
    // not a lock, and it gives up after two minutes in case anything goes wrong.
    function previewLockScreen() {
        Quickshell.execDetached(["timeout", "120", "/usr/lib/kscreenlocker_greet", "--testing", "--shell", "dev.bloom.shell"]);
    }

    Timer {
        id: reconfigure
        interval: 200
        onTriggered: root.run(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"])
    }
    Timer {
        id: refreshLater
        interval: 1500
        onTriggered: root.refresh()
    }

    Process {
        id: builder
        command: ["sh", Quickshell.shellDir + "/decoration/rebuild.sh"]
        stdout: StdioCollector { id: buildOut }
        onExited: code => {
            root.rebuilding = false;
            root.rebuildError = code === 0 ? "" : (buildOut.text.trim().split("\n").slice(-3).join("\n") || I18n.tr("Build failed"));
            root.refresh();
        }
    }

    Process {
        id: reader
        running: true
        command: ["sh", "-c", "kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library --default org.kde.breeze;"
            + "test -e /usr/lib/qt6/plugins/org.kde.kdecoration3/dev.bloom.decoration.so && echo yes || echo no;"
            + "b=$(cat \"${XDG_STATE_HOME:-$HOME/.local/state}/bloom/decoration-built-against\" 2>/dev/null); c=$(pacman -Q kdecoration | cut -d' ' -f2);"
            + "[ -n \"$b\" ] && [ \"$b\" = \"$c\" ] && echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = text.split("\n");
                root.library = v[0] ?? "";
                root.installed = v[1] === "yes";
                root.upToDate = v[2] === "yes";
            }
        }
    }
}
