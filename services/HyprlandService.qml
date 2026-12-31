pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "HyprlandLogic.js" as HyprlandLogic
import "Lists.js" as Lists

Singleton {
    id: root

    readonly property var workspaces: Hyprland.workspaces
    readonly property string focusedMonitorName: Hyprland.focusedMonitor?.name ?? ""
    readonly property int attentionResolveInterval: 50
    readonly property int attentionResolveRetries: 12

    property int attentionSequence: 0
    property var activeWorkspaceIds: ({})
    property var attentionClients: ({})
    property var attentionWorkspaceRevisions: ({})
    property var pendingAttentionClients: ({})
    property var workspaceAcknowledgedSequences: ({})
    // Whether each monitor's top layer is covered, as HyprlandLogic.coverage() gives it.
    property var coveredMonitors: ({})
    // Ids of the workspaces that hold a window.
    property var occupiedWorkspaces: []
    // Names of the monitors that show a workspace without a number.
    property var unnumberedMonitors: []
    // Names of the monitors with a special workspace open.
    property var specialMonitors: []
    // A key that steps to the next output or input was pressed. `press` counts them.
    signal soundKeyPressed(string kind, int press)
    // The modifier of that key was let go.
    signal soundKeyReleased
    // The windows and monitors were read again. `state` is as for HyprlandLogic.coverage().
    signal stateRead(var state)
    readonly property bool coverageKnown: !coverageProbe.busy && !coverageTimer.running

    function workspaceOccupied(workspaceId: int): bool {
        return root.occupiedWorkspaces.includes(workspaceId);
    }

    function monitorFor(screen: ShellScreen): HyprlandMonitor {
        return Hyprland.monitorFor(screen);
    }

    function activeWorkspaceIdFor(screen: ShellScreen): int {
        const monitor = monitorFor(screen);
        return activeWorkspaceIds[monitor?.name] ?? monitor?.activeWorkspace?.id ?? 1;
    }

    function setActiveWorkspace(monitorName: string, workspaceId: int): void {
        if (!monitorName || workspaceId < 1 || activeWorkspaceIds[monitorName] === workspaceId)
            return;

        const nextWorkspaceIds = Object.assign({}, activeWorkspaceIds);
        nextWorkspaceIds[monitorName] = workspaceId;
        activeWorkspaceIds = nextWorkspaceIds;
    }

    function syncFocusedWorkspace(acknowledgeAttention: bool): void {
        const workspaceId = Hyprland.focusedWorkspace?.id ?? -1;
        setActiveWorkspace(Hyprland.focusedMonitor?.name ?? "", workspaceId);

        if (acknowledgeAttention)
            acknowledgeWorkspaceAttention(workspaceId);
    }

    function normalizedAddress(address: string): string {
        return address.trim().toLowerCase().replace(/^0x/, "");
    }

    function toplevelForAddress(address: string): HyprlandToplevel {
        const normalized = normalizedAddress(address);
        return Hyprland.toplevels.values.find(candidate => normalizedAddress(candidate.address) === normalized) ?? null;
    }

    function isWorkspaceActive(workspaceId: int): bool {
        if (workspaceId < 1)
            return false;

        if (Hyprland.focusedWorkspace?.id === workspaceId)
            return true;

        if (Object.keys(activeWorkspaceIds).some(monitorName => activeWorkspaceIds[monitorName] === workspaceId))
            return true;

        const workspace = workspaces.values.find(candidate => candidate.id === workspaceId);
        return (workspace?.active ?? false) || workspace?.monitor?.activeWorkspace?.id === workspaceId;
    }

    function isWorkspaceAttention(workspaceId: int): bool {
        return Object.keys(attentionClients).some(address => attentionClients[address] === workspaceId);
    }

    function attentionRevisionFor(workspaceId: int): int {
        return attentionWorkspaceRevisions[workspaceId] ?? 0;
    }

    function attentionWasAcknowledged(workspaceId: int, sequence: int): bool {
        return (workspaceAcknowledgedSequences[workspaceId] ?? 0) >= sequence;
    }

    function bumpAttentionRevision(workspaceId: int): void {
        if (workspaceId < 1)
            return;

        const nextRevisions = Object.assign({}, attentionWorkspaceRevisions);
        nextRevisions[workspaceId] = (nextRevisions[workspaceId] ?? 0) + 1;
        attentionWorkspaceRevisions = nextRevisions;
    }

    function setClientAttention(address: string, workspaceId: int): void {
        const normalized = normalizedAddress(address);
        if (!normalized || workspaceId < 1)
            return;

        if (isWorkspaceActive(workspaceId)) {
            clearClientAttention(normalized);
            return;
        }

        // Hyprland re-emits urgency for the same client; skip redundant bumps
        // so repeated events don't restart the pulse from the top.
        if (attentionClients[normalized] === workspaceId)
            return;

        const nextClients = Object.assign({}, attentionClients);
        nextClients[normalized] = workspaceId;
        attentionClients = nextClients;
        bumpAttentionRevision(workspaceId);
    }

    function clearClientAttention(address: string): void {
        const normalized = normalizedAddress(address);
        if (!normalized || attentionClients[normalized] === undefined)
            return;

        const nextClients = Object.assign({}, attentionClients);
        delete nextClients[normalized];
        attentionClients = nextClients;
    }

    function acknowledgeWorkspaceAttention(workspaceId: int): void {
        if (workspaceId < 1)
            return;

        const nextAcknowledged = Object.assign({}, workspaceAcknowledgedSequences);
        nextAcknowledged[workspaceId] = attentionSequence;
        workspaceAcknowledgedSequences = nextAcknowledged;

        if (!isWorkspaceAttention(workspaceId))
            return;

        const nextClients = {};
        Object.keys(attentionClients).forEach(address => {
            if (attentionClients[address] !== workspaceId)
                nextClients[address] = attentionClients[address];
        });
        attentionClients = nextClients;
    }

    function moveClientAttention(address: string, workspaceId: int): void {
        const normalized = normalizedAddress(address);
        if (!normalized)
            return;

        if (workspaceId < 1 || isWorkspaceActive(workspaceId)) {
            clearPendingAttention(normalized);
            clearClientAttention(normalized);
            return;
        }

        const pending = pendingAttentionClients[normalized];
        if (pending !== undefined) {
            clearPendingAttention(normalized);
            if (!attentionWasAcknowledged(workspaceId, pending.sequence))
                setClientAttention(normalized, workspaceId);
            return;
        }

        if (attentionClients[normalized] === undefined || attentionClients[normalized] === workspaceId)
            return;

        setClientAttention(normalized, workspaceId);
    }

    function resolveAttention(address: string, sequence: int): bool {
        const toplevel = toplevelForAddress(address);
        const workspaceId = toplevel?.workspace?.id ?? -1;

        if (workspaceId < 1)
            return false;

        if (toplevel.activated || isWorkspaceActive(workspaceId) || attentionWasAcknowledged(workspaceId, sequence)) {
            clearClientAttention(address);
            return true;
        }

        setClientAttention(address, workspaceId);
        return true;
    }

    function queueAttention(address: string): void {
        const normalized = normalizedAddress(address);
        const tracked = pendingAttentionClients[normalized] !== undefined || attentionClients[normalized] !== undefined;
        if (!normalized || tracked)
            return;

        const sequence = ++attentionSequence;
        if (resolveAttention(normalized, sequence)) {
            clearPendingAttention(normalized);
            return;
        }

        const nextPending = Object.assign({}, pendingAttentionClients);
        nextPending[normalized] = {
            attempt: 0,
            sequence: sequence
        };
        pendingAttentionClients = nextPending;
        Hyprland.refreshToplevels();
        attentionRetryTimer.restart();
    }

    function clearPendingAttention(address: string): void {
        const normalized = normalizedAddress(address);
        if (!normalized || pendingAttentionClients[normalized] === undefined)
            return;

        const nextPending = Object.assign({}, pendingAttentionClients);
        delete nextPending[normalized];
        pendingAttentionClients = nextPending;
    }

    function resolvePendingAttention(): void {
        const nextPending = {};
        let shouldRetry = false;

        Object.keys(pendingAttentionClients).forEach(address => {
            const pending = pendingAttentionClients[address];
            if (resolveAttention(address, pending.sequence))
                return;

            const attempt = pending.attempt + 1;
            if (attempt < attentionResolveRetries) {
                nextPending[address] = {
                    attempt: attempt,
                    sequence: pending.sequence
                };
                shouldRetry = true;
            }
        });

        pendingAttentionClients = nextPending;

        if (shouldRetry)
            attentionRetryTimer.restart();
    }

    function monitorCovered(monitorName: string): bool {
        return root.coveredMonitors[monitorName] === true;
    }

    function refreshCoverage(): void {
        coverageTimer.restart();
    }

    // An unreadable answer keeps the last coverage.
    function updateCoverage(text: string): void {
        let state = null;
        let covered = null;
        let occupied = [];
        let unnumbered = [];
        let special = [];
        try {
            state = JSON.parse(text);
            covered = HyprlandLogic.coverage(state);
            occupied = HyprlandLogic.occupied(state);
            unnumbered = HyprlandLogic.unnumberedMonitors(state);
            special = HyprlandLogic.specialMonitors(state);
        } catch (error) {
            return;
        }
        if (covered === null)
            return;
        if (!Lists.same(root.occupiedWorkspaces, occupied))
            root.occupiedWorkspaces = occupied;
        if (!Lists.same(root.unnumberedMonitors, unnumbered))
            root.unnumberedMonitors = unnumbered;
        if (!Lists.same(root.specialMonitors, special))
            root.specialMonitors = special;
        const names = new Set(Object.keys(covered).concat(Object.keys(root.coveredMonitors)));
        if ([...names].some(name => covered[name] !== root.coveredMonitors[name]))
            root.coveredMonitors = covered;
        root.stateRead(state);
    }

    function focusWorkspace(workspaceId: int): void {
        if (workspaceId === Hyprland.focusedWorkspace?.id)
            acknowledgeWorkspaceAttention(workspaceId);

        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${workspaceId} })`);
    }

    // Tells the binding of a sound key that the press was handled. An unanswered
    // press switches the device without the shell.
    function answerSoundKey(press: int): void {
        Quickshell.execDetached(["hyprctl", "eval", `MinishellSoundKey = ${press}`]);
    }

    // Urgency can arrive before Hyprland assigns the toplevel to a workspace.
    Timer {
        id: attentionRetryTimer
        interval: root.attentionResolveInterval
        repeat: false
        onTriggered: root.resolvePendingAttention()
    }

    // Bursts of events share one probe.
    Timer {
        id: coverageTimer
        interval: 20
        onTriggered: coverageProbe.request()
    }

    ProbeProcess {
        id: coverageProbe

        command: ["sh", "-c", "printf '{\"clients\":%s,\"monitors\":%s}' \"$(hyprctl -j clients)\" \"$(hyprctl -j monitors)\""]
        stdout: StdioCollector {
            onStreamFinished: root.updateCoverage(text)
        }
    }

    readonly property var coverageEvents: ["fullscreen", "openwindow", "closewindow", "movewindowv2", "workspacev2", "activespecial", "activespecialv2", "focusedmonv2", "monitoraddedv2", "monitorremovedv2", "configreloaded"]

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (root.coverageEvents.includes(event.name))
                root.refreshCoverage();

            if (event.name === "workspacev2") {
                const parts = event.parse(2);
                const workspaceId = Number(parts[0]);
                const workspace = root.workspaces.values.find(candidate => candidate.id === workspaceId);
                const monitorName = workspace?.monitor?.name ?? Hyprland.focusedMonitor?.name ?? "";
                root.setActiveWorkspace(monitorName, workspaceId);
                root.acknowledgeWorkspaceAttention(workspaceId);
                return;
            }

            if (event.name === "custom") {
                const sound = HyprlandLogic.soundKey(event.data);
                if (sound?.kind === "done")
                    root.soundKeyReleased();
                else if (sound)
                    root.soundKeyPressed(sound.kind, sound.press);
                return;
            }

            if (event.name === "urgent") {
                root.queueAttention(event.data);
                return;
            }

            if (event.name === "closewindow") {
                root.clearPendingAttention(event.data);
                root.clearClientAttention(event.data);
                return;
            }

            if (event.name === "movewindowv2") {
                const parts = event.parse(3);
                root.moveClientAttention(parts[0], Number(parts[1]));
            }
        }

        function onFocusedWorkspaceChanged(): void {
            root.syncFocusedWorkspace(true);
        }

        function onFocusedMonitorChanged(): void {
            root.syncFocusedWorkspace(true);
        }

        function onActiveToplevelChanged(): void {
            root.clearClientAttention(Hyprland.activeToplevel?.address ?? "");
        }
    }

    Component.onCompleted: {
        Hyprland.refreshMonitors();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshToplevels();
        root.refreshCoverage();
        Qt.callLater(() => root.syncFocusedWorkspace(false));
    }
}
