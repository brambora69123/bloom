import QtQuick
import qs.config

// Colour transition following the effects spring (no overshoot).
ColorAnimation {
    property var spec: Motion.effects
    duration: spec.duration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: spec.curve
}
