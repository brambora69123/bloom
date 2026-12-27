pragma Singleton
import QtQuick
import Quickshell

// Material 3 Expressive motion: physical springs (stiffness + damping ratio), turned into
// Qt bezier-spline easing curves so every animation runs on Qt's animation driver.
//
// Usage:  Behavior on x { Anim { spec: Motion.spatial } }
Singleton {
    id: root

    readonly property string feel: Config.s.feel
    readonly property real speed: Math.max(0.25, Config.s.animSpeed)

    // Damping ratios per feel: [spatial, spatialFast, spatialSlow]. 1.0 = no overshoot.
    readonly property var damping: ({
            calm: [1.0, 1.0, 1.0],
            balanced: [0.9, 0.9, 0.9],
            expressive: [0.8, 0.6, 0.8]
        })[feel] || [0.8, 0.6, 0.8]

    // Spatial springs move and resize things (may overshoot). Effects springs fade and
    // recolour (never overshoot).
    readonly property var spatial: spring(380, damping[0])
    readonly property var spatialFast: spring(800, damping[1])
    readonly property var spatialSlow: spring(200, damping[2])
    readonly property var effects: spring(1600, 1)
    readonly property var effectsFast: spring(3800, 1)
    readonly property var effectsSlow: spring(800, 1)

    function spring(stiffness, zeta) {
        const k = stiffness * speed * speed;
        const w0 = Math.sqrt(k);
        let f;
        if (zeta < 1) {
            const wd = w0 * Math.sqrt(1 - zeta * zeta);
            f = t => 1 - Math.exp(-zeta * w0 * t) * (Math.cos(wd * t) + (zeta * w0 / wd) * Math.sin(wd * t));
        } else {
            f = t => 1 - Math.exp(-w0 * t) * (1 + w0 * t);
        }
        // Settling time: last moment the spring is more than 0.3% away from rest.
        let T = 0.05;
        for (let t = 0; t < 4; t += 0.002)
            if (Math.abs(f(t) - 1) > 0.003)
                T = t;

        // Sample, then fit a Catmull-Rom spline through the samples as cubic beziers.
        // Keep n ≤ 10: Qt 6.12 crashes when an animation whose BezierSpline easing has
        // more than ~10 segments is destroyed. 9 still tracks the overshoot closely.
        const n = 9, P = [];
        for (let i = 0; i <= n; i++)
            P.push([i / n, i === n ? 1 : f(T * i / n)]);
        const at = i => i < 0 ? [2 * P[0][0] - P[1][0], P[1][1]] : i > n ? [2 * P[n][0] - P[n - 1][0], P[n][1]] : P[i];
        const curve = [];
        for (let i = 0; i < n; i++) {
            const p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
            curve.push(p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6, p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6, p2[0], p2[1]);
        }
        return {
            duration: Math.round(T * 1000),
            curve: curve
        };
    }
}
