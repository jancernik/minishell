pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "AudioLogic.js" as AudioLogic

// The sound device stepped to while a key is held. Sound goes there once the key
// is let go. The readout on the focused monitor shows it until then.
Singleton {
    id: root

    // "output" or "input" while a key is held, otherwise empty.
    property string kind: ""
    property string name: ""
    // The device in use when the key went down.
    property string from: ""
    readonly property bool active: kind !== ""

    // Makes the shell listen for the keys.
    function initialize(): void {
    }

    // The device asked for last, even before the change is confirmed.
    function currentDevice(kind: string): var {
        if (kind === "output")
            return AudioService.pendingOutput ?? AudioService.sinkNode;
        return AudioService.pendingInput ?? AudioService.sourceNode;
    }

    // Goes to the next device. Without a readout to show it on, the change is
    // immediate. Returns false when there is no device.
    function step(kind: string): bool {
        const devices = kind === "output" ? AudioService.outputs : kind === "input" ? AudioService.inputs : [];
        if (!AudioService.available || devices.length === 0)
            return false;
        const held = root.kind === kind ? devices.find(device => device.name === root.name) : null;
        const current = root.currentDevice(kind);
        const name = (AudioLogic.next(devices, held ?? current) ?? devices[0]).name;
        const from = root.kind === kind ? root.from : current?.name ?? "";
        if (OsdService.isWithheld(AudioLogic.osdKey(kind)) || !OsdService.showDevices(kind, from, name)) {
            root.cancel();
            AudioService.cycle(kind);
            return true;
        }
        root.kind = kind;
        root.name = name;
        root.from = from;
        forgotten.restart();
        return true;
    }

    function commit(): void {
        if (!root.active)
            return;
        const kind = root.kind;
        const name = root.name;
        if (name !== root.currentDevice(kind)?.name)
            AudioService.choose(kind, name, true);
        root.cancel();
    }

    function cancel(): void {
        forgotten.stop();
        root.kind = "";
        root.name = "";
        root.from = "";
    }

    // Letting go can go unnoticed, for example when the screen locks meanwhile.
    Timer {
        id: forgotten
        interval: 15000
        onTriggered: root.cancel()
    }

    Connections {
        target: HyprlandService

        function onSoundKeyPressed(kind: string, press: int): void {
            if (root.step(kind))
                HyprlandService.answerSoundKey(press);
        }

        function onSoundKeyReleased(): void {
            root.commit();
        }
    }
}
