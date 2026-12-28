import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services
import qs.modules.quicksettings
import qs.modules.launcher
import qs.modules.notifications
import qs.modules.clipboard
import qs.modules.dock

// One top-layer surface per screen holding the bar "islands" and the popups that grow
// out of them (Material container transform). When nothing is open the surface is just
// the bar's height and only the pills take input; when a popup opens it stretches down
// (KWin clamps it to the free area) to catch outside clicks.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    readonly property int barH: 10 + Theme.pillHeight
    readonly property string backdrop: Wallpaper.backdrop(screen)
    readonly property size screenSize: Qt.size(screen?.width ?? 0, screen?.height ?? 0)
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
    WlrLayershell.keyboardFocus: Ui.launcherOpen || Ui.clipOpen ? WlrKeyboardFocus.Exclusive : Ui.popupOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: expanded ? null : pillsRegion
    Region {
        id: pillsRegion
        Region { item: left }
        Region { item: clock }
        Region { item: status }
        Region { item: tray.visible ? tray : null }
    }

    BackgroundEffect.blurRegion: Config.s.blur ? blurRegion : null
    Region {
        id: blurRegion
        // The pills draw their own frosted backdrop (Pill.backdrop); KWin blurs only while
        // that isn't available (e.g. Plasma draws the wallpaper).
        BlurShape { target: win.backdrop ? null : left; cornerRadius: left.height / 2 }
        BlurShape { target: win.backdrop ? null : clock; cornerRadius: clock.height / 2 }
        BlurShape { target: win.backdrop ? null : status; cornerRadius: status.height / 2 }
        BlurShape { target: win.backdrop ? null : tray; cornerRadius: tray.height / 2 }
        BlurShape { target: qsBox.shown ? qsBox : null; cornerRadius: qsBox.radius; inset: 2 }
        BlurShape { target: centerBox.shown ? centerBox : null; cornerRadius: centerBox.radius; inset: 2 }
        BlurShape { target: clipBox.shown ? clipBox : null; cornerRadius: clipBox.radius; inset: 2 }
        BlurShape { target: trayBox.shown ? trayBox : null; cornerRadius: trayBox.radius; inset: 2 }
        BlurShape { target: launcherBox.shown ? launcherBox : null; cornerRadius: launcherBox.radius; inset: 2 }
        BlurShape { target: menuBox.shown ? menuBox : null; cornerRadius: menuBox.radius; inset: 2 }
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
        Keys.onEscapePressed: Ui.appMenu && Ui.launcherOpen ? Ui.closeAppMenu() : Ui.closePopups()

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
            backdrop: win.backdrop
            screenSize: win.screenSize
            screenPos: Qt.point(x, y)
            x: Theme.edge + 2
            y: 10
        }
        ClockPill {
            id: clock
            backdrop: win.backdrop
            screenSize: win.screenSize
            screenPos: Qt.point(x, y)
            x: Math.round((win.width - width) / 2)
            y: 10
        }
        StatusPill {
            id: status
            backdrop: win.backdrop
            screenSize: win.screenSize
            screenPos: Qt.point(x, y)
            x: win.width - width - Theme.edge - 2
            y: 10
        }
        TrayPill {
            id: tray
            backdrop: win.backdrop
            screenSize: win.screenSize
            screenPos: Qt.point(x, y)
            x: status.x - width - 8
            y: 10
            onMenuRequested: (item, x) => Ui.openTrayMenu(item, x)
        }
        MouseArea {
            // The clock pill opens the notification centre.
            x: clock.x
            y: clock.y
            width: clock.width
            height: clock.height
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.toggleCenter()
        }

        // ---- quick settings: grows out of the status pill
        MorphContainer {
            id: qsBox
            open: Ui.qsOpen
            from: Qt.rect(status.x, status.y, status.width, status.height)
            to: Qt.rect(win.width - 356 - Theme.edge - 2, win.barH + 8, 356, qs.implicitHeight + 32)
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

        // ---- notification centre + calendar: grows out of the clock
        MorphContainer {
            id: centerBox
            open: Ui.centerOpen
            from: Qt.rect(clock.x, clock.y, clock.width, clock.height)
            to: Qt.rect(Math.round((win.width - 452) / 2), win.barH + 8, 452, center.implicitHeight + 32)
            fromRadius: 22
            toRadius: 32
            fromColor: Theme.panel

            Loader {
                id: center
                x: 16
                y: 16
                width: 420
                active: win.expanded
                sourceComponent: Center {}
            }
        }

        // ---- clipboard history: also from the clock, wider
        MorphContainer {
            id: clipBox
            open: Ui.clipOpen
            from: Qt.rect(clock.x, clock.y, clock.width, clock.height)
            to: Qt.rect(Math.round((win.width - 620) / 2), win.barH + 24, 620, clip.implicitHeight + 40)
            fromRadius: 22
            toRadius: 32
            fromColor: Theme.panel

            Loader {
                id: clip
                x: 20
                y: 20
                width: 580
                active: win.expanded
                focus: Ui.clipOpen
                sourceComponent: ClipboardPanel {
                    width: 580
                    active: Ui.clipOpen
                    focus: Ui.clipOpen
                }
            }
        }

        // ---- tray menu: grows out of the tray icon
        MorphContainer {
            id: trayBox
            property var last: null
            readonly property real cx: Ui.trayMenu?.x ?? last?.x ?? 0
            open: Ui.trayMenu !== null
            from: Qt.rect(cx - 15, 17, 30, 30)
            to: Qt.rect(Math.max(10, Math.min(win.width - 322, cx - 156)), win.barH + 6, 312, trayMenu.implicitHeight + 16)
            fromRadius: 15
            toRadius: 24
            fromColor: Theme.panel
            Connections {
                target: Ui
                function onTrayMenuChanged() {
                    if (Ui.trayMenu)
                        trayBox.last = Ui.trayMenu;
                }
            }

            TrayMenu {
                id: trayMenu
                x: 16
                y: 8
                item: trayBox.last?.item ?? null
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

        // ---- an app's right-click menu (dock, launcher). Over the launcher, a click outside
        // the menu only closes the menu.
        MouseArea {
            anchors.fill: parent
            visible: Ui.appMenu !== null && Ui.launcherOpen
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: Ui.closeAppMenu()
        }
        MorphContainer {
            id: menuBox
            property var last: null
            readonly property var m: Ui.appMenu ?? last
            readonly property bool here: m !== null && (!m.screen || m.screen === win.screen?.name)
            readonly property bool fromDock: m?.from === "dock"
            readonly property real mw: appMenu.width + 16
            readonly property real mh: appMenu.implicitHeight + 16
            readonly property real ax: m?.x ?? 0
            readonly property real ay: m?.y ?? 0
            open: Ui.appMenu !== null && here
            // From the dock: grows up out of the icon. From the launcher: out of the click.
            from: fromDock ? Qt.rect(ax - 23, ay - 40, 46, 40) : Qt.rect(ax, ay, 24, 24)
            to: Qt.rect(Math.max(10, Math.min(win.width - mw - 10, fromDock ? ax - mw / 2 : ax)),
                        fromDock ? ay - mh - 14 : Math.max(win.barH + 8, Math.min(win.height - mh - 10, ay)), mw, mh)
            fromRadius: fromDock ? 20 : 12
            toRadius: 24
            fromColor: Theme.panel
            Connections {
                target: Ui
                function onAppMenuChanged() {
                    if (Ui.appMenu)
                        menuBox.last = Ui.appMenu;
                }
            }

            AppMenu {
                id: appMenu
                x: 8
                y: 8
                menu: menuBox.m
            }
        }
    }
}
