pragma Singleton

import QtQuick
import Quickshell
import qs.services
import "AudioLogic.js" as AudioLogic

// The sound device stepped to while a key is held. Sound goes there once the key
// is let go. The readout on the focused monitor shows it.
Singleton {
    id: root

    // "output" or "input" while a key is held, otherwise empty.
    property string kind: ""
    property string name: ""
    readonly property bool active: kind !== ""

    // Makes the shell listen for the keys.
    function initialize(): void {
    }

    // Goes to the next device. Without a readout to show it on, the change is
    // immediate. Returns false when there is no device.
    function step(kind: string): bool {
        const devices = kind === "output" ? AudioService.outputs : kind === "input" ? AudioService.inputs : [];
        if (!AudioService.available || devices.length === 0)
            return false;
        if (OsdService.isWithheld(AudioLogic.osdKey(kind)) || !OsdService.showSound(kind, "devices")) {
            root.cancel();
            AudioService.cycle(kind);
            return true;
        }
        const held = root.kind === kind ? devices.find(device => device.name === root.name) : null;
        const pending = kind === "output" ? AudioService.pendingOutput : AudioService.pendingInput;
        const current = kind === "output" ? AudioService.sinkNode : AudioService.sourceNode;
        root.name = (AudioLogic.next(devices, held ?? pending ?? current) ?? devices[0]).name;
        root.kind = kind;
        forgotten.restart();
        return true;
    }

    function commit(): void {
        if (!root.active)
            return;
        const kind = root.kind;
        const name = root.name;
        const current = kind === "output" ? AudioService.sinkNode : AudioService.sourceNode;
        const pending = kind === "output" ? AudioService.pendingOutput : AudioService.pendingInput;
        if (name !== (pending ?? current)?.name)
            AudioService.choose(kind, name);
        root.cancel();
    }

    function cancel(): void {
        forgotten.stop();
        root.kind = "";
        root.name = "";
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
