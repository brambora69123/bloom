import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.config
import qs.components
import qs.services

// Tray icons (Discord, Steam, …). Click to open the app, right-click for its menu
// (drawn by Bloom), middle-click for its secondary action, scroll to scroll.
Pill {
    id: root

    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)
    signal menuRequested(var item, real x)

    visible: items.length > 0
    implicitWidth: row.implicitWidth + 24
    implicitHeight: Theme.pillHeight

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.items
            delegate: Item {
                id: cell
                required property var modelData
                width: 30
                height: 30

                Rectangle {
                    anchors.fill: parent
                    radius: area.containsMouse ? 10 : 15
                    color: Theme.fgSurface
                    opacity: area.pressed ? 0.14 : area.containsMouse ? 0.09 : 0
                    Behavior on radius { Anim { spec: Motion.spatialFast } }
                    Behavior on opacity { Anim { spec: Motion.effectsFast } }
                }
                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 18
                    source: cell.modelData.icon
                    asynchronous: true
                    scale: area.pressed ? 0.85 : 1
                    Behavior on scale { Anim { spec: Motion.spatialFast } }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: m => {
                        const it = cell.modelData;
                        const x = cell.mapToItem(null, cell.width / 2, 0).x;
                        if (m.button === Qt.MiddleButton)
                            it.secondaryActivate();
                        else if (m.button === Qt.RightButton || it.onlyMenu)
                            it.hasMenu ? root.menuRequested(it, x) : it.activate();
                        else
                            it.activate();
                    }
                    onWheel: w => cell.modelData.scroll(w.angleDelta.y, false)
                }
            }
        }
    }
}
