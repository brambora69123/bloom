import QtQuick
import qs.config

// Material 3 button: filled or outlined; the corners tighten on hover.
Item {
    id: btn

    property string label
    property string icon
    property bool filled: true
    property bool enabled: true
    signal clicked

    width: row.implicitWidth + 40
    height: 44
    opacity: enabled ? 1 : 0.5

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: a.containsMouse ? 14 : 22
        color: btn.filled ? Theme.primary : "transparent"
        border.width: btn.filled ? 0 : 1
        border.color: Theme.outline
        Behavior on radius { Anim { spec: Motion.spatialFast } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon {
            visible: btn.icon.length > 0
            anchors.verticalCenter: parent.verticalCenter
            icon: btn.icon
            size: 18
            color: t.color
        }
        Txt {
            id: t
            anchors.verticalCenter: parent.verticalCenter
            text: btn.label
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: btn.filled ? Theme.fgPrimary : Theme.primary
        }
    }
    StateLayer {
        id: a
        enabled: btn.enabled
        radius: bg.radius
        tint: btn.filled ? Theme.fgPrimary : Theme.primary
        onClicked: btn.clicked()
    }
}
