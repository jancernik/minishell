import QtQuick
import Quickshell.Services.Pipewire
import qs.services
import "AudioLogic.js" as AudioLogic
import "Lists.js" as Lists

// Native PipeWire state. Loaded only after the server answers a probe.
Item {
    id: root
    visible: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool available: Pipewire.ready && !!(sink?.audio || source?.audio)
    property var sinks: []
    property var sources: []
    // Application playback, grouped per application. A binding, so groups
    // follow the names that arrive once the streams are tracked.
    readonly property var streamNodes: {
        const playback = node => node?.isStream && node.isSink;
        return Pipewire.ready ? Pipewire.nodes.values.filter(playback) : [];
    }
    readonly property var groupedStreams: AudioLogic.streamGroups(root.streamNodes)
    // Replaced only when the groups change, so rows are not rebuilt mid-drag.
    property var streams: []
    property string lastSink: ""
    property string lastSource: ""
    property var pendingSink: null
    property var pendingSource: null
    // A device was just chosen quietly, so changes show no message.
    property bool quietSink: false
    property bool quietSource: false
    property var levelSink: null
    property var levelSource: null
    property real sinkVolume: NaN
    property real sourceVolume: NaN
    property bool sinkMuted: false
    property bool sourceMuted: false
    property bool sinkLevelReady: false
    property bool sourceLevelReady: false
    property int sinkCheckAttempts: 0
    property int sourceCheckAttempts: 0

    function refreshNodes(): void {
        const nodes = Pipewire.nodes.values;
        const sinks = AudioLogic.devices(nodes, true);
        const sources = AudioLogic.devices(nodes, false);
        if (!Lists.same(root.sinks, sinks))
            root.sinks = sinks;
        if (!Lists.same(root.sources, sources))
            root.sources = sources;
    }

    function initialize(): void {
        root.refreshNodes();
        root.defaultChanged("output");
        root.defaultChanged("input");
    }

    function defaultChanged(kind: string): void {
        const output = kind === "output";
        if (output) {
            root.sinkLevelReady = false;
            root.levelSink = null;
            sinkBaseline.stop();
            sinkCheck.stop();
            root.sinkCheckAttempts = 0;
            if (root.sink?.name === root.pendingSink?.name)
                root.pendingSink = null;
        } else {
            root.sourceLevelReady = false;
            root.levelSource = null;
            sourceBaseline.stop();
            sourceCheck.stop();
            root.sourceCheckAttempts = 0;
            if (root.source?.name === root.pendingSource?.name)
                root.pendingSource = null;
        }
        root.confirmDefault(kind);
    }

    function confirmDefault(kind: string): void {
        if (!Pipewire.ready)
            return;
        const output = kind === "output";
        const node = output ? root.sink : root.source;
        if (!node)
            return;
        // A replacement default can precede a usable node in the registry.
        if (!node.audio || !node.name) {
            if (output && root.sinkCheckAttempts < 20 && !sinkCheck.running) {
                root.sinkCheckAttempts++;
                sinkCheck.start();
            } else if (!output && root.sourceCheckAttempts < 20 && !sourceCheck.running) {
                root.sourceCheckAttempts++;
                sourceCheck.start();
            }
            return;
        }
        const previous = output ? root.lastSink : root.lastSource;
        if (output) {
            sinkCheck.stop();
            root.lastSink = node.name;
            if (node.ready && !root.sinkLevelReady && !sinkBaseline.running)
                sinkBaseline.start();
        } else {
            sourceCheck.stop();
            root.lastSource = node.name;
            if (node.ready && !root.sourceLevelReady && !sourceBaseline.running)
                sourceBaseline.start();
        }
        const quiet = output ? root.quietSink : root.quietSource;
        if (previous && previous !== node.name && !quiet) {
            const devices = output ? root.sinks : root.sources;
            OsdService.showMessage({
                key: AudioLogic.osdKey(output ? "output" : "input"),
                cycleGroup: output ? "audio-output" : "audio-input",
                text: AudioLogic.label(node, devices, root.sinks.concat(root.sources)),
                iconName: output ? "speaker" : "mic"
            });
        }
    }

    function captureLevel(kind: string): void {
        const output = kind === "output";
        const node = output ? root.sink : root.source;
        if (!Pipewire.ready || !node?.ready || !node.audio || !Number.isFinite(node.audio.volume))
            return;
        if (output) {
            root.levelSink = node;
            root.sinkVolume = node.audio.volume;
            root.sinkMuted = node.audio.muted;
            root.sinkLevelReady = true;
        } else {
            root.levelSource = node;
            root.sourceVolume = node.audio.volume;
            root.sourceMuted = node.audio.muted;
            root.sourceLevelReady = true;
        }
    }

    function levelChanged(kind: string): void {
        const output = kind === "output";
        const node = output ? root.sink : root.source;
        const ready = output ? root.sinkLevelReady : root.sourceLevelReady;
        const tracked = output ? root.levelSink : root.levelSource;
        if (!Pipewire.ready || !ready || node !== tracked || !node?.ready || !node.audio)
            return;
        const volume = node.audio.volume;
        const muted = node.audio.muted;
        if (!Number.isFinite(volume) || volume < 0)
            return;
        const previousVolume = output ? root.sinkVolume : root.sourceVolume;
        const previousMute = output ? root.sinkMuted : root.sourceMuted;
        if (Math.abs(volume - previousVolume) < 0.001 && muted === previousMute)
            return;
        if (output) {
            root.sinkVolume = volume;
            root.sinkMuted = muted;
        } else {
            root.sourceVolume = volume;
            root.sourceMuted = muted;
        }
        root.showLevel(kind);
    }

    function showLevel(kind: string): void {
        const output = kind === "output";
        const audio = (output ? root.sink : root.source).audio;
        const muted = audio.muted;
        const percent = AudioLogic.percent(audio.volume);
        OsdService.showLevel({
            key: AudioLogic.osdKey(output ? "volume" : "microphone"),
            label: output ? "Volume" : "Microphone",
            iconName: AudioLogic.iconName(!output, muted, percent),
            value: muted ? 0 : percent,
            valueText: String(percent),
            audioSource: !output,
            muted,
            storedValue: percent
        });
    }

    // Shows a level that is at its limit. A key press that cannot change it
    // reports no change, so its binding asks for this.
    function showLimit(kind: string): bool {
        const node = kind === "output" ? root.sink : root.source;
        const volume = node?.audio?.volume;
        const validKind = kind === "output" || kind === "input";
        if (!Pipewire.ready || !validKind || !node?.ready || !Number.isFinite(volume))
            return false;
        const percent = AudioLogic.percent(volume);
        if (percent > 0 && percent < 100)
            return false;
        root.showLevel(kind);
        return true;
    }

    function list(kind: string): string {
        if (!Pipewire.ready || (kind !== "output" && kind !== "input"))
            return "[]";
        const output = kind === "output";
        const nodes = output ? root.sinks : root.sources;
        const current = output ? root.sink : root.source;
        return JSON.stringify(nodes.map(node => ({
                    name: node.name,
                    label: AudioLogic.label(node, nodes, root.sinks.concat(root.sources)),
                    current: node === current
                })));
    }

    function choose(kind: string, name: string, quietly = false): bool {
        if (!Pipewire.ready || (kind !== "output" && kind !== "input") || typeof name !== "string" || !name)
            return false;
        const output = kind === "output";
        const nodes = output ? root.sinks : root.sources;
        const node = nodes.find(candidate => candidate.name === name);
        if (!node?.audio)
            return false;
        if (output) {
            Pipewire.preferredDefaultAudioSink = node;
            root.pendingSink = node;
            root.quietSink = quietly;
            sinkPendingTimeout.restart();
        } else {
            Pipewire.preferredDefaultAudioSource = node;
            root.pendingSource = node;
            root.quietSource = quietly;
            sourcePendingTimeout.restart();
        }
        return true;
    }

    function cycle(kind: string): bool {
        if (!Pipewire.ready || (kind !== "output" && kind !== "input"))
            return false;
        const output = kind === "output";
        const nodes = output ? root.sinks : root.sources;
        const current = output ? root.pendingSink ?? root.sink : root.pendingSource ?? root.source;
        const next = AudioLogic.next(nodes, current);
        return next !== null && root.choose(kind, next.name);
    }

    // A Bluetooth microphone's level is set through WirePlumber (see
    // AudioLogic.wirePlumberTarget); AudioService runs the command.
    signal commandRequested(var command)

    function wirePlumberTargetFor(node: var): var {
        return AudioLogic.wirePlumberTarget(node, Pipewire.nodes.values);
    }

    function applyVolume(node: var, volume: real): void {
        const target = root.wirePlumberTargetFor(node);
        if (target) {
            root.commandRequested(["wpctl", "set-volume", String(target.id), volume.toFixed(3)]);
            return;
        }
        if (node.ready && node.audio && Math.abs(node.audio.volume - volume) > 0.0005)
            node.audio.volume = volume;
    }

    function applyMute(node: var, muted: bool): void {
        const target = root.wirePlumberTargetFor(node);
        if (target) {
            root.commandRequested(["wpctl", "set-mute", String(target.id), muted ? "1" : "0"]);
            return;
        }
        if (node.ready && node.audio)
            node.audio.muted = muted;
    }

    function adjust(kind: string, delta: int): bool {
        const node = kind === "output" ? root.sink : root.source;
        const levelReady = kind === "output" ? root.sinkLevelReady : root.sourceLevelReady;
        const validKind = kind === "output" || kind === "input";
        const validDelta = Number.isInteger(delta) && Math.abs(delta) <= 100;
        if (!Pipewire.ready || !validKind || !validDelta || !levelReady || !node?.audio)
            return false;
        const volume = node.audio.volume;
        if (!Number.isFinite(volume))
            return false;
        if (node.audio.muted)
            root.applyMute(node, false);
        root.applyVolume(node, Math.max(0, Math.min(1, volume + delta / 100)));
        return true;
    }

    // Setting a level unmutes, as moving a muted slider does elsewhere.
    function setVolume(kind: string, volume: real): bool {
        const node = kind === "output" ? root.sink : root.source;
        const levelReady = kind === "output" ? root.sinkLevelReady : root.sourceLevelReady;
        const validKind = kind === "output" || kind === "input";
        if (!Pipewire.ready || !validKind || !levelReady || !node?.audio || !Number.isFinite(volume))
            return false;
        const level = Math.max(0, Math.min(1, volume));
        const throttle = root.wirePlumberTargetFor(node) ? commandWrites : writes;
        throttle.run(kind, () => {
            if (node.audio?.muted)
                root.applyMute(node, false);
            root.applyVolume(node, level);
        });
        return true;
    }

    function setStreamVolume(label: string, volume: real): bool {
        const group = root.streams.find(candidate => candidate.label === label);
        if (!Pipewire.ready || !group || !Number.isFinite(volume))
            return false;
        const level = Math.max(0, Math.min(1, volume));
        writes.run("stream:" + label, () => {
            for (const node of group.nodes) {
                if (node.ready && node.audio?.muted)
                    node.audio.muted = false;
                root.applyVolume(node, level);
            }
        });
        return true;
    }

    function toggleStreamMute(label: string): bool {
        const group = root.streams.find(candidate => candidate.label === label);
        if (!Pipewire.ready || !group)
            return false;
        const muted = !AudioLogic.groupMuted(group);
        for (const node of group.nodes) {
            if (node.ready && node.audio)
                node.audio.muted = muted;
        }
        return true;
    }

    function toggleMute(kind: string): bool {
        const node = kind === "output" ? root.sink : root.source;
        const levelReady = kind === "output" ? root.sinkLevelReady : root.sourceLevelReady;
        if (!Pipewire.ready || (kind !== "output" && kind !== "input") || !levelReady || !node?.audio)
            return false;
        root.applyMute(node, !node.audio.muted);
        return true;
    }

    onGroupedStreamsChanged: {
        if (!AudioLogic.sameGroups(root.streams, root.groupedStreams))
            root.streams = root.groupedStreams;
    }
    onSinkChanged: root.defaultChanged("output")
    onSourceChanged: root.defaultChanged("input")

    Component.onCompleted: {
        root.streams = root.groupedStreams;
        root.initialize();
    }

    WriteThrottle {
        id: writes
    }

    // Each command starts a process, so they come at most every 50 ms.
    WriteThrottle {
        id: commandWrites
        interval: 50
    }

    PwObjectTracker {
        objects: [root.sink, root.source].filter(node => node !== null).concat(root.streamNodes)
    }

    Connections {
        target: Pipewire
        function onReadyChanged(): void {
            if (!Pipewire.ready) {
                root.sinkLevelReady = false;
                root.sourceLevelReady = false;
                root.levelSink = null;
                root.levelSource = null;
                sinkBaseline.stop();
                sourceBaseline.stop();
                sinkCheck.stop();
                sourceCheck.stop();
                return;
            }
            root.refreshNodes();
            root.defaultChanged("output");
            root.defaultChanged("input");
        }
    }

    Connections {
        target: Pipewire.nodes
        function onValuesChanged(): void {
            root.refreshNodes();
            root.confirmDefault("output");
            root.confirmDefault("input");
        }
    }

    Connections {
        target: root.sink ?? null
        function onReadyChanged(): void {
            root.sinkLevelReady = false;
            root.levelSink = null;
            sinkBaseline.stop();
            if (Pipewire.ready && root.sink?.ready)
                sinkBaseline.start();
        }
    }

    Connections {
        target: root.source ?? null
        function onReadyChanged(): void {
            root.sourceLevelReady = false;
            root.levelSource = null;
            sourceBaseline.stop();
            if (Pipewire.ready && root.source?.ready)
                sourceBaseline.start();
        }
    }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged(): void {
            root.levelChanged("output");
        }
        function onMutedChanged(): void {
            root.levelChanged("output");
        }
    }

    Connections {
        target: root.source?.audio ?? null
        function onVolumeChanged(): void {
            root.levelChanged("input");
        }
        function onMutedChanged(): void {
            root.levelChanged("input");
        }
    }

    Timer {
        id: sinkCheck
        interval: 100
        onTriggered: root.confirmDefault("output")
    }

    Timer {
        id: sourceCheck
        interval: 100
        onTriggered: root.confirmDefault("input")
    }

    Timer {
        id: sinkBaseline
        interval: 300
        onTriggered: root.captureLevel("output")
    }

    Timer {
        id: sourceBaseline
        interval: 300
        onTriggered: root.captureLevel("input")
    }

    Timer {
        id: sinkPendingTimeout
        interval: 1200
        onTriggered: {
            root.pendingSink = null;
            root.quietSink = false;
        }
    }

    Timer {
        id: sourcePendingTimeout
        interval: 1200
        onTriggered: {
            root.pendingSource = null;
            root.quietSource = false;
        }
    }
}
