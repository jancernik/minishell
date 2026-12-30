pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.services
import qs.theme
import qs.ui.components

// One workspace in the preview. The workspace on screen takes the selected fill.
// grow() enlarges the picture over `stage` until it covers it, and `covered` then
// asks for the workspace itself. settle() gives its place to what is below.
Controls.AbstractButton {
    id: root

    required property int workspaceId
    // The number its key has on this monitor.
    required property int number
    required property bool current
    required property real pictureHeight
    // Whether to hold pictures of the windows. They take graphics memory.
    required property bool pictures
    required property WorkspaceBackdrop backdrop
    // The area windows can use, above everything but the bar.
    required property Item stage
    readonly property var windows: HyprlandService.windows.filter(window => window.workspace === workspaceId)
    readonly property bool growing: root._growing
    property bool _growing: false
    // From the picture's place in the tile to all of the stage.
    property real _progress: 0
    property point _start: Qt.point(0, 0)

    signal covered

    function grow(): void {
        root._start = frame.mapToItem(root.stage, 0, 0);
        root._progress = 0;
        root._growing = true;
        growth.restart();
    }

    // Lets go of the picture: its workspace is there, or another one was chosen
    // on the way.
    function settle(): void {
        growth.stop();
        unanswered.stop();
        if (root._growing)
            handover.restart();
    }

    padding: UiMetrics.gap
    Accessible.name: "Workspace " + number
    Accessible.description: windows.map(window => window.title).join(", ") || "Empty"

    background: UiTonalFill {
        radius: UiMetrics.cardRadius
        selected: root.current
        hovered: root.hovered
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: parent
        anchors.margins: -4
        targetRadius: UiMetrics.cardRadius
        visible: root.visualFocus
    }

    UiPointerCursor {
        enabled: root.enabled
    }

    contentItem: Item {
        id: frame

        implicitHeight: root.pictureHeight

        // While growing it has the stage's size and is scaled down, so only the
        // scale changes from frame to frame.
        WorkspacePicture {
            id: picture

            readonly property real fromScale: frame.width / Math.max(1, root.stage.width)
            readonly property real shownScale: fromScale + (1 - fromScale) * root._progress

            parent: root._growing ? root.stage : frame
            x: root._growing ? root._start.x * (1 - root._progress) : 0
            y: root._growing ? root._start.y * (1 - root._progress) : 0
            width: root._growing ? root.stage.width : frame.width
            height: root._growing ? root.stage.height : frame.height
            scale: root._growing ? shownScale : 1
            transformOrigin: Item.TopLeft
            radius: root._growing ? UiMetrics.iconRadius * (1 - root._progress) / shownScale : UiMetrics.iconRadius
            windows: root.pictures || root._growing ? root.windows : []
            backdrop: root.backdrop
        }
    }

    NumberAnimation {
        id: growth
        target: root
        property: "_progress"
        to: 1
        duration: UiMetrics.layoutDuration * 1.25
        easing.type: Easing.BezierSpline
        easing.bezierCurve: UiMetrics.motionCurve
        onFinished: {
            root.covered();
            unanswered.restart();
        }
    }

    // Hyprland did not go there.
    Timer {
        id: unanswered
        interval: 500
        onTriggered: root.settle()
    }

    SequentialAnimation {
        id: handover

        // Until the workspace below has been drawn.
        PauseAnimation {
            duration: 40
        }
        UiNumberMotion {
            target: picture
            property: "opacity"
            to: 0
        }
        ScriptAction {
            script: {
                root._growing = false;
                picture.opacity = 1;
            }
        }
    }
}
