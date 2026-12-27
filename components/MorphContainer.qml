import QtQuick
import QtQuick.Effects
import qs.config

// Material "container transform": a surface that grows out of the control that opened it
// (a pill, a button) into a full panel, revealing its content, and shrinks back on close.
Item {
    id: root

    property bool open: false
    property rect from: Qt.rect(0, 0, 40, 40)
    property rect to: Qt.rect(0, 0, 300, 300)
    property real fromRadius: from.height / 2
    property real toRadius: 32
    property color fromColor: Theme.panelStrong
    property color toColor: Theme.panelStrong
    property var spec: Motion.spatial
    default property alias content: inner.data

    readonly property real progress: Math.max(0, Math.min(1, (width - from.width) / Math.max(1, to.width - from.width)))
    readonly property real radius: Math.max(0, fromRadius + (toRadius - fromRadius) * Math.min(1, progress))
    readonly property bool shown: visible

    x: open ? to.x : from.x
    y: open ? to.y : from.y
    width: open ? to.width : from.width
    height: open ? to.height : from.height
    visible: open || progress > 0.02

    Behavior on x { Anim { spec: root.spec } }
    Behavior on y { Anim { spec: root.spec } }
    Behavior on width { Anim { spec: root.spec } }
    Behavior on height { Anim { spec: root.spec } }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    RectangularShadow {
        anchors.fill: bg
        radius: root.radius
        blur: 30
        offset.y: 10
        color: Qt.rgba(0, 0, 0, 0.32 * Math.min(1, root.progress * 1.5))
    }
    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.radius
        color: root.mix(root.fromColor, root.toColor, Math.min(1, root.progress * 2.5))
    }
    Item {
        anchors.fill: parent
        clip: true
        Item {
            id: inner
            x: root.to.x - root.x
            y: root.to.y - root.y
            width: root.to.width
            height: root.to.height
            opacity: Math.pow(Math.max(0, (root.progress - 0.25) / 0.75), 1.6)
        }
    }
}
