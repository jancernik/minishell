import QtQuick
import qs.theme

// The shared control motion for colors. Place it in a Behavior enabled by
// UiMetrics.animate.
ColorAnimation {
    duration: UiMetrics.controlDuration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: UiMetrics.motionCurve
}
