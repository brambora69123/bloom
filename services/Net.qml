pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Network status from NetworkManager. `nmcli monitor` tells us when something changes,
// so there is no polling.
Singleton {
    id: root

    property string kind: "none"      // "ethernet" | "wifi" | "none"
    property string name: ""
    property bool connected: false
    property bool hasWifi: false
    property bool wifiEnabled: false

    readonly property string icon: !connected ? (hasWifi && !wifiEnabled ? "wifi_off" : "signal_disconnected") : kind === "wifi" ? "wifi" : "lan"
    readonly property string label: kind === "wifi" ? I18n.tr("Wi-Fi") : kind === "ethernet" ? I18n.tr("Ethernet") : hasWifi ? I18n.tr("Wi-Fi") : I18n.tr("Network")
    readonly property string status: connected ? (kind === "wifi" ? name : I18n.tr("Connected")) : hasWifi && !wifiEnabled ? I18n.tr("Off") : I18n.tr("Disconnected")

    function toggle() {
        if (hasWifi)
            Quickshell.execDetached(["nmcli", "radio", "wifi", wifiEnabled ? "off" : "on"]);
        else
            openSettings();
    }
    function openSettings() {
        Quickshell.execDetached(["systemsettings", "kcm_networkmanagement"]);
    }

    function parse(text) {
        // nmcli -t escapes ':' inside fields as '\:'
        let best = null;
        let wifi = false;
        for (const line of text.split("\n")) {
            if (!line)
                continue;
            const f = [];
            let cur = "";
            for (let i = 0; i < line.length; i++) {
                if (line[i] === "\\" && i + 1 < line.length) {
                    cur += line[++i];
                } else if (line[i] === ":") {
                    f.push(cur);
                    cur = "";
                } else {
                    cur += line[i];
                }
            }
            f.push(cur);
            const [type, state, conn] = f;
            if (type === "wifi")
                wifi = true;
            if ((type === "ethernet" || type === "wifi") && state === "connected" && (!best || type === "ethernet"))
                best = { kind: type, name: conn };
        }
        hasWifi = wifi;
        connected = best !== null;
        kind = best ? best.kind : "none";
        name = best ? best.name : "";
        if (wifi)
            radio.running = true;
    }

    Process {
        id: monitor
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: _ => debounce.restart()
        }
    }
    Timer {
        id: debounce
        interval: 250
        onTriggered: query.running = true
    }
    Process {
        id: query
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }
    Process {
        id: radio
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: root.wifiEnabled = text.trim() === "enabled"
        }
    }
}
