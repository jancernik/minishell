import QtQuick

// Keeps at most one item current, such as one revealed percentage or one
// expanded row. Entering another item takes over in the same frame, so the
// outgoing and incoming transitions run together. With `hold` set, leaving
// releases the item only after that many milliseconds.
QtObject {
    id: root

    property var current: null
    property int hold: 0

    function enter(item: var): void {
        timer.stop();
        root.current = item;
    }

    function leave(item: var): void {
        if (root.current !== item)
            return;
        if (root.hold > 0)
            timer.restart();
        else
            root.current = null;
    }

    function select(item: var): void {
        root.enter(item);
    }

    function clear(): void {
        timer.stop();
        root.current = null;
    }

    readonly property Timer timer: Timer {
        interval: Math.max(1, root.hold)
        onTriggered: root.current = null
    }
}
