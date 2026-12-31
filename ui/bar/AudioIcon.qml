pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "../../services/IndicatorLogic.js" as IndicatorLogic

// Default sink volume, or default source volume when isSource is set.
// Dim while the optional audio backend is unavailable; mute has its own icon.
BarIcon {
    id: root

    property bool isSource: false

    readonly property int mockVolume: isSource ? Mock.micVolume : Mock.volume
    readonly property bool mockMuted: isSource ? Mock.micMuted : Mock.volumeMuted
    readonly property real volume: Mock.active ? mockVolume / 100 : direction.volume
    readonly property bool muted: Mock.active ? mockMuted : direction.muted
    readonly property var presentation: IndicatorLogic.audio(isSource, muted, percent)

    visible: isSource ? Theme.microphoneVisible : Theme.volumeVisible
    name: presentation.icon
    dimmed: presentation.dimmed || !(Mock.active || AudioService.available)
    percent: Math.round(volume * 100)
    hasPercent: true
    percentVisible: Theme.volumePercentageVisible

    AudioDirection {
        id: direction
        kind: root.isSource ? "input" : "output"
    }
}
