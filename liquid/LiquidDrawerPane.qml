pragma ComponentBehavior: Bound

import QtQuick

// One view in a shared drawer. Implicit dimensions are used when no size is set.
Item {
    readonly property bool isLiquidDrawerPane: true

    property string paneId: ""
    property real paneWidth: -1
    property real paneHeight: -1
    property real triggerPosition: NaN

    // Shown by its group. Hidden panes get no input, and panes stay enabled so
    // their controls never take the disabled look.
    visible: false
}
