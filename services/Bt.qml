pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property var connected: adapter ? adapter.devices.values.filter(d => d.connected) : []
    readonly property string status: !available ? "Unavailable" : !enabled ? "Off" : connected.length === 0 ? "On" : connected.length === 1 ? connected[0].name : connected.length + " devices"
    readonly property string icon: !enabled ? "bluetooth_disabled" : connected.length ? "bluetooth_connected" : "bluetooth"

    function toggle() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
    function openSettings() {
        Quickshell.execDetached(["systemsettings", "kcm_bluetooth"]);
    }
}
