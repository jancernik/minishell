pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.modules.workspacePreview.services
import qs.theme
import qs.ui.components

// One workspace in the preview. The workspace on screen takes the selected fill.
// grow() enlarges the picture over `stage`. Once it all but covers it, `covered`
// asks for the workspace itself, which takes the picture's place at the end.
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
    readonly property var windows: PreviewService.windows.filter(window => window.workspace === workspaceId)
    // Whether the pictures follow their windows all the time.
    property bool live: false
    readonly property bool growing: root._growing
    property bool _growing: false
    // From the picture's place in the tile to all of the stage.
    property real _progress: 0
    property bool _asked: false
    property point _start: Qt.point(0, 0)

    // On its way to the whole screen, or there.
    readonly property bool coming: _growing && !handover.running
    readonly property bool grown: _growing && _progress === 1
    property int _order: 0

    // The growing picture hides all but the edge of what is below it.
    signal covered
    signal finished

    // The picture with the highest `order` is on top.
    function grow(order: int): void {
        handover.stop();
        picture.opacity = 1;
        root._order = order;
        root._start = frame.mapToItem(root.stage, 0, 0);
        root._progress = 0;
        root._asked = false;
        root._growing = true;
        growth.restart();
    }

    // Lets go of the picture and shows what is below.
    function release(): void {
        if (!root.coming)
            return;
        growth.stop();
        handover.restart();
    }

    // Lets go of a picture that another one hides.
    function drop(): void {
        growth.stop();
        handover.stop();
        root._growing = false;
        picture.opacity = 1;
    }

    on_ProgressChanged: {
        if (!root._growing || root._asked || root._progress < 0.985)
            return;
        root._asked = true;
        root.covered();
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
            readonly property real roundsBy: ScreenShape.radius - UiMetrics.iconRadius
            readonly property real shownRadius: UiMetrics.iconRadius + roundsBy * root._progress
            readonly property real shownScale: fromScale + (1 - fromScale) * root._progress

            parent: root._growing ? root.stage : frame
            x: root._growing ? root._start.x * (1 - root._progress) : 0
            y: root._growing ? root._start.y * (1 - root._progress) : 0
            width: root._growing ? root.stage.width : frame.width
            height: root._growing ? root.stage.height : frame.height
            scale: root._growing ? shownScale : 1
            transformOrigin: Item.TopLeft
            z: root._growing ? root._order : 0
            live: root.live || root._growing
            // Ends as round as the screen's own corners, which it covers.
            radius: root._growing ? shownRadius / shownScale : UiMetrics.iconRadius
            windows: root.pictures || root._growing ? root.windows : []
            backdrop: root.backdrop
        }
    }

    NumberAnimation {
        id: growth
        target: root
        property: "_progress"
        to: 1
        duration: UiMetrics.expansionDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: UiMetrics.expansionCurve
        onFinished: root.finished()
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
