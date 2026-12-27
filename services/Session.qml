pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Whether Bloom is the desktop shell (bloom.service) or Plasma is; switching runs
// scripts/session.py in its own systemd unit, since it stops whichever shell started it.
Singleton {
    id: root

    property bool bloomIsDesktop: false
    property bool switching: false

    function useBloom() { run("enable"); }
    function usePlasma() { run("disable"); }

    function run(cmd) {
        switching = true;
        Quickshell.execDetached(["systemd-run", "--user", "--collect", "--quiet", "--unit=bloom-session-" + cmd,
                                 "python3", Quickshell.shellDir + "/scripts/session.py", cmd]);
    }
    function refresh() { status.running = true; }

    Process {
        id: status
        command: ["python3", Quickshell.shellDir + "/scripts/session.py", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.bloomIsDesktop = text.trim() === "bloom"
        }
    }
}
