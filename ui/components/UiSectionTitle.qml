pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// Section heading with optional `meta` text. Child items are placed after
// the meta text on the right, for example a switch for the whole section.
// `heading` makes it a drawer or page title. With `disclosure`, a chevron
// ends the title, and a click anywhere on it emits `toggled`.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string title: ""
    property string meta: ""
    property bool heading: false
    property bool disclosure: false
    property bool expanded: false
    property string disclosureLabel: title
    default property alias trailing: extras.data

    signal toggled

    readonly property int minimumHeight: heading ? UiMetrics.minimumTarget : UiMetrics.sectionTitleHeight

    implicitHeight: Math.max(minimumHeight, trailingRow.implicitHeight)
    implicitWidth: 280

    UiText {
        anchors.left: parent.left
        anchors.right: trailingRow.left
        anchors.rightMargin: UiMetrics.gap
        anchors.verticalCenter: parent.verticalCenter
        tokens: root.tokens
        variant: root.heading ? "heading" : "section"
        textFormat: Text.PlainText
        text: root.title
    }

    RowLayout {
        id: trailingRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: UiMetrics.gap

        UiText {
            visible: root.meta !== ""
            tokens: root.tokens
            variant: "detail"
            wrapMode: Text.NoWrap
            textFormat: Text.PlainText
            text: root.meta
        }
        // Items given to the title, before the chevron, so chevrons line up.
        RowLayout {
            id: extras
            visible: children.length > 0
            spacing: UiMetrics.gap
        }
        UiIconButton {
            objectName: "section-disclosure"
            visible: root.disclosure
            Layout.preferredHeight: UiMetrics.sectionTitleHeight
            tokens: root.tokens
            compact: true
            variant: "quiet"
            iconName: "chevron"
            accessibleLabel: root.disclosureLabel
            Accessible.description: root.expanded ? "Expanded" : "Collapsed"
            rotation: root.expanded ? 90 : 0
            onClicked: root.toggled()

            Behavior on rotation {
                enabled: UiMetrics.animate

                UiNumberMotion {
                    duration: UiMetrics.layoutDuration
                }
            }
        }
    }

    TapHandler {
        enabled: root.disclosure
        onTapped: root.toggled()
    }
    UiPointerCursor {
        enabled: root.disclosure
    }
}
