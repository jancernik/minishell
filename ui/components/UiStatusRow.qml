pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A row button. `checkable` makes it a toggle row: checked rows take the
// selected fill and an active icon tile, without the check mark.
Controls.Button {
    id: root

    property UiTokens tokens: UiPalette
    property string title: ""
    property string detail: ""
    property string iconName: "device"
    property string trailing: ""
    property string trailingIcon: ""
    property Component trailingItem: null
    property bool selected: false
    property bool compact: false
    property bool quiet: false
    property Component leading: null
    // Off when a parent draws one fill for this row and more, as UiDisclosureRow does.
    property bool fillVisible: true
    readonly property bool shownSelected: checkable ? checked : selected

    implicitHeight: compact ? UiMetrics.minimumTarget : detail ? 62 : 48
    implicitWidth: 280
    padding: 10
    topPadding: compact ? 0 : 10
    bottomPadding: compact ? 0 : 10
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    font.family: Theme.fontFamily
    Accessible.name: title
    Accessible.description: detail

    background: UiTonalFill {
        visible: root.fillVisible
        tokens: root.tokens
        selected: root.shownSelected
        hovered: root.hovered
        quiet: root.quiet
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: parent
        anchors.margins: -4
        tokens: root.tokens
        targetRadius: UiMetrics.radius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: UiRowContent {
        tokens: root.tokens
        title: root.title
        detail: root.detail
        iconName: root.iconName
        trailing: root.trailing
        trailingIcon: root.trailingIcon
        trailingItem: root.trailingItem
        selected: root.shownSelected
        checkMark: !root.checkable
        tileActive: root.checkable && root.checked
        compact: root.compact
        leading: root.leading
    }
}
