import QtQuick
import qs.config

// Quick-settings tile. Active tiles turn primary and morph into a full pill; pressing
// squishes the corners (Material Expressive "shape on press").
Item {
    id: root

    property string icon
    property string label
    property string sub
    property bool on: false
    signal clicked
    signal secondaryClicked

    implicitHeight: 58
    scale: area.pressed ? 0.95 : 1
    Behavior on scale { Anim { spec: Motion.spatialFast } }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: area.pressed ? 12 : root.on ? height / 2 : 18
        color: root.on ? Theme.primary : Theme.surfaceContainerHighest
        Behavior on radius { Anim { spec: Motion.spatial } }
        Behavior on color { CAnim {} }
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 12
        spacing: 10

        Rectangle {
            width: 38
            height: 38
            radius: 19
            anchors.verticalCenter: parent.verticalCenter
            color: root.on ? Theme.alpha(Theme.fgPrimary, 0.14) : Theme.alpha(Theme.fgSurface, 0.07)
            Icon {
                anchors.centerIn: parent
                icon: root.icon
                fill: root.on ? 1 : 0
                color: root.on ? Theme.fgPrimary : Theme.fgSurfaceVariant
            }
        }
        Column {
            width: parent.width - 48
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Txt {
                width: parent.width
                text: root.label
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wdth: root.label.length > 11 ? 82 : 100
                // Long labels (German, Japanese…) shrink a little before they're cut short.
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11
                color: root.on ? Theme.fgPrimary : Theme.fgSurface
            }
            Txt {
                width: parent.width
                text: root.sub
                font.pixelSize: 12
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
                color: root.on ? Theme.alpha(Theme.fgPrimary, 0.8) : Theme.fgSurfaceVariant
                visible: text.length > 0
            }
        }
    }

    StateLayer {
        id: area
        radius: bg.radius
        tint: root.on ? Theme.fgPrimary : Theme.fgSurface
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? root.secondaryClicked() : root.clicked()
    }
}
