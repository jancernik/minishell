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

        property alias kind: direction.kind

        spacing: UiMetrics.rowGap

        AudioDirection {
            id: direction
        }

        UiSectionTitle {
            width: parent.width
            title: direction.output ? "Output" : "Input"
        }
        UiLevelRow {
            width: parent.width
            enabled: AudioService.available
            value: direction.percent
            muted: direction.muted
            iconName: direction.iconName
            iconLabel: (direction.muted ? "Unmute " : "Mute ") + section.kind
            accessibleName: direction.output ? "Output volume" : "Input volume"
            onMoved: value => AudioService.setVolume(section.kind, value / 100)
            onIconClicked: AudioService.toggleMute(section.kind)
        }
        Repeater {
            model: direction.devices

            delegate: UiSelectRow {
                id: device

                required property var modelData

                width: section.width
                compact: true
                text: direction.label(modelData)
                iconName: AudioLogic.deviceIcon(modelData, direction.output)
                onClicked: AudioService.choose(section.kind, modelData.name)

                // A click checks the row itself; the default device decides.
                Binding {
                    target: device
                    property: "checked"
                    value: device.modelData === direction.node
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
                kind: "output"
            }
            DeviceSection {
                width: parent.width
                kind: "input"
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
