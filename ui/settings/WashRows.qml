pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import qs.ui.components

// The "wash" section layout. The section's boolean setting, which switches
// gradients, gets its own card. Every `...Start` color pairs with its `...End`
// color in one row, previewed with the background it produces.
Column {
    id: root

    required property var section
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette
    readonly property var toggle: root.section.rows.find(row => row.type === "boolean") ?? null
    readonly property bool gradients: root.toggle !== null && Config.value(root.toggle.path, false) === true
    readonly property var pairs: {
        const starts = root.section.rows.filter(row => row.path.endsWith("Start"));
        return starts.map(start => ({
                    label: start.title.replace(/ start$/i, ""),
                    start: start.path,
                    end: start.path.replace(/Start$/, "End")
                }));
    }

    spacing: 8

    UiSectionTitle {
        width: parent.width
        tokens: root.tokens
        title: root.section.title
    }

    UiCard {
        width: parent.width
        visible: root.toggle !== null
        tokens: root.tokens

        SettingRow {
            width: parent.width
            path: root.toggle?.path ?? ""
            picker: root.picker
            tokens: root.tokens
        }
    }

    Repeater {
        model: root.pairs

        delegate: Item {
            id: pair

            required property var modelData
            readonly property color startColor: String(Config.value(modelData.start, "#000000"))
            readonly property color endColor: String(Config.value(modelData.end, "#000000"))
            readonly property bool modified: Config.hasOverride(modelData.start) || Config.hasOverride(modelData.end)

            width: root.width
            height: UiMetrics.rowMinHeight

            UiGradientFill {
                anchors.fill: parent
                startColor: pair.startColor
                endColor: root.gradients ? pair.endColor : pair.startColor
                radius: UiMetrics.cardRadius
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: UiMetrics.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    tokens: root.tokens
                    variant: "title"
                    text: pair.modelData.label
                }
                UiIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    compact: true
                    tokens: root.tokens
                    variant: "quiet"
                    iconName: "undo"
                    accessibleLabel: "Reset " + pair.modelData.label + " wash"
                    visible: pair.modified
                    enabled: Config.canEdit
                    onClicked: {
                        Config.resetValue(pair.modelData.start);
                        Config.resetValue(pair.modelData.end);
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: UiMetrics.rowPadding - 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                UiColorButton {
                    id: startButton
                    enabled: Config.canEdit
                    tokens: root.tokens
                    text: pair.modelData.label + " start"
                    color: pair.startColor
                    active: root.picker.visible && root.picker.path === pair.modelData.start
                    onClicked: root.picker.edit(startButton, pair.modelData.start, text)
                }
                UiColorButton {
                    id: endButton
                    enabled: Config.canEdit && root.gradients
                    tokens: root.tokens
                    text: pair.modelData.label + " end"
                    color: pair.endColor
                    active: root.picker.visible && root.picker.path === pair.modelData.end
                    onClicked: root.picker.edit(endButton, pair.modelData.end, text)
                }
            }
        }
    }
}
