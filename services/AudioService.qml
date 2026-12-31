pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Optional PipeWire client. The native backend loads only after pw-cli
// answers, so a missing server keeps every action a safe no-op.
Singleton {
    id: root

    readonly property var backend: backendLoader.item ?? null
    readonly property var sinkNode: backend?.sink ?? null
    readonly property var sourceNode: backend?.source ?? null
    readonly property bool available: backend?.available ?? false
    readonly property var outputs: backend?.sinks ?? []
    readonly property var inputs: backend?.sources ?? []
    // Devices asked for whose change is not confirmed yet, or null.
    readonly property var pendingOutput: backend?.pendingSink ?? null
    readonly property var pendingInput: backend?.pendingSource ?? null
    // Playback groups, one per application, as { label, nodes }.
    readonly property var streams: backend?.streams ?? []
    property bool initialized: false

    function initialize(): void {
        root.initialized = true;
        if (!backendLoader.active && !probe.running)
            probe.running = true;
    }

    function list(kind: string): string {
        return backend ? backend.list(kind) : "[]";
    }

    // `quietly` leaves out the message once the change is confirmed.
    function choose(kind: string, name: string, quietly = false): bool {
        return backend ? backend.choose(kind, name, quietly) : false;
    }

    function cycle(kind: string): bool {
        return backend ? backend.cycle(kind) : false;
    }

    function adjust(kind: string, delta: int): bool {
        return backend ? backend.adjust(kind, delta) : false;
    }

    function showLimit(kind: string): bool {
        return backend ? backend.showLimit(kind) : false;
    }

    function toggleMute(kind: string): bool {
        return backend ? backend.toggleMute(kind) : false;
    }

    function setVolume(kind: string, volume: real): bool {
        return backend ? backend.setVolume(kind, volume) : false;
    }

    function setStreamVolume(label: string, volume: real): bool {
        return backend ? backend.setStreamVolume(label, volume) : false;
    }

    function toggleStreamMute(label: string): bool {
        return backend ? backend.toggleStreamMute(label) : false;
    }

    Connections {
        target: root.backend
        function onCommandRequested(command: var): void {
            Quickshell.execDetached(command);
        }
    }

    Loader {
        id: backendLoader
        active: false
        source: Quickshell.shellDir + "/services/PipewireAudioBackend.qml"
        onStatusChanged: {
            if (status === Loader.Error)
                active = false;
        }
    }

    Process {
        id: probe
        command: ["sh", "-c", "command -v pw-cli >/dev/null 2>&1 && pw-cli info 0 >/dev/null 2>&1"]
    }

    Connections {
        target: probe
        function onExited(exitCode: int): void {
            if (exitCode === 0)
                backendLoader.active = true;
        }
    }

    Timer {
        id: probeTimer
        interval: 2500
        running: root.initialized && !backendLoader.active
        repeat: true
        onTriggered: {
            if (!backendLoader.active && !probe.running)
                probe.running = true;
        }
    }
}
