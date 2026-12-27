import QtQuick
import QtQuick.Shapes
import qs.config
import qs.components

// Material Expressive wavy progress: the played part ripples while music plays and
// flattens into a line when paused. Animates only while visible and playing.
Item {
    id: root

    property real progress: 0
    property bool playing: false
    property bool canSeek: false
    signal seek(real fraction)

    property real amp: playing ? 3 : 0
    property real phase: 0
    readonly property real done: Math.max(0, Math.min(1, progress)) * width

    implicitHeight: 16
    Behavior on amp { Anim { spec: Motion.effectsSlow } }

    FrameAnimation {
        running: root.visible && (root.playing || root.amp > 0.05)
        onTriggered: root.phase += frameTime * 5.5
    }

    function wave(done, a, ph) {
        const pts = [];
        for (let x = 0; x <= done; x += 2)
            pts.push(Qt.point(x, 8 + a * Math.sin(x / 22 * 2 * Math.PI - ph)));
        if (pts.length < 2)
            pts.push(Qt.point(0.5, 8));
        return pts;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.primary
            strokeWidth: 3.2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: root.wave(root.done, root.amp, root.phase)
            }
        }
    }
    Rectangle {
        x: root.done + 8
        width: Math.max(0, root.width - x)
        height: 3
        radius: 1.5
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.outlineVariant
        Rectangle {
            width: 4
            height: 4
            radius: 2
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.primary
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.canSeek
        cursorShape: Qt.PointingHandCursor
        onClicked: m => root.seek(m.x / width)
    }
}
