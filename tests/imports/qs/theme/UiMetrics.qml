pragma Singleton

import QtQuick
import qs.services

// Stand-in for theme/UiMetrics.qml without the settings, so tests can set the radius.
QtObject {
    property int radius: 8
    readonly property int iconRadius: Math.max(4, radius - 2)
    readonly property int cardRadius: radius + 2
    readonly property int iconTileSize: 33
    readonly property int buttonVisualHeight: 34
    readonly property int minimumTarget: 44
    readonly property int gap: 8
    readonly property int rowGap: 6
    readonly property int sectionTitleHeight: 30
    readonly property int drawerPadding: 22
    readonly property int rowMinHeight: 56
    readonly property int rowPadding: 18
    readonly property real disabledOpacity: 0.45
    readonly property bool animate: Theme.liquidMotionDuration > 0 && !Config.applyingValues
    readonly property int controlDuration: 180
    // Moves and size changes take a little longer than fades.
    readonly property int layoutDuration: 260
    // The liquid chrome's easing, shared by every control transition.
    readonly property var motionCurve: [0.22, 1, 0.36, 1, 1, 1]
    readonly property var expansionCurve: [0.4, 0, 0.1, 1, 1, 1]
    readonly property int expansionDuration: Theme.liquidMotionDuration * 1.35
}
