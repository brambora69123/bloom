import QtQuick
import qs.config

// Round icon button that morphs to a squircle on hover.
Item {
    id: root

    property string icon
    property color color: Theme.surfaceContainerHighest
    property color iconColor: Theme.fgSurfaceVariant
    property int size: 40
    property real fill: 0
    signal clicked

    implicitWidth: size
    implicitHeight: size
    scale: area.pressed ? 0.9 : 1
    Behavior on scale { Anim { spec: Motion.spatialFast } }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: area.containsMouse ? root.size * 0.32 : root.size / 2
        color: root.color
        Behavior on radius { Anim { spec: Motion.spatialFast } }
        Behavior on color { CAnim {} }
    }
    Icon {
        anchors.centerIn: parent
        icon: root.icon
        size: Math.round(root.size * 0.48)
        color: root.iconColor
        fill: root.fill
    }
    StateLayer {
        id: area
        radius: bg.radius
        onClicked: root.clicked()
    }
}
