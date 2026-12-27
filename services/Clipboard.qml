pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history (Plasma's Klipper lives inside plasmashell, so Bloom brings its own).
// cliphist stores everything copied; keeping a watcher running also keeps copied content
// available after the app you copied from has closed.
Singleton {
    id: root

    property var entries: []      // [{ id, text, image }]
    property bool loading: false

    function refresh() {
        list.running = true;
    }
    function copy(entry) {
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy", "sh", entry.id + "\t" + entry.raw]);
    }
    function remove(entry) {
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist delete", "sh", entry.id + "\t" + entry.raw]);
        entries = entries.filter(e => e !== entry);
    }
    // Decodes an image entry to a temp file (once) and reports its path.
    function thumbCommand(entry) {
        return ["sh", "-c", "d=\"${XDG_RUNTIME_DIR:-/tmp}/bloom-clip\"; f=\"$d/$2.$3\"; [ -s \"$f\" ] || { mkdir -p \"$d\"; printf '%s' \"$1\" | cliphist decode > \"$f\"; }; printf '%s' \"$f\"", "sh", entry.id + "\t" + entry.raw, entry.id, entry.image];
    }
    function clear() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        entries = [];
    }

    // Store every text and image copy.
    Process {
        running: true
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "-max-items", "300", "store"]
    }
    Process {
        running: true
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "-max-items", "300", "store"]
    }

    Process {
        id: list
        command: ["cliphist", "list"]
        onStarted: root.loading = true
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t");
                    if (tab < 0)
                        continue;
                    const raw = line.slice(tab + 1);
                    const img = raw.match(/^\[\[ binary data (.*) (png|jpeg|jpg|webp|bmp) (.*) \]\]$/);
                    out.push({
                        id: line.slice(0, tab),
                        raw: raw,
                        text: img ? "" : raw,
                        image: img ? img[2] : "",
                        size: img ? img[1] : ""
                    });
                }
                root.entries = out;
                root.loading = false;
            }
        }
    }
}
