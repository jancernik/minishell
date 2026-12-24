pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.services
import qs.theme
import qs.ui.components

// Settings sidebar: search and the page list. While searching, pages show
// their match count and pages without matches are dimmed.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string currentPage: ""
    property var counts: ({})
    readonly property bool searching: search.text.trim() !== ""
    property alias query: search.text

    signal pageSelected(string pageId)

    Column {
        anchors.fill: parent
        anchors.margins: 14
        anchors.topMargin: 20
        spacing: 12

        UiText {
            leftPadding: 6
            tokens: root.tokens
            variant: "title"
            font.pixelSize: 16
            text: "Settings"
        }

        UiField {
            id: search
            width: parent.width
            tokens: root.tokens
            leadingIcon: "search"
            clearable: true
            placeholderText: "Search settings"
            Accessible.name: "Search settings"
        }

        Column {
            width: parent.width
            spacing: 6

            Controls.ButtonGroup {
                id: pageGroup
            }

            Repeater {
                model: Config.pages

                delegate: UiSelectRow {
                    required property var modelData
                    readonly property int count: root.counts[modelData.id] ?? 0

                    width: parent.width
                    tokens: root.tokens
                    compact: true
                    quiet: true
                    iconName: modelData.icon
                    text: modelData.title
                    trailing: root.searching && count > 0 ? String(count) : ""
                    checked: !root.searching && modelData.id === root.currentPage
                    opacity: root.searching && count === 0 ? UiMetrics.disabledOpacity : 1
                    Controls.ButtonGroup.group: pageGroup
                    onClicked: root.pageSelected(modelData.id)
                }
            }
        }
    }
}
