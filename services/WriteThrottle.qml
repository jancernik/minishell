import QtQuick

// Coalesces rapid writes, such as volume while a slider is dragged. A write
// runs at once when the throttle is idle; writes within the next `interval`
// keep only the latest one per key, which runs when the interval ends. The
// server then sees at most one write per key per interval, never a backlog.
QtObject {
    id: root

    property int interval: 16
    property var pending: ({})

    function run(key: string, write: var): void {
        if (!timer.running) {
            write();
            timer.restart();
            return;
        }
        root.pending[key] = write;
    }

    function flush(): void {
        const writes = root.pending;
        root.pending = {};
        const keys = Object.keys(writes);
        for (const key of keys)
            writes[key]();
        if (keys.length > 0)
            timer.restart();
    }

    readonly property Timer timer: Timer {
        interval: root.interval
        onTriggered: root.flush()
    }
}
