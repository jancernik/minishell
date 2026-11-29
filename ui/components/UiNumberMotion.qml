import QtQuick
import qs.theme

// The shared control motion for numbers: opacity, position and size. Place it
// in a Behavior enabled by UiMetrics.animate. Moves set `layoutDuration`.
NumberAnimation {
    duration: UiMetrics.controlDuration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: UiMetrics.motionCurve
}
