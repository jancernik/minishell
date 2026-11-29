pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A row that selects one option and shows a check mark while selected.
Controls.RadioButton {
    id: root

    property UiTokens tokens: UiPalette
    property string detail: ""
    property string iconName: ""
    // Short text at the right edge, for example a count. Hidden while a check
    // mark shows.
    property string trailing: ""
    property string trailingIcon: ""
    property Component trailingItem: null
    property bool compact: false
    property bool quiet: false
    property Component leading: null

    implicitWidth: 280
    implicitHeight: compact ? UiMetrics.minimumTarget : detail ? 62 : 48
    padding: 10
    topPadding: compact ? 0 : 10
    bottomPadding: compact ? 0 : 10
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    font.family: Theme.fontFamily
    font.pixelSize: 14
    font.weight: Font.DemiBold
    Accessible.name: text
    Accessible.description: detail

    background: UiTonalFill {
        tokens: root.tokens
        selected: root.checked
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

    indicator: Item {
        width: 0
        height: 0
        visible: false
    }

    contentItem: UiRowContent {
        tokens: root.tokens
        title: root.text
        detail: root.detail
        iconName: root.iconName
        trailing: root.trailing
        trailingIcon: root.trailingIcon
        trailingItem: root.trailingItem
        selected: root.checked
        compact: root.compact
        leading: root.leading
    }

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Down && event.key !== Qt.Key_Up)
            return;
        const buttons = Controls.ButtonGroup.group?.buttons ?? [];
        const enabled = buttons.filter(button => button.enabled);
        const index = enabled.indexOf(root);
        if (index < 0 || enabled.length === 0)
            return;
        const step = event.key === Qt.Key_Down ? 1 : -1;
        const next = enabled[(index + step + enabled.length) % enabled.length];
        next.checked = true;
        next.forceActiveFocus(Qt.TabFocusReason);
        event.accepted = true;
    }
}
