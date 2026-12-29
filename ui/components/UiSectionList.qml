pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import "ListSync.js" as ListSync

// Rows and section titles that animate as `entries` change. Entries are
// objects with a unique `key`; their fields become model roles. Rows fade in
// and out, the rest slide into place, and a row that changes place glides
// there above the rows it passes. Delegates declare `property real reveal: 1`
// and multiply it into their opacity, and set `z: list.stacking(key, reveal)`.
ListView {
    id: root

    property var entries: []
    // Keys of the rows that just changed place.
    property var movingKeys: []

    function gliding(key: string): bool {
        return root.movingKeys.includes(key);
    }

    // Fading rows sit under the rest, so a row sliding away uncovers a newcomer.
    function stacking(key: string, reveal: real): real {
        return root.gliding(key) ? 2 : reveal < 1 ? 0 : 1;
    }

    function sync(): void {
        const keys = new Set(root.entries.map(entry => entry.key));
        let removing = false;
        for (let index = 0; index < rows.count && !removing; ++index)
            removing = !keys.has(rows.get(index).key);
        if (removing && UiMetrics.animate) {
            root.heldHeight = root.height;
            release.restart();
        }
        const moved = ListSync.sync(rows, root.entries);
        if (moved.length > 0)
            root.movingKeys = moved;
        // A list in a closed drawer gets no frame to lay out in.
        root.forceLayout();
        settle.restart();
    }

    // Entries can change several times in a row, and a second change to the
    // model before the view has laid out the first leaves it with wrong rows.
    onEntriesChanged: Qt.callLater(root.sync)
    Component.onCompleted: root.sync()

    // A view that shrinks drops its fading rows at once, so the height holds
    // while rows fade out; the implicit height follows the rows.
    property real heldHeight: 0

    implicitHeight: contentHeight
    height: Math.max(contentHeight, heldHeight)
    interactive: false
    keyNavigationEnabled: false
    // A current row takes the focus from a field in another row when rows change.
    currentIndex: -1
    spacing: UiMetrics.rowGap
    model: ListModel {
        id: rows
    }

    // A newcomer waits for the rows it pushes to clear its place, since
    // fills are translucent.
    add: Transition {
        enabled: UiMetrics.animate

        SequentialAnimation {
            PropertyAction {
                property: "reveal"
                value: 0
            }
            PauseAnimation {
                duration: UiMetrics.layoutDuration / 2
            }
            UiNumberMotion {
                property: "reveal"
                to: 1
            }
        }
    }
    // Fades out quickly, so the rows sliding over it pass a faint row.
    remove: Transition {
        enabled: UiMetrics.animate

        UiNumberMotion {
            property: "reveal"
            to: 0
            duration: UiMetrics.controlDuration / 2
        }
    }
    // A row runs one transition at a time, so a slide that starts during a
    // fade-in replaces it; the slide finishes the fade.
    displaced: Transition {
        enabled: UiMetrics.animate

        UiNumberMotion {
            property: "y"
            duration: UiMetrics.layoutDuration
        }
        UiNumberMotion {
            property: "reveal"
            to: 1
        }
    }
    move: Transition {
        enabled: UiMetrics.animate

        UiNumberMotion {
            property: "y"
            duration: UiMetrics.layoutDuration
        }
        UiNumberMotion {
            property: "reveal"
            to: 1
        }
    }

    Timer {
        id: release
        interval: UiMetrics.controlDuration / 2 + 20
        onTriggered: root.heldHeight = 0
    }

    // Rows that resize while sliding end at places measured before; a fresh
    // layout once the slides end puts them right.
    Timer {
        id: settle
        interval: UiMetrics.layoutDuration + 20
        onTriggered: {
            root.movingKeys = [];
            root.forceLayout();
        }
    }
}
