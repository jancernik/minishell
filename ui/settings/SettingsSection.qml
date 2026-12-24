pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.ui.components

// The default section layout: a title over cards of setting rows.
Column {
    id: root

    required property var section
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette

    spacing: 8

    UiSectionTitle {
        width: parent.width
        tokens: root.tokens
        title: root.section.title
    }

    Repeater {
        model: root.section.cards

        delegate: UiCard {
            id: card

            required property var modelData

            width: root.width
            tokens: root.tokens

            Repeater {
                model: card.modelData.rows

                delegate: SettingRow {
                    required property var modelData
                    width: root.width
                    path: modelData.path
                    picker: root.picker
                    tokens: root.tokens
                }
            }
        }
    }
}
