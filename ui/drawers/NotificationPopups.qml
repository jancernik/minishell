pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.ui.components

// The popup stack, as a pane of the drawer that shows it. It keeps the last
// `entries` once they are gone, so the last card leaves with its drawer, until
// `forget()`. The drawer opens while `ready`.
LiquidDrawerPane {
    id: root

    required property var entries
    property real now: Date.now()
    property var _shown: []
    // Cards finish their layout a frame after they are added; a closed
    // drawer waits for it, so it opens at their final height.
    property bool _laidOut: false
    readonly property bool ready: root.entries.length > 0 && root._laidOut

    function forget(): void {
        root._laidOut = false;
        if (root.entries.length === 0)
            root._shown = [];
    }

    // The list lays out at once, so an opening drawer measures its cards.
    function sync(): void {
        if (root.entries.length === 0)
            return;
        root._shown = root.entries.slice();
        if (!root._laidOut && !layoutFrame.running)
            layoutFrame.start();
    }

    onEntriesChanged: root.sync()
    Component.onCompleted: root.sync()

    paneId: "popups"
    implicitWidth: 400
    implicitHeight: list.implicitHeight + 22

    Timer {
        id: layoutFrame
        interval: 20
        onTriggered: root._laidOut = true
    }

    UiSectionList {
        id: list

        x: 12
        y: 10
        width: parent.width - 24
        entries: root._shown.map(entry => ({
                    key: entry.key
                }))

        delegate: NotificationCard {
            property real reveal: 1

            current: root._shown.find(candidate => candidate.key === key) ?? null
            now: root.now
            width: list.width
            z: list.stacking(key, reveal)
            opacity: reveal
        }
    }
}
