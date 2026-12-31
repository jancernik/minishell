pragma Singleton

import QtQuick

// Stand-in for theme/Theme.qml with fixed values. Motion is off unless a test sets a duration.
QtObject {
    readonly property string fontFamily: "Noto Sans"
    readonly property int cornerRadius: 15
    readonly property int surfaceRadius: 24
    readonly property int morphRadius: 32
    property int liquidMotionDuration: 0
    property string osdScrollDirection: "top-to-bottom"
    readonly property color liquidBackdropColor: "#000000"
    readonly property real liquidBackdropOpacity: 0.38
    readonly property int workspacesPerMonitor: 5
    property bool workspaceLivePreviews: false
}
