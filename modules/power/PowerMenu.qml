import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Session menu: lock, sleep, log out, restart, shut down. Replaces KDE's logout screen
// (KDE's "Log out…" requests and Ctrl+Alt+Del are routed here by the bridge).
// Log out / restart / shut down count down for a few seconds so a stray click is harmless.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property var actions: [
        { id: "lock", icon: "lock", label: I18n.tr("Lock"), shape: "squircle", confirm: false, cmd: ["loginctl", "lock-session"] },
        { id: "sleep", icon: "bedtime", label: I18n.tr("Sleep"), shape: "cookie9", confirm: false, cmd: ["systemctl", "suspend"] },
        { id: "logout", icon: "logout", label: I18n.tr("Log out"), shape: "clover4", confirm: true, cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logout"] },
        { id: "reboot", icon: "restart_alt", label: I18n.tr("Restart"), shape: "sunny", confirm: true, cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logoutAndReboot"] },
        { id: "shutdown", icon: "power_settings_new", label: I18n.tr("Shut down"), shape: "circle", confirm: true, cmd: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logoutAndShutdown"] }
    ]
    property int focusIndex: 0
    property var pending: null          // action counting down
    property int countdown: 0
    property bool shown: Ui.powerOpen

    visible: shown || hide.running
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "bloom-power"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    BackgroundEffect.blurRegion: Config.s.blur && shown ? full : null
    Region { id: full; item: scrim }

    onShownChanged: {
        if (shown) {
            const i = actions.findIndex(a => a.id === Ui.powerFocus);
            focusIndex = i >= 0 ? i : 0;
            pending = null;
            keys.forceActiveFocus();
        } else {
            hide.restart();
        }
    }
    Timer {
        id: hide
        interval: Motion.spatial.duration + 60
    }

    function close() {
        pending = null;
        Ui.powerOpen = false;
    }
    function run(a) {
        if (a.confirm && pending !== a) {
            pending = a;
            countdown = 5;
            tick.restart();
            return;
        }
        close();
        Quickshell.execDetached(a.cmd);
    }
    Timer {
        id: tick
        interval: 1000
        repeat: true
        running: win.pending !== null
        onTriggered: {
            if (--win.countdown <= 0)
                win.run(win.pending);
        }
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: "black"
        opacity: win.shown ? 0.45 : 0
        Behavior on opacity { Anim { spec: Motion.effects } }
        MouseArea {
            anchors.fill: parent
            onClicked: win.close()
        }
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        Keys.onEscapePressed: win.pending ? (win.pending = null) : win.close()
        Keys.onLeftPressed: win.focusIndex = Math.max(0, win.focusIndex - 1)
        Keys.onRightPressed: win.focusIndex = Math.min(win.actions.length - 1, win.focusIndex + 1)
        Keys.onReturnPressed: win.run(win.actions[win.focusIndex])
        Keys.onEnterPressed: win.run(win.actions[win.focusIndex])

        Column {
            anchors.centerIn: parent
            spacing: 36
            opacity: win.shown ? 1 : 0
            scale: win.shown ? 1 : 0.9
            Behavior on opacity { Anim { spec: Motion.effects } }
            Behavior on scale { Anim { spec: Motion.spatial } }

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: win.pending ? I18n.tr("%1 in %2…", "power menu countdown: %1 is the action (Restart, Shut down…), %2 the seconds left").arg(win.pending.label).arg(win.countdown) : I18n.tr("See you soon")
                font.pixelSize: 34
                font.weight: Font.DemiBold
                wdth: 118
                rond: 100
                color: "white"
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 28
                Repeater {
                    model: win.actions
                    delegate: Column {
                        id: act
                        required property var modelData
                        required property int index
                        readonly property bool focused: win.focusIndex === index || area.containsMouse
                        readonly property bool pendingThis: win.pending === modelData
                        spacing: 14
                        opacity: win.pending && !pendingThis ? 0.4 : 1
                        Behavior on opacity { Anim { spec: Motion.effects } }

                        Item {
                            width: 104
                            height: 104
                            scale: area.pressed ? 0.9 : act.focused ? 1.08 : 1
                            Behavior on scale { Anim { spec: Motion.spatial } }
                            MorphShape {
                                anchors.fill: parent
                                shape: act.pendingThis ? "cookie12" : act.focused ? act.modelData.shape : "circle"
                                color: act.pendingThis || act.focused ? Theme.primary : Theme.alpha(Theme.surfaceContainerHighest, 0.92)
                                rotation: act.pendingThis ? 360 * (5 - win.countdown) / 5 : act.focused ? 20 : 0
                                Behavior on rotation { Anim { spec: Motion.spatialSlow } }
                                Behavior on color { CAnim {} }
                            }
                            Icon {
                                anchors.centerIn: parent
                                icon: act.pendingThis ? "close" : act.modelData.icon
                                size: 40
                                fill: 1
                                color: act.pendingThis || act.focused ? Theme.fgPrimary : Theme.fgSurface
                            }
                            MouseArea {
                                id: area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: win.focusIndex = act.index
                                onClicked: act.pendingThis ? (win.pending = null) : win.run(act.modelData)
                            }
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: act.pendingThis ? I18n.tr("Cancel") : act.modelData.label
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: "white"
                        }
                    }
                }
            }
        }
    }
}
