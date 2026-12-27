import QtQuick
import qs.config

// Material 3 Expressive slider: thick track, a gap either side of a slim handle, and a
// stop dot at the end. The handle narrows while you drag it.
Item {
    id: root

    property real value: 0.5
    property string icon: ""
    property bool small: false
    signal moved(real value)
    signal iconClicked

    readonly property real v: Math.max(0, Math.min(1, value))
    readonly property int r: small ? 10 : 16
    readonly property bool dragging: drag.pressed

    implicitHeight: small ? 28 : 44
    implicitWidth: 200

    Rectangle {
        id: active
        x: 0
        width: Math.max(12, root.v * root.width - 7)
        height: parent.height
        topLeftRadius: root.r
        bottomLeftRadius: root.r
        topRightRadius: 4
        bottomRightRadius: 4
        color: Theme.primary
        Behavior on width {
            enabled: !root.dragging
            Anim { spec: Motion.spatialFast }
        }
    }
    Rectangle {
        x: root.v * root.width + 7
        width: Math.max(0, root.width - x)
        height: parent.height
        topRightRadius: root.r
        bottomRightRadius: root.r
        topLeftRadius: 4
        bottomLeftRadius: 4
        color: Theme.secondaryContainer
        Behavior on x {
            enabled: !root.dragging
            Anim { spec: Motion.spatialFast }
        }
        Rectangle {
            width: 4
            height: 4
            radius: 2
            anchors.right: parent.right
            anchors.rightMargin: root.small ? 6 : 9
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.primary
        }
    }
    Rectangle {
        id: handle
        width: root.dragging ? 2 : 4
        height: parent.height + 8
        radius: width / 2
        x: root.v * root.width - width / 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.primary
        Behavior on width { Anim { spec: Motion.spatialFast } }
        Behavior on x {
            enabled: !root.dragging
            Anim { spec: Motion.spatialFast }
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(mx) {
            root.moved(Math.max(0, Math.min(1, mx / width)));
        }
        onPressed: m => {
            if (root.icon && m.x < 40 && !root.small) {
                root.iconClicked();
                m.accepted = false;
                return;
            }
            set(m.x);
        }
        onPositionChanged: m => {
            if (pressed)
                set(m.x);
        }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.v + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }

    Icon {
        visible: root.icon.length > 0
        icon: root.icon
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        fill: 1
        color: root.v > 0.14 ? Theme.fgPrimary : Theme.fgSecondaryContainer
        Behavior on color { CAnim {} }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            cursorShape: Qt.PointingHandCursor
            onClicked: root.iconClicked()
        }
    }
}
