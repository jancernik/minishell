import QtQuick
import QtTest
import "../services/AudioLogic.js" as AudioLogic

TestCase {
    name: "AudioLogic"

    function test_onlyHardwareDevicesAreListedByName() {
        const nodes = [
            {
                name: "speaker",
                description: "Speaker",
                audio: {},
                isSink: true,
                isStream: false
            },
            {
                name: "mic",
                description: "Microphone",
                audio: {},
                isSink: false,
                isStream: false
            },
            {
                name: "phones",
                description: "Headphones",
                audio: {},
                isSink: true,
                isStream: false
            },
            {
                name: "player",
                description: "Player",
                audio: {},
                isSink: true,
                isStream: true
            },
            {
                name: "video",
                isSink: false,
                isStream: false
            },
            null];
        compare(AudioLogic.devices(nodes, true).map(node => node.name), ["phones", "speaker"]);
        compare(AudioLogic.devices(nodes, false).map(node => node.name), ["mic"]);
    }

    function test_sameNamedDevicesAreNumberedAndCycle() {
        const devices = AudioLogic.devices([
            {
                name: "b",
                description: "Speaker",
                audio: {},
                isSink: true,
                isStream: false
            },
            {
                name: "a",
                description: "Speaker",
                audio: {},
                isSink: true,
                isStream: false
            }
        ], true);
        compare(devices.map(device => device.name), ["a", "b"]);
        compare(AudioLogic.label(devices[0], devices), "Speaker (1)");
        compare(AudioLogic.label(devices[1], devices), "Speaker (2)");
        compare(AudioLogic.label({
            name: "temporary"
        }, devices), "temporary");
        compare(AudioLogic.next(devices, devices[0]), devices[1]);
        compare(AudioLogic.next(devices, devices[1]), devices[0]);
        compare(AudioLogic.next(devices, null), null);
        compare(AudioLogic.next(devices, {}), null);
        compare(AudioLogic.next([devices[0]], devices[0]), null);
    }

    function test_builtInDevicesLoseTheControllerNameTheyShare() {
        const device = (name, description, bus) => ({
                    name,
                    description,
                    properties: {
                        "device.bus": bus
                    }
                });
        const speaker = device("speaker", "Meteor Lake-P HD Audio Controller Speaker", "pci");
        const hdmi = device("hdmi", "Meteor Lake-P HD Audio Controller HDMI / DisplayPort 1 Output", "pci");
        const mic = device("mic", "Meteor Lake-P HD Audio Controller Digital Microphone", "pci");
        const analog = device("dac-a", "Topping E30 II Analog Stereo", "usb");
        const digital = device("dac-d", "Topping E30 II Digital Stereo", "usb");
        const outputs = [hdmi, speaker, analog, digital];
        const all = outputs.concat([mic]);
        const labels = nodes => nodes.map(node => AudioLogic.label(node, nodes, all));
        compare(labels(outputs), ["HDMI / DisplayPort 1 Output", "Speaker", "Topping E30 II Analog Stereo", "Topping E30 II Digital Stereo"]);
        compare(labels([mic]), ["Digital Microphone"]);
        compare(AudioLogic.label(speaker, [speaker], [speaker]), "Meteor Lake-P HD Audio Controller Speaker");
    }

    function test_volumePercentRoundsAndClamps() {
        compare(AudioLogic.percent(0.455), 46);
        compare(AudioLogic.percent(1.4), 100);
        compare(AudioLogic.percent(-0.2), 0);
    }

    function test_audioIconTracksLevelAndMute() {
        compare(AudioLogic.iconName(false, false, 0), "mute");
        compare(AudioLogic.iconName(false, false, 5), "volume-low");
        compare(AudioLogic.iconName(false, false, 32), "volume-low");
        compare(AudioLogic.iconName(false, false, 33), "volume-medium");
        compare(AudioLogic.iconName(false, false, 65), "volume-medium");
        compare(AudioLogic.iconName(false, false, 66), "volume");
        compare(AudioLogic.iconName(false, true, 80), "mute");
        compare(AudioLogic.iconName(true, false, 0), "mic-mute");
        compare(AudioLogic.iconName(true, false, 1), "mic");
        compare(AudioLogic.iconName(true, true, 80), "mic-mute");
    }

    function test_deviceIconFollowsConnectionAndForm() {
        const usb = {
            name: "alsa_output.usb-FiiO_BTR15-00.analog-stereo",
            properties: {
                "device.bus": "usb"
            }
        };
        const bluetooth = {
            name: "bluez_output.2C_BE_EE_4C_4E_92.1",
            properties: {}
        };
        const hdmi = {
            name: "alsa_output.pci-0000_00_1f.3.hdmi-stereo",
            properties: {}
        };
        const headset = {
            name: "alsa_input.usb-headset",
            properties: {
                "device.bus": "usb",
                "device.form-factor": "headset"
            }
        };
        compare(AudioLogic.connection(usb), "USB");
        compare(AudioLogic.connection(bluetooth), "Bluetooth");
        compare(AudioLogic.connection(hdmi), "HDMI");
        compare(AudioLogic.connection({
            name: "alsa_output.pci.analog-stereo"
        }), "");
        compare(AudioLogic.deviceIcon(usb, true), "speaker");
        compare(AudioLogic.deviceIcon(bluetooth, true), "headphones");
        compare(AudioLogic.deviceIcon(hdmi, true), "display");
        compare(AudioLogic.deviceIcon(headset, true), "headphones");
        const speaker = {
            name: "bluez_output.00_11.1",
            properties: {
                "device.form-factor": "speaker"
            }
        };
        compare(AudioLogic.deviceIcon(speaker, true), "speaker");
        compare(AudioLogic.deviceIcon(usb, false), "mic");
    }

    function test_streamsGroupByApplication() {
        const stream = (app, volume, muted) => ({
                    isStream: true,
                    isSink: true,
                    name: app.toLowerCase(),
                    properties: {
                        "media.class": "Stream/Output/Audio",
                        "application.name": app
                    },
                    audio: {
                        volume,
                        muted
                    }
                });
        const recorder = {
            isStream: true,
            isSink: true,
            properties: {
                "media.class": "Stream/Input/Audio",
                "application.name": "Recorder"
            }
        };
        const device = {
            isStream: false,
            isSink: true
        };
        const untracked = {
            isStream: true,
            isSink: true,
            name: "alsa_playback.blip",
            properties: {}
        };
        const nodes = [stream("Spotify", 0.4, false), recorder, stream("Brave", 1, true), stream("Spotify", 0.7, true), device, untracked];
        const groups = AudioLogic.streamGroups(nodes);
        compare(groups.map(group => group.label), ["alsa_playback.blip", "Brave", "Spotify"]);
        groups.shift();
        compare(groups[1].nodes.length, 2);
        compare(AudioLogic.groupVolume(groups[1]), 0.7);
        compare(AudioLogic.groupMuted(groups[1]), false);
        compare(AudioLogic.groupMuted(groups[0]), true);
        compare(AudioLogic.groupVolume({
            nodes: []
        }), 0);
    }

    function test_listsAreTheSameOnlyInOrder() {
        compare(AudioLogic.osdKey("volume"), "audio-volume");
        compare(AudioLogic.osdKeys(), ["audio-volume", "audio-microphone", "audio-output", "audio-input"]);
        const a = {
            name: "a"
        };
        const b = {
            name: "b"
        };
        const groups = [
            {
                label: "Spotify",
                nodes: [a]
            }
        ];
        verify(AudioLogic.sameGroups(groups, [
            {
                label: "Spotify",
                nodes: [a]
            }
        ]));
        verify(!AudioLogic.sameGroups(groups, [
            {
                label: "Spotify",
                nodes: [a, b]
            }
        ]));
        verify(!AudioLogic.sameGroups(groups, [
            {
                label: "Brave",
                nodes: [a]
            }
        ]));
    }

    function test_bluetoothMicLevelIsSetOnItsHardwareInput() {
        const loopback = {
            name: "bluez_input.2C:BE:EE:4C:4E:92"
        };
        const hardware = {
            name: "bluez_input.2C_BE_EE_4C_4E_92.0"
        };
        const other = {
            name: "alsa_input.usb-Sennheiser"
        };
        // Active: the hardware input holds the level.
        compare(AudioLogic.wirePlumberTarget(loopback, [other, loopback, hardware]), hardware);
        // Idle: only the loopback exists; WirePlumber sets the route through it.
        compare(AudioLogic.wirePlumberTarget(loopback, [other, loopback]), loopback);
        compare(AudioLogic.wirePlumberTarget(other, [other, loopback]), null);
        compare(AudioLogic.wirePlumberTarget(hardware, [loopback, hardware]), null);
    }
}
