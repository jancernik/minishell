pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Sections from SettingsModel, each in the layout it names.
Column {
    id: root

    required property var sections
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette

    spacing: 24

    Repeater {
        model: root.sections

        delegate: Loader {
            id: entry

            required property var modelData

            width: root.width
            sourceComponent: {
                if (entry.modelData.layout === "swatches")
                    return swatches;
                if (entry.modelData.layout === "entries")
                    return entries;
                return entry.modelData.layout === "wash" ? wash : rows;
            }

            Component {
                id: rows
                SettingsSection {
                    section: entry.modelData
                    picker: root.picker
                    tokens: root.tokens
                }
            }
            Component {
                id: swatches
                SwatchGrid {
                    section: entry.modelData
                    picker: root.picker
                    tokens: root.tokens
                }
            }
            Component {
                id: entries
                SettingsEntries {
                    section: entry.modelData
                    picker: root.picker
                    tokens: root.tokens
                }
            }
            Component {
                id: wash
                WashRows {
                    section: entry.modelData
                    picker: root.picker
                    tokens: root.tokens
                }
            }
        }
    }
}
