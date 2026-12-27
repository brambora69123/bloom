import QtQuick
import qs.config
import qs.components
import qs.services

// Launcher button + workspace indicator.
Pill {
    id: root

    readonly property Item launcherButton: btn
    implicitWidth: row.implicitWidth + 4 + (dots.visible ? 14 : 4)
    implicitHeight: Theme.pillHeight

    Row {
        id: row
        x: 4
        height: parent.height
        spacing: 10

        Item {
            id: btn
            width: 36
            height: 36
            anchors.verticalCenter: parent.verticalCenter

            MorphShape {
                anchors.fill: parent
                shape: Ui.launcherOpen ? "cookie9" : hover.containsMouse ? "squircle" : "circle"
                color: Theme.primary
                rotation: Ui.launcherOpen ? 45 : 0
                scale: Ui.launcherOpen ? 1.1 : hover.pressed ? 0.9 : 1
                Behavior on rotation { Anim { spec: Motion.spatial } }
                Behavior on scale { Anim { spec: Motion.spatialFast } }
            }
            Icon {
                anchors.centerIn: parent
                icon: "apps"
                size: 20
                fill: 1
                color: Theme.fgPrimary
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Ui.toggleLauncher()
            }
        }

        Row {
            id: dots
            visible: Bridge.desktops.length > 1
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Repeater {
                model: Bridge.desktops
                delegate: Item {
                    id: dot
                    required property var modelData
                    required property int index
                    readonly property bool current: index === Bridge.currentIndex
                    readonly property bool busy: Bridge.windowsOnDesktop(modelData.id).length > 0
                    width: pip.width + 6
                    height: 24

                    Rectangle {
                        id: pip
                        anchors.centerIn: parent
                        width: dot.current ? 26 : 8
                        height: 8
                        radius: 4
                        color: dot.current ? Theme.primary : Theme.alpha(Theme.fgSurfaceVariant, dot.busy ? 0.75 : 0.35)
                        Behavior on width { Anim { spec: Motion.spatial } }
                        Behavior on color { CAnim {} }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Bridge.switchDesktop(dot.index)
                    }
                }
            }
        }
    }

    // Scroll anywhere on the pill to change desktop.
    WheelHandler {
        onWheel: e => {
            const n = Bridge.desktops.length;
            if (n > 1)
                Bridge.switchDesktop((Bridge.currentIndex + (e.angleDelta.y < 0 ? 1 : n - 1)) % n);
        }
    }
}
