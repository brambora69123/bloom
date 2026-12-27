pragma Singleton
import QtQuick
import Quickshell

// Material 3 Expressive shape library as polygons that share a vertex count, so any
// shape can morph smoothly into any other.
Singleton {
    id: root

    readonly property int vertices: 72
    readonly property var fns: ({
            circle: t => 1,
            cookie4: t => 1 + 0.10 * Math.cos(4 * t),
            cookie6: t => 1 + 0.08 * Math.cos(6 * t),
            cookie9: t => 1 + 0.07 * Math.cos(9 * t),
            cookie12: t => 1 + 0.05 * Math.cos(12 * t),
            clover4: t => 1 + 0.17 * Math.cos(4 * t),
            clover8: t => 1 + 0.12 * Math.cos(8 * t),
            sunny: t => 1 + 0.06 * Math.cos(8 * t),
            flower: t => 1 + 0.11 * Math.cos(6 * t),
            pentagon: t => 1 + 0.08 * Math.cos(5 * t),
            squircle: t => Math.pow(Math.pow(Math.abs(Math.cos(t)), 3.2) + Math.pow(Math.abs(Math.sin(t)), 3.2), -1 / 3.2)
        })
    readonly property var names: Object.keys(fns)
    property var _cache: ({})

    // Unit polygon in [-1, 1], starting at the top, clockwise.
    function unit(name) {
        if (_cache[name])
            return _cache[name];
        const f = fns[name] || fns.circle;
        const raw = [];
        let max = 0;
        for (let i = 0; i < vertices; i++) {
            const t = -Math.PI / 2 + i * 2 * Math.PI / vertices;
            const r = f(t);
            max = Math.max(max, r);
            raw.push([t, r]);
        }
        const pts = raw.map(([t, r]) => [Math.cos(t) * r / max, Math.sin(t) * r / max]);
        _cache[name] = pts;
        return pts;
    }

    function lerp(a, b, t) {
        const out = new Array(vertices);
        for (let i = 0; i < vertices; i++)
            out[i] = [a[i][0] + (b[i][0] - a[i][0]) * t, a[i][1] + (b[i][1] - a[i][1]) * t];
        return out;
    }

    function toPath(pts, w, h) {
        const hw = w / 2, hh = h / 2, out = new Array(vertices + 1);
        for (let i = 0; i < vertices; i++)
            out[i] = Qt.point(hw + pts[i][0] * hw, hh + pts[i][1] * hh);
        out[vertices] = out[0];
        return out;
    }

    // A stable, pleasant shape for any string (used to give each app its own shape).
    function forKey(key) {
        const pool = ["cookie9", "squircle", "clover4", "sunny", "flower", "cookie12", "circle", "pentagon", "cookie6"];
        let h = 0;
        for (let i = 0; i < key.length; i++)
            h = (h * 31 + key.charCodeAt(i)) >>> 0;
        return pool[h % pool.length];
    }
}
