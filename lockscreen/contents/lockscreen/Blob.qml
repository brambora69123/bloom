import QtQuick
import QtQuick.Shapes

// A Material 3 Expressive shape (the same family Bloom uses), morphing from `shape` to
// `morphTo` as `t` goes 0 → 1. Self-contained: the lock screen runs in KDE's greeter, not
// in Bloom, so it can't use Bloom's components.
Shape {
    id: root

    property string shape: "circle"
    property string morphTo: shape
    property real t: 0
    property color color: "white"

    preferredRendererType: Shape.CurveRenderer

    readonly property int n: 72
    readonly property var fns: ({
            circle: a => 1,
            cookie9: a => 1 + 0.07 * Math.cos(9 * a),
            cookie12: a => 1 + 0.05 * Math.cos(12 * a),
            sunny: a => 1 + 0.06 * Math.cos(8 * a),
            squircle: a => Math.pow(Math.pow(Math.abs(Math.cos(a)), 3.2) + Math.pow(Math.abs(Math.sin(a)), 3.2), -1 / 3.2)
        })

    function unit(name) {
        const f = fns[name] || fns.circle;
        const raw = [];
        let max = 0;
        for (let i = 0; i < n; i++) {
            const a = -Math.PI / 2 + i * 2 * Math.PI / n;
            const r = f(a);
            max = Math.max(max, r);
            raw.push([Math.cos(a) * r, Math.sin(a) * r]);
        }
        return raw.map(p => [p[0] / max, p[1] / max]);
    }
    readonly property var from: unit(shape)
    readonly property var to: unit(morphTo)
    readonly property var points: {
        const hw = width / 2, hh = height / 2, k = Math.max(0, Math.min(1.2, t)), out = [];
        for (let i = 0; i <= n; i++) {
            const a = from[i % n], b = to[i % n];
            out.push(Qt.point(hw + (a[0] + (b[0] - a[0]) * k) * hw, hh + (a[1] + (b[1] - a[1]) * k) * hh));
        }
        return out;
    }

    ShapePath {
        fillColor: root.color
        strokeWidth: -1
        strokeColor: "transparent"
        PathPolyline { path: root.points }
    }
}
