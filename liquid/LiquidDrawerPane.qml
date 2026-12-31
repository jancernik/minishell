pragma ComponentBehavior: Bound

import QtQuick

// One view in a shared drawer. Implicit dimensions are used when no size is set.
// Its group moves it in and out. A pane that is sent somewhere else on the way
// continues from where it is, however many others are moving.
Item {
    id: root

    readonly property bool isLiquidDrawerPane: true

    property string paneId: ""
    property real paneWidth: -1
    property real paneHeight: -1
    property real triggerPosition: NaN
    readonly property bool moving: motion.running
    // Set by the group while the pane changes size around the frame's middle.
    property real inset: 0

    // Shown by its group. Hidden panes get no input, and panes stay enabled so
    // their controls never take the disabled look.
    visible: false

    transform: Translate {
        x: root.inset
    }

    function rest(shown: bool): void {
        motion.stop();
        root.x = 0;
        root.opacity = 1;
        root.visible = shown;
    }

    // Slides to `offset` and fades to `level` over `duration`. A hidden pane
    // starts transparent at `from`.
    function slide(from: real, offset: real, level: real, duration: int): void {
        motion.stop();
        if (!root.visible) {
            root.x = from;
            root.opacity = 0;
            root.visible = true;
        }
        slideMotion.to = offset;
        fadeMotion.to = level;
        slideMotion.duration = fadeMotion.duration = duration;
        motion.start();
    }

    ParallelAnimation {
        id: motion

        onFinished: {
            if (root.opacity === 0)
                root.rest(false);
        }

        NumberAnimation {
            id: slideMotion
            target: root
            property: "x"
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: fadeMotion
            target: root
            property: "opacity"
            easing.type: Easing.OutCubic
        }
    }
}
