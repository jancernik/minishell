pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "ControlsLogic.js" as ControlsLogic

// The daemon is optional. Without a fresh status file there are no brightness actions or OSD events.
Singleton {
    id: root

    readonly property string runtimeHome: String(Quickshell.env("XDG_RUNTIME_DIR") ?? "")
    readonly property string statusPath: runtimeHome.startsWith("/") ? runtimeHome + "/minishell/brightness.json" : ""
    readonly property string scriptPath: String(Quickshell.env("HOME") ?? "") + "/.scripts/brightness/brightness.sh"
    // Displays as { id, connector }, replaced only when the set changes, so
    // views built on it are not rebuilt by level updates.
    property var devices: []
    // Connector: measured level, or null while unknown.
    property var levels: ({})
    // Connector: level requested here and not reported back yet.
    property var pending: ({})
    property string instance: ""
    property int sequence: -1
    property double updatedAt: 0
    property double now: Date.now()
    readonly property bool available: devices.length > 0 && updatedAt > 0 && now - updatedAt < 45000
    property var requests: []

    function initialize(): void {
        statusFile.reload();
    }

    // The level to show: one requested here until it is reported, else the
    // measured one, else -1.
    function level(connector: string): int {
        return ControlsLogic.shownLevel(root.levels[connector], root.pending[connector]);
    }

    function clear(): void {
        root.devices = [];
        root.levels = ({});
        root.pending = ({});
    }

    function accept(text: string): void {
        let state;
        try {
            state = JSON.parse(text);
        } catch (error) {
            root.clear();
            return;
        }
        const validIdentity = state && state.version === 1 && typeof state.instance === "string";
        const validDevices = Array.isArray(state.devices) && Number.isSafeInteger(state.sequence);
        if (!validIdentity || !validDevices || !Number.isFinite(state.updatedAt)) {
            root.clear();
            return;
        }
        const previousInstance = root.instance;
        const previousSequence = root.sequence;
        root.instance = state.instance;
        root.sequence = state.sequence;
        root.updatedAt = state.updatedAt;
        root.now = Date.now();
        const reported = state.devices.filter(device => {
            const measured = Number.isInteger(device.value) && device.value >= 0 && device.value <= 100;
            const validValue = device.value === null || measured;
            return typeof device.id === "string" && typeof device.connector === "string" && validValue;
        });
        const displays = reported.map(device => ({
                    id: device.id,
                    connector: device.connector
                }));
        if (!ControlsLogic.sameDisplays(root.devices, displays))
            root.devices = displays;
        const levels = ControlsLogic.levelMap(reported);
        if (JSON.stringify(levels) !== JSON.stringify(root.levels))
            root.levels = levels;
        const pending = ControlsLogic.unreported(root.pending, levels);
        if (Object.keys(pending).length !== Object.keys(root.pending).length)
            root.pending = pending;
        if (!root.available || previousInstance !== state.instance || state.sequence <= previousSequence)
            return;
        const event = state.event;
        if (!event || typeof event.selector !== "string")
            return;
        const matches = device => device.id === event.selector || device.connector === event.selector;
        const selected = reported.find(matches);
        const focused = LiquidRegistry.surfaceFor();
        const focusName = focused ? LiquidRegistry.monitorName(focused) : "";
        const device = selected ?? reported.find(candidate => candidate.connector === focusName);
        const level = device?.value ?? event.value;
        if (!Number.isInteger(level) || level < 0 || level > 100)
            return;
        const target = selected?.connector ?? "";
        OsdService.showLevel({
            key: "brightness:" + (target || "all"),
            label: target ? "Brightness · " + target : "Brightness",
            iconName: "brightness",
            value: level
        }, target);
    }

    function enqueue(args: var): bool {
        if (!root.available)
            return false;
        root.requests = root.requests.concat([args]);
        root.flush();
        return true;
    }

    function adjust(change: string, monitor = "all"): bool {
        const validMonitor = typeof monitor === "string" && /^(all|[a-zA-Z0-9:_.-]+)$/.test(monitor);
        if (!/^[+-]?\d{1,3}$/.test(change) || !validMonitor)
            return false;
        const value = Number(change[0] === "+" || change[0] === "-" ? change.slice(1) : change);
        const known = monitor === "all" || root.devices.some(d => d.id === monitor || d.connector === monitor);
        if (value > 100 || !known)
            return false;
        return root.enqueue(["-m", monitor, change]);
    }

    // Sets a level, replacing any level still queued for the same displays,
    // so a dragged slider keeps at most one pending write per display.
    function set(monitor: string, level: int): bool {
        const known = monitor === "all" || root.devices.some(d => d.id === monitor || d.connector === monitor);
        if (!root.available || !known || !Number.isInteger(level) || level < 0 || level > 100)
            return false;
        const replaced = args => args[0] === "-m" && /^\d+$/.test(args[2]) && (monitor === "all" || args[1] === monitor);
        root.requests = root.requests.filter(args => !replaced(args)).concat([["-m", monitor, String(level)]]);
        const next = Object.assign({}, root.pending);
        for (const device of root.devices) {
            if (monitor === "all" || device.id === monitor || device.connector === monitor)
                next[device.connector] = level;
        }
        root.pending = next;
        pendingExpiry.restart();
        root.flush();
        return true;
    }

    function save(): bool {
        return root.enqueue(["save"]);
    }
    function restore(): bool {
        return root.enqueue(["restore"]);
    }

    function flush(): void {
        if (submitProcess.running || root.requests.length === 0)
            return;
        if (!root.available) {
            root.requests = [];
            return;
        }
        const args = root.requests[0];
        root.requests = root.requests.slice(1);
        submitProcess.command = [root.scriptPath].concat(args);
        submitProcess.running = true;
    }

    FileView {
        id: statusFile
        path: root.statusPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onTextChanged: root.accept(text())
        onLoadFailed: root.clear()
        Component.onCompleted: root.accept(text())
    }

    Timer {
        interval: root.available ? 500 : 2500
        running: root.statusPath !== ""
        repeat: true
        onTriggered: {
            root.now = Date.now();
            statusFile.reload();
        }
    }

    // A level the daemon reports differently, such as one it clamps, stops
    // showing once writes have been quiet for a while.
    Timer {
        id: pendingExpiry
        interval: 3000
        onTriggered: root.pending = ({})
    }

    Process {
        id: submitProcess
    }

    Connections {
        target: submitProcess
        function onExited(exitCode: int): void {
            if (exitCode !== 0)
                root.requests = [];
            Qt.callLater(root.flush);
        }
    }
}
