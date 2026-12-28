pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Talks to scripts/bridge.py: KWin windows & desktops, brightness, Do-not-disturb, and
// whether plasmashell is running. See bridge.py for the protocol.
Singleton {
    id: root

    property bool ready: false
    property var windows: []
    property var desktops: []
    property string currentDesktop: ""
    readonly property int currentIndex: Math.max(0, desktops.findIndex(d => d.id === currentDesktop))
    readonly property var activeWindow: windows.find(w => w.active) ?? null
    property var dockCovered: ({})     // screen name → a window overlaps that screen's dock

    property bool plasmashell: true
    property bool brightnessAvailable: false
    property real brightness: 0.5
    property bool dnd: false
    property var layouts: []          // [{ short, variant, name }]
    property int layoutIndex: 0
    readonly property var layout: layouts[layoutIndex] ?? null
    readonly property int pid: proc.processId ?? 0

    signal toggleRequested(string name)
    signal powerRequested(string focus)
    signal keyPressed(string name)
    signal dockRequested(int index)
    signal layoutSwitched
    signal wallpaperRequested(string path)   // "Set as Wallpaper" from KDE apps
    signal scriptReady                       // the KWin script (re)started: resend dock areas

    function send(obj) {
        if (proc.running)
            proc.write(JSON.stringify(obj) + "\n");
    }
    function activate(id) { send({ cmd: "activate", id: id }); }
    function toggleWindow(id) { send({ cmd: "toggle", id: id }); }
    function minimize(id) { send({ cmd: "minimize", id: id }); }
    function close(id) { send({ cmd: "close", id: id }); }
    function switchDesktop(index) { send({ cmd: "desktop", index: index }); }
    // Where a screen's dock sits ({ x, y, width, height } in global logical px), so KWin can say
    // when a window overlaps it (dockCovered); null when the dock doesn't need to know.
    function setDockArea(screen, area) { send({ cmd: "dockArea", screen: screen, area: area }); }
    function setBrightness(v) {
        brightness = v;
        send({ cmd: "brightness", value: v });
    }
    function setDnd(on) {
        Config.s.dnd = on;
        send({ cmd: "dnd", on: on });
    }
    function setLayout(i) { send({ cmd: "layout", index: i }); }
    function nextLayout() { send({ cmd: "layoutNext" }); }
    function windowsOnDesktop(id) {
        return windows.filter(w => w.desktops.length === 0 || w.desktops.indexOf(id) >= 0);
    }

    function handle(line) {
        let e;
        try {
            e = JSON.parse(line);
        } catch (x) {
            return;
        }
        switch (e.type) {
        case "ready":
            ready = true;
            if (Config.s.dnd)
                send({ cmd: "dnd", on: true });
            break;
        case "state":
            windows = e.windows;
            desktops = e.desktops;
            currentDesktop = e.current;
            break;
        case "env":
            plasmashell = e.plasmashell;
            break;
        case "brightness":
            brightnessAvailable = e.available;
            if (e.available)
                brightness = e.value;
            break;
        case "dnd":
            dnd = e.on;
            break;
        case "toggle":
            toggleRequested(e.name);
            break;
        case "power":
            powerRequested(e.focus || "");
            break;
        case "key":
            keyPressed(e.name);
            break;
        case "wallpaper":
            wallpaperRequested(e.path);
            break;
        case "dock":
            dockRequested(e.index);
            break;
        case "dockCovered":
            dockCovered = e.screens;
            break;
        case "scriptReady":
            scriptReady();
            break;
        case "keyboard": {
            const changed = layouts.length > 0 && e.current !== layoutIndex;
            layouts = e.layouts;
            layoutIndex = e.current;
            if (changed)
                layoutSwitched();
            break;
        }
        case "error":
            console.warn("bridge:", e.where, e.message);
            break;
        }
    }

    Process {
        id: proc
        command: ["python3", "-u", Quickshell.shellDir + "/scripts/bridge.py"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => root.handle(line)
        }
        stderr: SplitParser {
            onRead: line => console.warn("bridge stderr:", line)
        }
        onExited: code => {
            root.ready = false;
            restart.start();
        }
    }

    Timer {
        id: restart
        interval: 2000
        onTriggered: proc.running = true
    }
}
