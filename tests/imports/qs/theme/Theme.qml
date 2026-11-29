pragma Singleton

import QtQuick

// Stand-in for theme/Theme.qml with fixed values. Motion is off unless a test sets a duration.
QtObject {
    readonly property string fontFamily: "Noto Sans"
    readonly property int surfaceRadius: 24
    readonly property int morphRadius: 32
    property int liquidMotionDuration: 0
    property string osdScrollDirection: "top-to-bottom"
    readonly property color liquidBackdropColor: "#000000"
    readonly property real liquidBackdropOpacity: 0.38
    readonly property real liquidDeformScale: 0
    readonly property real liquidMaxStretch: 0.35
    readonly property real liquidStiffness: 200
    readonly property real liquidDamping: 16
    readonly property real liquidBulge: 0
    readonly property real liquidNeck: 0
    readonly property real liquidContentTravel: 1
    readonly property real liquidEmergeWidth: 1
    readonly property real liquidCornerEmerge: 0
    readonly property real liquidTriggerEmergeWidth: 1
    property bool liquidSpring: false
    readonly property bool liquidDeformContent: true
    readonly property real liquidBounce: 0.2
    property bool liquidContentFade: false
    readonly property real liquidContentScale: 0.05
}
