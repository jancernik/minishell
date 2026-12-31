pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "AudioLogic.js" as AudioLogic

// Steps through the sound devices with a key. Each press switches at once. While
// the key's modifier is held, the readout on the focused monitor shows the devices.
Singleton {
    id: root

    // The readout is wanted: the modifier is held, or a short press is still shown.
    property bool active: false
    property bool held: false

    // Makes the shell listen for the keys.
    function initialize(): void {
    }

    // The device asked for last, even before the change is confirmed.
    function currentDevice(kind: string): var {
        if (kind === "output")
            return AudioService.pendingOutput ?? AudioService.sinkNode;
        return AudioService.pendingInput ?? AudioService.sourceNode;
    }

    // Switches to the next device of "output" or "input". A single device is only
    // shown. Returns false when there is none.
    function step(kind: string): bool {
        const devices = kind === "output" ? AudioService.outputs : kind === "input" ? AudioService.inputs : [];
        if (!AudioService.available || devices.length === 0)
            return false;
        const current = root.currentDevice(kind);
        const next = AudioLogic.next(devices, current) ?? devices[0];
        const from = current?.name ?? next.name;
        const withheld = OsdService.isWithheld(AudioLogic.osdKey(kind));
        const shown = !withheld && OsdService.showDevices(kind, from, next.name);
        if (next.name !== current?.name)
            AudioService.choose(kind, next.name, shown);
        if (!shown) {
            root.finish();
            return true;
        }
        root.active = true;
        root.held = true;
        least.restart();
        most.restart();
        return true;
    }

    // The modifier was let go.
    function release(): void {
        root.held = false;
        if (!least.running)
            root.finish();
    }

    function finish(): void {
        least.stop();
        most.stop();
        root.held = false;
        root.active = false;
    }

    // How long a short press is shown, counted from the press.
    Timer {
        id: least
        objectName: "least"
        interval: 350
        onTriggered: {
            if (!root.held)
                root.finish();
        }
    }

    // Letting go can go unnoticed, for example when the screen locks meanwhile.
    Timer {
        id: most
        objectName: "most"
        interval: 5000
        onTriggered: root.finish()
    }

    Connections {
        target: HyprlandService

        function onSoundKeyPressed(kind: string, press: int): void {
            if (root.step(kind))
                HyprlandService.answerSoundKey(press);
        }

        function onSoundKeyReleased(): void {
            root.release();
        }
    }
}
