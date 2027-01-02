import QtQuick
import qs.theme

// Goes from the workspace on screen to one chosen in the workspace preview,
// whose picture grows to the whole screen. A picture of the workspace being
// left covers the screen meanwhile, so Hyprland switches underneath at once and
// the growing picture shows the windows live. Without that cover the switch
// waits until the growing picture hides it.
Item {
    id: root

    // Index of the workspace on screen.
    required property int current
    // One tile for each workspace. A tile has the functions grow(order), release()
    // and drop(), and the properties `coming` and `grown`.
    required property Repeater tiles
    // The picture on the cover. Its isComplete() says whether it can be shown.
    required property var cover
    // The chosen workspace, or -1.
    property int heading: -1
    // The workspace on the cover.
    property int leaving: current
    property real coverOpacity: 0
    readonly property bool active: heading >= 0 || coverOpacity > 0
    // A workspace is chosen, but Hyprland is not told yet.
    readonly property bool pending: heading >= 0 && !_asked
    // The cover follows the windows until the switch.
    readonly property bool preparing: waiting.running
    property int _order: 0
    property bool _asked: true
    property int _framesSinceCover: 0

    signal switchRequested(int index)
    // The grown picture covers everything, and is about to give way.
    signal arrived

    function tileAt(index: int): var {
        return root.tiles.itemAt(index);
    }

    // `covers` is whether the cover can show the workspace being left.
    function go(index: int, covers: bool): void {
        unanswered.stop();
        uncover.stop();
        if (root.heading < 0) {
            root.leaving = root.current;
            root.coverOpacity = 0;
        }
        root.heading = index;
        root._asked = false;
        root._framesSinceCover = 0;
        root._order++;
        root.tileAt(index).grow(root._order);
        waiting.stop();
        if (covers)
            waiting.start();
    }

    // Takes back a choice that Hyprland is not told yet.
    function cancel(): void {
        if (root.pending)
            root.letGo();
    }

    function askOnce(): void {
        waiting.stop();
        if (root._asked)
            return;
        root._asked = true;
        root.switchRequested(root.heading);
    }

    // The growing picture hides what is below it.
    function hidden(index: int): void {
        if (index === root.heading)
            root.askOnce();
    }

    function finished(index: int): void {
        if (index !== root.heading)
            return;
        if (root.current === root.heading)
            root.settle();
        else
            unanswered.restart();
    }

    // The chosen workspace is on screen, below its picture.
    function settle(): void {
        root.arrived();
        const index = root.heading;
        unanswered.stop();
        root.heading = -1;
        root.coverOpacity = 0;
        for (let other = 0; other < root.tiles.count; other++) {
            if (other === index)
                root.tileAt(other).release();
            else
                root.tileAt(other).drop();
        }
    }

    // Another workspace came, or none, so everything makes way for it.
    function letGo(): void {
        waiting.stop();
        unanswered.stop();
        root._asked = true;
        root.heading = -1;
        for (let index = 0; index < root.tiles.count; index++)
            root.tileAt(index)?.release();
        uncover.restart();
    }

    visible: false
    onCurrentChanged: {
        if (root.heading < 0)
            return;
        // A workspace chosen just before this one can still arrive first.
        if (root.current !== root.heading && !root.tileAt(root.current)?.coming)
            root.letGo();
        else if (root.current === root.heading && root.tileAt(root.heading).grown)
            root.settle();
    }

    FrameAnimation {
        id: waiting
        onTriggered: {
            if (root.coverOpacity === 1) {
                root.Window.window?.update();
            } else if (root.cover.isComplete()) {
                root._framesSinceCover = 0;
                root.coverOpacity = 1;
            }
        }
    }

    // Hyprland switches once it has shown the cover. Animations run on a timer of their
    // own, so only the window's frames tell. The first one after the cover is set can be
    // from before, the second has the cover, and the third goes out once Hyprland has
    // drawn the second, however long the graphics card takes. By then the chrome surface
    // has also reached the layer above fullscreen windows.
    Connections {
        target: root.Window.window
        enabled: root.preparing && root.coverOpacity === 1

        function onFrameSwapped(): void {
            root._framesSinceCover++;
            if (root._framesSinceCover === 3)
                root.askOnce();
        }
    }

    // Hyprland did not go there.
    Timer {
        id: unanswered
        interval: 500
        onTriggered: root.letGo()
    }

    NumberAnimation {
        id: uncover
        target: root
        property: "coverOpacity"
        to: 0
        duration: UiMetrics.controlDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: UiMetrics.motionCurve
    }
}
