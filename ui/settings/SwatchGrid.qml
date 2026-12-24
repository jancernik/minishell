pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.ui.components

// The "swatches" section layout: color settings as tiles, grouped by their
// `group`.
Column {
    id: root

    required property var section
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette
    readonly property var groups: {
        const names = [];
        for (const row of root.section.rows)
            if (names.indexOf(row.group) < 0)
                names.push(row.group);
        return names;
    }

    spacing: 6

    UiSectionTitle {
        width: parent.width
        tokens: root.tokens
        title: root.section.title
    }

    Repeater {
        model: root.groups

        delegate: Column {
            id: group

            required property string modelData

            width: root.width
            spacing: 6
            bottomPadding: 6

            UiText {
                visible: group.modelData !== ""
                tokens: root.tokens
                variant: "detail"
                text: group.modelData
            }

            Grid {
                id: grid
                width: parent.width
                // Up to three tiles of at least 160 px per line.
                columns: Math.max(1, Math.min(3, Math.floor((width + columnSpacing) / (160 + columnSpacing))))
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.section.rows.filter(row => row.group === group.modelData)

                    delegate: SwatchTile {
                        required property var modelData
                        width: (grid.width - grid.columnSpacing * (grid.columns - 1)) / grid.columns
                        path: modelData.path
                        picker: root.picker
                        tokens: root.tokens
                    }
                }
            }
        }
    }
}
