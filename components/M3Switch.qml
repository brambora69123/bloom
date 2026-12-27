import QtQuick
import qs.config

// Material 3 switch: the thumb grows and gains a check mark when on.
Item {
    id: root

    property bool checked: false
    signal toggled

    implicitWidth: 52
    implicitHeight: 32

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.primary : Theme.surfaceContainerHighest
        border.width: 2
        border.color: root.checked ? Theme.primary : Theme.outline
        Behavior on color { CAnim {} }
        Behavior on border.color { CAnim {} }
    }
    Rectangle {
        readonly property int size: area.pressed ? 28 : root.checked ? 24 : 16
        width: size
        height: size
        radius: size / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - 4 - size : 8 - (size - 16) / 2
        color: root.checked ? Theme.fgPrimary : Theme.outline
        Behavior on x { Anim { spec: Motion.spatialFast } }
        Behavior on width { Anim { spec: Motion.spatialFast } }
        Behavior on height { Anim { spec: Motion.spatialFast } }
        Behavior on color { CAnim {} }
        Icon {
            anchors.centerIn: parent
            icon: "check"
            size: 16
            weight: 700
            color: Theme.primary
            opacity: root.checked ? 1 : 0
            Behavior on opacity { Anim { spec: Motion.effects } }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
