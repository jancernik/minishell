pragma Singleton

import QtQuick

// Stand-in for services/AudioService.qml with made-up devices. A choice is confirmed
// at once unless `confirms` is off.
QtObject {
    id: root

    property bool available: true
    property bool confirms: true
    property var outputs: []
    property var inputs: []
    property var sinkNode: null
    property var sourceNode: null
    property var pendingOutput: null
    property var pendingInput: null
    // What was asked for, as strings.
    property var calls: []

    function device(name: string, volume: real, muted = false): var {
        return {
            name,
            description: name,
            ready: true,
            properties: {},
            audio: {
                volume,
                muted
            }
        };
    }

    function reset(outputs: var, inputs: var): void {
        root.available = true;
        root.confirms = true;
        root.pendingOutput = null;
        root.pendingInput = null;
        root.outputs = outputs;
        root.inputs = inputs;
        root.sinkNode = outputs[0] ?? null;
        root.sourceNode = inputs[0] ?? null;
        root.calls = [];
    }

    function log(call: string): bool {
        root.calls = root.calls.concat([call]);
        return true;
    }

    function choose(kind: string, name: string, quietly = false): bool {
        const node = (kind === "output" ? root.outputs : root.inputs).find(device => device.name === name) ?? null;
        if (kind === "output") {
            root.pendingOutput = root.confirms ? null : node;
            root.sinkNode = root.confirms ? node : root.sinkNode;
        } else {
            root.pendingInput = root.confirms ? null : node;
            root.sourceNode = root.confirms ? node : root.sourceNode;
        }
        return root.log(`choose ${kind} ${name}${quietly ? " quietly" : ""}`);
    }

    function cycle(kind: string): bool {
        return root.log(`cycle ${kind}`);
    }

    function adjust(kind: string, delta: int): bool {
        return root.log(`adjust ${kind} ${delta}`);
    }

    function setVolume(kind: string, volume: real): bool {
        return root.log(`set ${kind} ${volume}`);
    }

    function toggleMute(kind: string): bool {
        return root.log(`mute ${kind}`);
    }
}
