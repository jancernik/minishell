pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.services
import qs.theme
import qs.ui.components
import "SettingsModel.js" as SettingsModel

// The settings window's content. Pages and their layout come from the schema;
// see SettingsModel.js. Colors use SettingsPalette, so a broken shell palette
// can always be repaired here.
Item {
    id: root

    readonly property UiTokens tokens: SettingsPalette
    property string pageId: ""
    readonly property string query: nav.query
    readonly property bool searching: nav.searching
    readonly property var currentPage: Config.pages.find(page => page.id === root.pageId) ?? Config.pages[0] ?? null
    readonly property var results: SettingsModel.search(Config.pages, Config.settings, root.query)
    readonly property var sections: {
        if (root.searching)
            return root.results.sections;
        return SettingsModel.pageSections(Config.pages, Config.settings, root.currentPage?.id ?? "");
    }

    // Closes the color picker or clears the search. Returns false when there
    // was nothing to dismiss.
    function dismiss(): bool {
        if (colorPicker.visible) {
            colorPicker.close();
            return true;
        }
        if (nav.query !== "") {
            nav.query = "";
            return true;
        }
        return false;
    }

    function showPage(pageId: string): void {
        colorPicker.close();
        nav.query = "";
        root.pageId = pageId;
    }

    onSectionsChanged: flick.contentY = 0

    Rectangle {
        anchors.fill: parent
        color: root.tokens.surface
    }

    SettingsNav {
        id: nav
        width: 220
        height: parent.height
        tokens: root.tokens
        currentPage: root.currentPage?.id ?? ""
        counts: root.results.counts
        onPageSelected: pageId => root.showPage(pageId)
    }

    Rectangle {
        x: nav.width
        width: 1
        height: parent.height
        color: root.tokens.line
        opacity: 0.45
    }

    Item {
        id: main
        x: nav.width + 1
        width: parent.width - x
        height: parent.height

        Column {
            id: header
            x: 32
            y: 24
            width: parent.width - 64
            spacing: 14

            UiStateMessage {
                width: parent.width
                visible: Config.errorMessage !== ""
                tokens: root.tokens
                inline: true
                isError: true
                title: Config.saveError !== "" ? "Settings could not be saved" : "config.toml has an error"
                detail: Config.errorMessage
            }
            UiButton {
                visible: Config.saveError !== ""
                tokens: root.tokens
                text: "Retry save"
                onClicked: Config.retrySave()
            }
            UiText {
                visible: !root.searching
                tokens: root.tokens
                variant: "title"
                font.pixelSize: 22
                text: root.currentPage?.title ?? ""
            }
            UiText {
                visible: root.searching
                tokens: root.tokens
                variant: "body"
                color: root.tokens.muted
                text: {
                    const total = root.results.total;
                    return `${total} ${total === 1 ? "setting" : "settings"} for “${root.query.trim()}”`;
                }
            }
        }

        Flickable {
            id: flick
            y: header.y + header.height + 18
            width: parent.width
            height: parent.height - y
            contentHeight: page.height + 32
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Controls.ScrollBar.vertical: UiScrollBar {
                tokens: root.tokens
            }

            SettingsPage {
                id: page
                x: 32
                width: flick.width - 64
                sections: root.sections
                picker: colorPicker
                tokens: root.tokens
            }

            UiStateMessage {
                x: 32
                width: flick.width - 64
                visible: root.searching && root.results.total === 0
                tokens: root.tokens
                iconName: "search"
                title: `No settings match “${root.query.trim()}”`
            }
        }
    }

    SettingsColorPicker {
        id: colorPicker
        tokens: root.tokens
    }
}
