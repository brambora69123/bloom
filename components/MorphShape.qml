import QtQuick
import QtQuick.Shapes
import qs.config

// A filled Material Expressive shape. Change `shape` and it morphs to the new one on a
// spatial spring (overshoot included, so cookies "pop").
Shape {
    id: root

    property string shape: "circle"
    property color color: Theme.primary
    property Item fillItem: null
    property var fillTransform: PlanarTransform.identity()
    property var spec: Motion.spatial

    property var _from: Shapes.unit(shape)
    property var _to: _from
    property real _t: 1

    preferredRendererType: Shape.CurveRenderer

    onShapeChanged: {
        _from = Shapes.lerp(_from, _to, _t);
        _to = Shapes.unit(shape);
        morph.restart();
    }

    Anim {
        id: morph
        target: root
        property: "_t"
        from: 0
        to: 1
        spec: root.spec
    }

    ShapePath {
        fillColor: root.color
        fillItem: root.fillItem
        fillTransform: root.fillTransform
        strokeColor: "transparent"
        strokeWidth: 0
        PathPolyline {
            path: Shapes.toPath(root._t >= 1 && root._from === root._to ? root._to : Shapes.lerp(root._from, root._to, root._t), root.width, root.height)
        }
    }
}
