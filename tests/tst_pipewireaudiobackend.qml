import QtQuick
import QtTest
import Quickshell.Services.Pipewire
import qs.services
import "../services" as Services

TestCase {
    id: testCase
    name: "PipewireAudioBackend"
    when: windowShown

    Window {
        visible: true
        width: 200
        height: 100

        Item {
            id: scene
            anchors.fill: parent
        }
    }

    Component {
        id: backendComponent
        Services.PipewireAudioBackend {}
    }

    Component {
        id: nodeComponent
        QtObject {
            property string name: ""
            property string description: ""
            property bool isSink: false
            property bool isStream: false
            property bool ready: true
            property var audio: null
            property var properties: ({})
        }
    }

    Component {
        id: signalSpyComponent
        SignalSpy {}
    }

    Component {
        id: audioComponent
        QtObject {
            property real volume: 0.5
            property bool muted: false
        }
    }

    function node(name, output, withAudio = true) {
        const result = createTemporaryObject(nodeComponent, testCase, {
            name,
            description: name,
            isSink: output
        });
        verify(result !== null);
        if (withAudio)
            result.audio = createTemporaryObject(audioComponent, testCase);
        return result;
    }

    // How many times the level, or the devices, of any direction were shown.
    function shown(part) {
        return OsdService.soundRequests.filter(request => request.endsWith(part)).length;
    }

    function init() {
        Pipewire.ready = false;
        Pipewire.defaultAudioSink = null;
        Pipewire.defaultAudioSource = null;
        Pipewire.nodes.values = [];
        OsdService.reset();
    }

    function test_volumeSyncDuringSlowOutputBindingIsSilent() {
        const oldDevice = node("Bluetooth headphones", true);
        const fallback = node("FiiO BTR15", true);
        fallback.ready = false;
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSink = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        tryVerify(() => backend.sinkLevelReady, 1000);

        Pipewire.defaultAudioSink = fallback;
        fallback.audio.volume = 0.8;
        wait(350);
        fallback.audio.volume = 0.35;
        compare(shown("level"), 0);
        fallback.ready = true;
        tryVerify(() => backend.sinkLevelReady, 1000);
        compare(shown("level"), 0);
        fallback.audio.volume = 0.4;
        compare(shown("level"), 1);
        compare(shown("devices"), 1);
    }

    function test_volumeSyncDuringSlowInputBindingIsSilent() {
        const oldDevice = node("Bluetooth microphone", false);
        const fallback = node("USB microphone", false);
        fallback.ready = false;
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSource = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        tryVerify(() => backend.sourceLevelReady, 1000);

        Pipewire.defaultAudioSource = fallback;
        fallback.audio.volume = 0.8;
        wait(350);
        fallback.audio.muted = true;
        compare(shown("level"), 0);
        fallback.ready = true;
        tryVerify(() => backend.sourceLevelReady, 1000);
        compare(shown("level"), 0);
        fallback.audio.muted = false;
        compare(shown("level"), 1);
        compare(shown("devices"), 1);
    }

    function test_losingTheDefaultWithoutAFallbackIsSilent() {
        const oldDevice = node("Bluetooth headphones", true);
        Pipewire.nodes.values = [oldDevice];
        Pipewire.defaultAudioSink = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        Pipewire.defaultAudioSink = null;
        Pipewire.nodes.values = [];
        wait(150);
        compare(shown("devices"), 0);
        compare(backend.lastSink, oldDevice.name);
    }

    function test_defaultAndLevelChangesShowReadouts() {
        const oldDevice = node("Bluetooth headphones", true);
        const fallback = node("Laptop speakers", true);
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSink = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        tryVerify(() => backend.sinkLevelReady, 1000);
        Pipewire.defaultAudioSink = fallback;
        compare(shown("devices"), 1);
        tryVerify(() => backend.sinkLevelReady, 1000);
        Pipewire.nodes.values = [fallback];
        fallback.audio.volume = 0.6;
        compare(shown("devices"), 1);
        compare(shown("level"), 1);
    }

    function test_aLevelAtItsLimitShowsOnRequest() {
        const speakers = node("Speakers", true);
        speakers.audio.volume = 1;
        Pipewire.nodes.values = [speakers];
        Pipewire.defaultAudioSink = speakers;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        tryVerify(() => backend.sinkLevelReady, 1000);
        compare(shown("level"), 0);
        verify(backend.showLimit("output"));
        speakers.audio.volume = 0;
        OsdService.reset();
        verify(backend.showLimit("output"));
        speakers.audio.volume = 0.5;
        OsdService.reset();
        verify(!backend.showLimit("output"));
        verify(!backend.showLimit("input"));
        compare(shown("level"), 0);
    }

    function test_duplicateDeviceNamesStayDistinctWithoutVisiblePrefix() {
        const first = node("speaker-a", true);
        const second = node("speaker-b", true);
        first.description = "USB Speakers";
        second.description = "USB Speakers";
        Pipewire.nodes.values = [first, second];
        Pipewire.defaultAudioSink = first;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        Pipewire.defaultAudioSink = second;
        compare(shown("devices"), 1);
    }

    function test_mutePreservesDisplayedLevelAndZeroSelectsMuteIcon() {
        const output = node("Speakers", true);
        const input = node("Microphone", false);
        output.audio.volume = 0.55;
        input.audio.volume = 0.72;
        Pipewire.nodes.values = [output, input];
        Pipewire.defaultAudioSink = output;
        Pipewire.defaultAudioSource = input;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        tryVerify(() => backend.sinkLevelReady && backend.sourceLevelReady, 1000);

        output.audio.muted = true;
        output.audio.muted = false;
        output.audio.volume = 0;
        input.audio.muted = true;
        compare(OsdService.soundRequests, ["output level", "output level", "output level", "input level"]);
    }

    function test_volumeDuringSettlingBecomesSilentBaseline() {
        const oldDevice = node("Bluetooth headphones", true);
        const fallback = node("FiiO BTR15", true);
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSink = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        tryVerify(() => backend.sinkLevelReady, 1000);

        Pipewire.defaultAudioSink = fallback;
        compare(backend.adjust("output", 5), false);
        fallback.audio.volume = 0.55;
        compare(shown("level"), 0);
        tryVerify(() => backend.sinkLevelReady, 1000);
        compare(backend.sinkVolume, 0.55);
        fallback.audio.volume = 0.6;
        compare(shown("level"), 1);
    }

    function test_serverRestartDuringADisconnectKeepsTracking() {
        const headset = node("Bluetooth headphones", true);
        const fallback = node("FiiO BTR15", true);
        const microphone = node("USB microphone", false);
        Pipewire.nodes.values = [headset, fallback, microphone];
        Pipewire.defaultAudioSink = headset;
        Pipewire.defaultAudioSource = microphone;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        compare(backend.lastSink, headset.name);
        compare(backend.lastSource, microphone.name);

        Pipewire.defaultAudioSink = null;
        Pipewire.defaultAudioSource = null;
        Pipewire.ready = false;
        Pipewire.defaultAudioSource = microphone;
        Pipewire.ready = true;
        compare(shown("devices"), 0);
        Pipewire.defaultAudioSink = fallback;
        fallback.audio.volume = 0.7;
        compare(backend.lastSink, fallback.name);
        compare(shown("devices"), 1);
        compare(shown("level"), 0);
        tryVerify(() => backend.sinkLevelReady, 1000);
        compare(shown("level"), 0);
        compare(OsdService.soundRequests[0], "output devices");
    }

    function test_outputReconnectWaitsForLateAudio() {
        const oldDevice = node("Bluetooth headphones", true);
        const fallback = node("Laptop speakers", true, false);
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSink = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        compare(backend.lastSink, oldDevice.name);
        compare(shown("devices"), 0);

        Pipewire.defaultAudioSink = null;
        compare(shown("devices"), 0);
        Pipewire.defaultAudioSink = fallback;
        compare(shown("devices"), 0);
        fallback.audio = createTemporaryObject(audioComponent, testCase);
        Pipewire.nodes.values = [fallback];
        tryVerify(() => shown("devices") === 1, 1000);
        compare(OsdService.soundRequests[0], "output devices");
        compare(backend.lastSink, fallback.name);
    }

    function test_sourceReconnectWaitsForLateAudio() {
        const oldDevice = node("Bluetooth microphone", false);
        const fallback = node("Laptop microphone", false, false);
        Pipewire.nodes.values = [oldDevice, fallback];
        Pipewire.defaultAudioSource = oldDevice;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        compare(backend.lastSource, oldDevice.name);

        Pipewire.defaultAudioSource = null;
        Pipewire.defaultAudioSource = fallback;
        fallback.audio = createTemporaryObject(audioComponent, testCase);
        tryVerify(() => shown("devices") === 1, 1000);
        compare(OsdService.soundRequests[0], "input devices");
    }

    function test_streamGroupsShareVolumeAndMute() {
        const stream = app => {
            const result = node(app, true);
            result.isStream = true;
            result.properties = {
                "media.class": "Stream/Output/Audio",
                "application.name": app
            };
            return result;
        };
        const first = stream("Spotify");
        const second = stream("Spotify");
        const other = stream("Brave");
        Pipewire.nodes.values = [first, second, other];
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(backend !== null);
        compare(backend.streams.map(group => group.label), ["Brave", "Spotify"]);

        verify(backend.setStreamVolume("Spotify", 1.4));
        compare(first.audio.volume, 1);
        compare(second.audio.volume, 1);
        compare(other.audio.volume, 0.5);
        verify(backend.toggleStreamMute("Spotify"));
        verify(first.audio.muted && second.audio.muted);
        verify(!other.audio.muted);
        verify(!backend.setStreamVolume("Missing", 0.5));
    }

    function test_setVolumeClampsAndWaitsForLevel() {
        const output = node("Speakers", true);
        Pipewire.nodes.values = [output];
        Pipewire.defaultAudioSink = output;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        verify(!backend.setVolume("output", 0.3));
        tryVerify(() => backend.sinkLevelReady, 1000);
        verify(backend.setVolume("output", -1));
        compare(output.audio.volume, 0);
        verify(backend.setVolume("output", 0.25));
        tryCompare(output.audio, "volume", 0.25, 500);
        verify(!backend.setVolume("sideways", 0.5));
    }

    function test_bluetoothMicGoesThroughWirePlumber() {
        const loopback = node("bluez_input.2C:BE:EE:4C:4E:92", false);
        // The hardware input has no audio interface in Quickshell.
        const hardware = {
            id: 102,
            name: "bluez_input.2C_BE_EE_4C_4E_92.0"
        };
        Pipewire.nodes.values = [loopback, hardware];
        Pipewire.defaultAudioSource = loopback;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        const commands = createTemporaryObject(signalSpyComponent, testCase, {
            target: backend,
            signalName: "commandRequested"
        });
        tryVerify(() => backend.sourceLevelReady, 1000);

        verify(backend.setVolume("input", 0.3));
        compare(commands.count, 1);
        compare(commands.signalArguments[0][0], ["wpctl", "set-volume", "102", "0.300"]);
        compare(loopback.audio.volume, 0.5);
        verify(backend.toggleMute("input"));
        compare(commands.signalArguments[1][0], ["wpctl", "set-mute", "102", "1"]);
        verify(!loopback.audio.muted);
    }

    function test_settingALevelUnmutes() {
        const output = node("Speakers", true);
        output.audio.muted = true;
        Pipewire.nodes.values = [output];
        Pipewire.defaultAudioSink = output;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        tryVerify(() => backend.sinkLevelReady, 1000);
        verify(backend.setVolume("output", 0.4));
        compare(output.audio.muted, false);
        compare(output.audio.volume, 0.4);
    }

    function test_idleBluetoothMicGoesThroughItsLoopback() {
        const loopback = node("bluez_input.2C:BE:EE:4C:4E:92", false);
        Pipewire.nodes.values = [loopback];
        Pipewire.defaultAudioSource = loopback;
        Pipewire.ready = true;
        const backend = createTemporaryObject(backendComponent, scene);
        const commands = createTemporaryObject(signalSpyComponent, testCase, {
            target: backend,
            signalName: "commandRequested"
        });
        tryVerify(() => backend.sourceLevelReady, 1000);
        verify(backend.setVolume("input", 0.7));
        compare(commands.count, 1);
        // The stub's id is undefined; the live node passes its own id.
        compare(commands.signalArguments[0][0].slice(0, 2), ["wpctl", "set-volume"]);
        compare(commands.signalArguments[0][0][3], "0.700");
        compare(loopback.audio.volume, 0.5);
    }
}
