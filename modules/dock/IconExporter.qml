import QtQuick
import Quickshell
import qs.config
import qs.components
import qs.services

// Saves each open app's Bloom icon to ~/.cache/bloom/appicons/<window class>.png, so the
// Bloom window decoration can show the same icon in title bars. Re-renders when the colours
// change. Lives (out of sight) in the dock, because only items in a shown window can be grabbed.
Item {
    id: root

    readonly property string dir: Config.home + "/.cache/bloom/appicons"
    readonly property string stamp: [Theme.primaryContainer, Theme.secondaryContainer, Theme.surfaceContainerHighest, Theme.primary, Config.s.themedIcons, Config.s.dark].join("|")
    readonly property var classes: {
        const seen = {};
        for (const w of Bridge.windows) {
            const cls = (w.cls || w.app || "").toLowerCase();
            if (cls && !seen[cls])
                seen[cls] = w;
        }
        return Object.keys(seen).map(k => ({ cls: k, win: seen[k] }));
    }

    x: -1000
    width: 24
    height: 24

    Repeater {
        model: ScriptModel {
            values: root.classes
            objectProp: "cls"
        }
        delegate: AppIcon {
            id: icon
            required property var modelData
            width: 24
            height: 24
            entry: Apps.entryForWindow(modelData.win)
            fallbackIcon: modelData.win.app || modelData.win.cls
            readonly property string stamp: root.stamp + "|" + (entry?.id ?? fallbackIcon)

            function save() {
                icon.grabToImage(r => r.saveToFile(root.dir + "/" + icon.modelData.cls + ".png"), Qt.size(48, 48));
            }
            // Let the shape and colours settle before grabbing.
            Timer {
                id: settle
                interval: 900
                onTriggered: icon.save()
            }
            onStampChanged: settle.restart()
            Component.onCompleted: settle.restart()
        }
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", dir])
}
