import QtQuick

// The second click a destructive action asks for. `ask(key)` arms the action
// named `key` and returns false; the next `ask` for it returns true, and the
// caller clears the question once its button is out of view. A second click
// that belongs to a double click does not count. The question waits
// while `held` is set, for the pointer or the keyboard focus on its button,
// and is dropped `timeout` milliseconds after that.
QtObject {
    id: root

    // The action waiting for its second click, or "".
    property string pending: ""
    property bool held: false
    property int timeout: 4000
    readonly property int doubleClickGuard: 500

    function ask(key: string): bool {
        if (root.pending !== key) {
            root.pending = key;
            guard.restart();
            return false;
        }
        return !guard.running;
    }

    function clear(): void {
        guard.stop();
        root.pending = "";
    }

    readonly property Timer guard: Timer {
        interval: root.doubleClickGuard
    }
    readonly property Timer expiry: Timer {
        interval: root.timeout
        running: root.pending !== "" && !root.held
        onTriggered: root.clear()
    }
}
