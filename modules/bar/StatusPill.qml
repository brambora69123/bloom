import QtQuick
import qs.config
import qs.components
import qs.services

// Network, Bluetooth, volume and notifications. Click for quick settings; scroll for volume.
Pill {
    id: root

    implicitWidth: row.implicitWidth + 32
    implicitHeight: Theme.pillHeight
    color: hover.containsMouse ? Theme.alpha(Theme.surfaceContainerHigh, Config.s.blur ? 0.85 : 0.98) : Theme.panel

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 14

        Rectangle {
            id: kbd
            visible: Bridge.layouts.length > 1
            width: kbdText.implicitWidth + 14
            height: 24
            radius: kbdArea.containsMouse ? 8 : 12
            anchors.verticalCenter: parent.verticalCenter
            color: kbdArea.containsMouse ? Theme.primary : Theme.alpha(Theme.fgSurface, 0.08)
            Behavior on radius { Anim { spec: Motion.spatialFast } }
            Behavior on color { CAnim {} }
            Txt {
                id: kbdText
                anchors.centerIn: parent
                text: (Bridge.layout?.short ?? "").toUpperCase()
                font.pixelSize: 12
                font.weight: Font.Bold
                font.letterSpacing: 0.5
                color: kbdArea.containsMouse ? Theme.fgPrimary : Theme.fgSurfaceVariant
            }
            MouseArea {
                id: kbdArea
                anchors.fill: parent
                anchors.margins: -4
                z: 2
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Bridge.nextLayout()
            }
        }
        Icon { icon: Net.icon; color: Theme.fgSurfaceVariant; size: 19 }
        Icon { icon: Bt.icon; visible: Bt.available && Bt.enabled; color: Theme.fgSurfaceVariant; size: 19 }
        Icon { icon: Audio.icon; color: Theme.fgSurfaceVariant; size: 19 }
        Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: Theme.outlineVariant }
        Item {
            width: 19
            height: 19
            anchors.verticalCenter: parent.verticalCenter
            Icon {
                anchors.centerIn: parent
                icon: Config.s.dnd ? "do_not_disturb_on" : "notifications"
                color: Theme.fgSurfaceVariant
                size: 19
                fill: Config.s.dnd ? 1 : 0
            }
            Rectangle {
                width: 8
                height: 8
                radius: 4
                x: 12
                y: -1
                color: Theme.tertiary
                border.width: 2
                border.color: Theme.surfaceContainer
                scale: Notifs.unread > 0 && !Config.s.dnd ? 1 : 0
                Behavior on scale { Anim { spec: Motion.spatial } }
            }
        }
    }

    MouseArea {
        id: hover
        z: -1
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggleQs()
        onWheel: w => Audio.setVolume(Audio.volume + (w.angleDelta.y > 0 ? 0.05 : -0.05))
    }
}
