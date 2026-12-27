pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Window decoration settings. KWin and the decoration theme (Klassy) keep their own config
// files; this reads and writes them so the Windows page in Bloom Settings can change them.
Singleton {
    id: root

    property string decoration: ""        // kwinrc [org.kde.kdecoration2] library
    readonly property bool klassy: decoration === "org.kde.klassy"
    // With no borders, KWin clips window content to the decoration's rounded corners.
    property bool roundedContent: false
    property int radius: 15               // Klassy's window corner radius, logical px
    property bool loaded: false

    function setRoundedContent(on) {
        roundedContent = on;
        write(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSize", on ? "None" : "Normal"]);
        write(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSizeAuto", "false"]);
        reconfigure.restart();
    }
    function setRadius(r) {
        radius = Math.round(r);
        radiusWrite.restart();
    }
    function openDecorationSettings() {
        Quickshell.execDetached(klassy ? ["klassy-settings"] : ["kcmshell6", "kcm_kwindecoration"]);
    }

    // Writes run in order; KWin re-reads everything once they are done.
    property var queue: []
    function write(cmd) {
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
    Timer {
        id: radiusWrite
        interval: 120
        onTriggered: {
            root.write(["kwriteconfig6", "--file", "klassy/klassyrc", "--group", "Windeco", "--key", "WindowCornerRadius", String(root.radius)]);
            reconfigure.restart();
        }
    }
    Timer {
        id: reconfigure
        interval: 200
        onTriggered: root.write(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"])
    }

    Process {
        id: reader
        running: true
        command: ["sh", "-c", "kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library --default org.kde.breeze;"
            + "kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize --default Normal;"
            + "kreadconfig6 --file klassy/klassyrc --group Windeco --key WindowCornerRadius --default 15"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = text.split("\n");
                root.decoration = v[0] ?? "";
                root.roundedContent = v[1] === "None";
                root.radius = parseInt(v[2]) || 15;
                root.loaded = true;
            }
        }
    }
}
