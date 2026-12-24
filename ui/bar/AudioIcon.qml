pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "../../services/IndicatorLogic.js" as IndicatorLogic

// Default sink volume, or default source volume when isSource is set.
// Dim while the optional audio backend is unavailable; mute has its own icon.
// While a newly chosen device binds, the last level stays, so the icon goes
// straight to the new device's level.
BarIcon {
    id: root

    property bool isSource: false

    readonly property var node: isSource ? AudioService.sourceNode : AudioService.sinkNode
    // Volume and mute are valid only after the selected node is bound.
    readonly property bool linkReady: AudioService.available && node !== null && node.ready && node.audio !== null
    readonly property int mockVolume: isSource ? Mock.micVolume : Mock.volume
    readonly property bool mockMuted: isSource ? Mock.micMuted : Mock.volumeMuted
    property real liveVolume: 0
    property bool liveMuted: false
    readonly property real volume: Mock.active ? mockVolume / 100 : liveVolume
    readonly property bool muted: Mock.active ? mockMuted : liveMuted
    readonly property var presentation: IndicatorLogic.audio(isSource, muted, percent)

    visible: isSource ? Theme.microphoneVisible : Theme.volumeVisible
    name: presentation.icon
    dimmed: presentation.dimmed || !(Mock.active || AudioService.available)
    percent: Math.round(volume * 100)
    hasPercent: true
    percentVisible: Theme.volumePercentageVisible

    Binding on liveVolume {
        when: root.linkReady
        value: root.node?.audio?.volume ?? 0
        restoreMode: Binding.RestoreNone
    }
    Binding on liveMuted {
        when: root.linkReady
        value: root.node?.audio?.muted ?? false
        restoreMode: Binding.RestoreNone
    }
}
