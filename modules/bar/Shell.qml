import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services
import qs.modules.quicksettings
import qs.modules.launcher

// One top-layer surface per screen holding the bar "islands" and the popups that grow
// out of them (Material container transform). When nothing is open the surface is just
// the bar's height and only the pills take input; when a popup opens it stretches down
// (KWin clamps it to the free area) to catch outside clicks.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property int barH: 10 + Theme.pillHeight
    property bool expanded: Ui.popupOpen || collapse.running

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: expanded ? screen.height : barH + 10
    exclusiveZone: barH + 2
    color: "transparent"

    WlrLayershell.namespace: "bloom-shell"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: Ui.launcherOpen ? WlrKeyboardFocus.Exclusive : Ui.qsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: expanded ? null : pillsRegion
    Region {
        id: pillsRegion
        Region { item: left }
        Region { item: clock }
        Region { item: status }
    }

    BackgroundEffect.blurRegion: Config.s.blur ? blurRegion : null
    Region {
        id: blurRegion
        Region { item: left; radius: left.height / 2 }
        Region { item: clock; radius: clock.height / 2 }
        Region { item: status; radius: status.height / 2 }
        Region { item: qsBox.shown ? qsBox : null; radius: qsBox.radius }
        Region { item: launcherBox.shown ? launcherBox : null; radius: launcherBox.radius }
    }

    Connections {
        target: Ui
        function onPopupOpenChanged() {
            if (!Ui.popupOpen)
                collapse.restart();
        }
    }
    Timer {
        id: collapse
        interval: Motion.spatial.duration + 80
    }

    IdleInhibitor {
        window: win
        enabled: Ui.caffeine
    }

    // For checking the UI from scripts: `qs -c bloom ipc call bloom capture /tmp/x.png`
    function capture(path) {
        root.grabToImage(r => r.saveToFile(path));
    }

    FocusScope {
        id: root
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Ui.closePopups()

        // Outside click closes popups; dims the desktop behind the launcher.
        Rectangle {
            anchors.fill: parent
            color: "black"
            visible: win.expanded
            opacity: Ui.launcherOpen ? 0.28 : 0
            Behavior on opacity { Anim { spec: Motion.effects } }
            MouseArea {
                anchors.fill: parent
                onClicked: Ui.closePopups()
            }
        }

        LeftPill {
            id: left
            x: Theme.edge + 2
            y: 10
        }
        ClockPill {
            id: clock
            x: Math.round((win.width - width) / 2)
            y: 10
        }
        StatusPill {
            id: status
            x: win.width - width - Theme.edge - 2
            y: 10
        }

        // ---- quick settings: grows out of the status pill
        MorphContainer {
            id: qsBox
            open: Ui.qsOpen
            from: Qt.rect(status.x, status.y, status.width, status.height)
            to: Qt.rect(win.width - 356 - Theme.edge - 2, 10, 356, qs.implicitHeight + 32)
            fromRadius: 22
            toRadius: 32
            fromColor: Theme.panel

            Loader {
                id: qs
                x: 16
                y: 16
                width: 324
                active: win.expanded
                sourceComponent: QuickSettings {
                    width: 324
                }
            }
        }

        // ---- launcher: grows out of the launcher button
        MorphContainer {
            id: launcherBox
            open: Ui.launcherOpen
            from: Qt.rect(left.x + 4, left.y + 4, 36, 36)
            to: Qt.rect(Math.round((win.width - 700) / 2), win.barH + 24, 700, launcher.implicitHeight + 40)
            fromRadius: 18
            toRadius: 36
            fromColor: Theme.primary

            Loader {
                id: launcher
                x: 20
                y: 20
                width: 660
                active: win.expanded
                focus: Ui.launcherOpen
                sourceComponent: Launcher {
                    width: 660
                    active: Ui.launcherOpen
                    focus: Ui.launcherOpen
                }
            }
        }
    }
}
