import QtQuick
import qs.config

// A NumberAnimation that follows one of the Motion springs.
NumberAnimation {
    property var spec: Motion.spatial
    duration: spec.duration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: spec.curve
}
