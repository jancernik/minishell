import QtQuick
import "AudioLogic.js" as AudioLogic

// One direction of sound, `kind` "output" or "input": its devices, and the level
// of the one in use.
Item {
    id: root

    property string kind: "output"
    readonly property bool output: kind === "output"
    readonly property var devices: output ? AudioService.outputs : AudioService.inputs
    readonly property var node: output ? AudioService.sinkNode : AudioService.sourceNode
    // The device asked for last, before the change is confirmed.
    readonly property var chosenNode: (output ? AudioService.pendingOutput : AudioService.pendingInput) ?? node
    readonly property bool ready: AudioService.available && (node?.ready ?? false) && node.audio !== null
    // While a newly chosen device binds, the last level stays, so an icon and a
    // slider move straight to the new device's level.
    property real volume: 0
    property bool muted: false
    readonly property int percent: AudioLogic.percent(volume)
    readonly property string iconName: AudioLogic.iconName(!output, muted, percent)

    function label(device: var): string {
        return AudioLogic.label(device, root.devices, AudioService.outputs.concat(AudioService.inputs));
    }

    visible: false

    Binding on volume {
        when: root.ready
        value: root.node?.audio?.volume ?? 0
        restoreMode: Binding.RestoreNone
    }
    Binding on muted {
        when: root.ready
        value: root.node?.audio?.muted ?? false
        restoreMode: Binding.RestoreNone
    }
}
