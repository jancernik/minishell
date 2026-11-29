pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// An icon that crossfades when its name changes in place.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string name: ""
    property real iconSize: 20
    property color color: tokens.foreground
    property bool animateGlyph: UiMetrics.animate
    readonly property bool iconAnimating: transition.running
    property string _shownName: ""
    property string _previousName: ""
    property bool _ready: false

    implicitWidth: iconSize
    implicitHeight: iconSize
    Accessible.ignored: true

    onNameChanged: {
        if (!root._ready || root._shownName === root.name)
            return;
        transition.stop();
        root._previousName = root._shownName;
        root._shownName = root.name;
        if (root.animateGlyph && root.visible) {
            previous.opacity = 1;
            current.opacity = 0;
            transition.start();
        } else {
            previous.opacity = 0;
            current.opacity = 1;
        }
    }
    Component.onCompleted: {
        root._shownName = root.name;
        root._ready = true;
    }

    UiIcon {
        id: previous
        anchors.centerIn: parent
        tokens: root.tokens
        name: root._previousName
        iconSize: root.iconSize
        color: root.color
        opacity: 0
    }
    UiIcon {
        id: current
        anchors.centerIn: parent
        tokens: root.tokens
        name: root._shownName
        iconSize: root.iconSize
        color: root.color
    }
    ParallelAnimation {
        id: transition
        UiNumberMotion {
            target: previous
            property: "opacity"
            to: 0
            duration: 140
        }
        UiNumberMotion {
            target: current
            property: "opacity"
            to: 1
            duration: 140
        }
    }
}
