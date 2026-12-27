pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Window decoration settings (Breeze). KWin and Breeze keep their own config files; this
// writes them so the Windows page in Bloom Settings can change them live.
Singleton {
    id: root

    // With no borders, KWin clips window content to the decoration's rounded corners.
    readonly property bool roundedContent: Config.s.roundedWindows
    property string titleAlignment: "AlignCenter"   // breezerc [Windeco] TitleAlignment
    property string buttonSize: "ButtonDefault"     // breezerc [Windeco] ButtonSize

    function setRoundedContent(on) {
        Config.s.roundedWindows = on;
        write(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSize", on ? "None" : "Normal"]);
        write(["kwriteconfig6", "--file", "kwinrc", "--group", "org.kde.kdecoration2", "--key", "BorderSizeAuto", "false"]);
        reconfigure.restart();
    }
    function setTitleAlignment(value) {
        titleAlignment = value;
        write(["kwriteconfig6", "--file", "breezerc", "--group", "Windeco", "--key", "TitleAlignment", value]);
        reconfigure.restart();
    }
    function setButtonSize(value) {
        buttonSize = value;
        write(["kwriteconfig6", "--file", "breezerc", "--group", "Windeco", "--key", "ButtonSize", value]);
        reconfigure.restart();
    }
    function openDecorationSettings() {
        Quickshell.execDetached(["kcmshell6", "kcm_kwindecoration"]);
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
        id: reconfigure
        interval: 200
        onTriggered: root.write(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"])
    }

    Process {
        running: true
        command: ["sh", "-c", "kreadconfig6 --file breezerc --group Windeco --key TitleAlignment --default AlignCenter;"
            + "kreadconfig6 --file breezerc --group Windeco --key ButtonSize --default ButtonDefault"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = text.split("\n");
                root.titleAlignment = v[0] || "AlignCenter";
                root.buttonSize = v[1] || "ButtonDefault";
            }
        }
    }
}
