pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import qs.ui.components
import "../../services/AudioLogic.js" as AudioLogic

// The sound drawer: output and input levels with their devices, or each
// application's volume. Switching views crossfades while the drawer morphs,
// and can be reversed mid-fade.
UiDrawerPage {
    id: root

    property int view: 0

    // One direction of audio: its level, then its devices to choose from.
    component DeviceSection: Column {
        id: section

        property bool output: true
        readonly property string kind: output ? "output" : "input"
        readonly property var node: output ? AudioService.sinkNode : AudioService.sourceNode
        readonly property bool ready: AudioService.available && (node?.ready ?? false) && node.audio !== null
        // While a newly chosen device binds, the last level stays, so the icon
        // and slider move straight to the new device's level.
        property real volume: 0
        property bool muted: false
        readonly property var devices: output ? AudioService.outputs : AudioService.inputs

        spacing: UiMetrics.rowGap

        Binding on volume {
            when: section.ready
            value: section.node?.audio?.volume ?? 0
            restoreMode: Binding.RestoreNone
        }
        Binding on muted {
            when: section.ready
            value: section.node?.audio?.muted ?? false
            restoreMode: Binding.RestoreNone
        }

        UiSectionTitle {
            width: parent.width
            title: section.output ? "Output" : "Input"
        }
        UiLevelRow {
            width: parent.width
            enabled: AudioService.available
            value: AudioLogic.percent(section.volume)
            muted: section.muted
            iconName: AudioLogic.iconName(!section.output, section.muted, AudioLogic.percent(section.volume))
            iconLabel: (section.muted ? "Unmute " : "Mute ") + section.kind
            accessibleName: section.output ? "Output volume" : "Input volume"
            onMoved: value => AudioService.setVolume(section.kind, value / 100)
            onIconClicked: AudioService.toggleMute(section.kind)
        }
        Repeater {
            model: section.devices

            delegate: UiSelectRow {
                id: device

                required property var modelData

                width: section.width
                compact: true
                text: AudioLogic.label(modelData, section.devices, AudioService.outputs.concat(AudioService.inputs))
                iconName: AudioLogic.deviceIcon(modelData, section.output)
                onClicked: AudioService.choose(section.kind, modelData.name)

                // A click checks the row itself; the default device decides.
                Binding {
                    target: device
                    property: "checked"
                    value: device.modelData === section.node
                }
            }
        }
    }

    implicitWidth: 380
    maximumHeight: 640

    header: UiSectionTitle {
        width: parent.width
        heading: true
        title: "Sound"

        UiSegmented {
            model: ["Devices", "Apps"]
            currentIndex: root.view
            Accessible.name: "Sound view"
            onActivated: index => root.view = index
        }
    }

    UiViewStack {
        width: parent.width
        currentIndex: root.view

        UiStackPage {
            objectName: "sound-devices"
            spacing: 16

            DeviceSection {
                width: parent.width
                output: true
            }
            DeviceSection {
                width: parent.width
                output: false
            }
        }

        UiStackPage {
            objectName: "sound-apps"
            spacing: UiMetrics.rowGap

            UiCard {
                width: parent.width
                visible: AudioService.streams.length > 0

                Repeater {
                    model: AudioService.streams

                    delegate: UiLevelRow {
                        id: app

                        required property var modelData
                        readonly property bool appMuted: AudioLogic.groupMuted(modelData)
                        readonly property int percent: AudioLogic.percent(AudioLogic.groupVolume(modelData))

                        width: parent.width
                        leftPadding: 6
                        rightPadding: UiMetrics.rowPadding - 4
                        label: modelData.label
                        labelWidth: 104
                        value: percent
                        muted: appMuted
                        iconName: AudioLogic.iconName(false, appMuted, percent)
                        iconLabel: (appMuted ? "Unmute " : "Mute ") + modelData.label
                        accessibleName: modelData.label + " volume"
                        onMoved: value => AudioService.setStreamVolume(app.modelData.label, value / 100)
                        onIconClicked: AudioService.toggleStreamMute(app.modelData.label)
                    }
                }
            }
            UiText {
                leftPadding: 6
                visible: AudioService.streams.length === 0
                variant: "detail"
                text: "Nothing is playing"
            }
        }
    }
}
