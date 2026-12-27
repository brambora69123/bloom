pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Bloom's own memory use (shell + bridge helper), shown in Settings → About.
Singleton {
    id: root

    property bool watching: false
    property real shellMb: 0
    property real bridgeMb: 0

    function rss(text) {
        const m = text.match(/VmRSS:\s+(\d+)/);
        return m ? Number(m[1]) / 1024 : 0;
    }

    Timer {
        running: root.watching
        triggeredOnStart: true
        interval: 2000
        repeat: true
        onTriggered: {
            selfStatus.reload();
            if (Bridge.pid)
                bridge.reload();
        }
    }
    FileView {
        id: selfStatus
        path: "/proc/" + Quickshell.processId + "/status"
        blockLoading: true
        onLoaded: root.shellMb = root.rss(text())
    }
    FileView {
        id: bridge
        path: Bridge.pid ? "/proc/" + Bridge.pid + "/status" : ""
        blockLoading: true
        onLoaded: root.bridgeMb = root.rss(text())
    }
}
