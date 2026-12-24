pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A text input with an optional leading icon, a clear button while there is
// text, a unit suffix pinned right and a password reveal button. `compact`
// draws the same 34 px raised frame as the select and color button, for
// fields placed in rows. While `errorText` is set the frame takes the danger
// fill, and the message shows below it unless `messageVisible` is false.
Controls.TextField {
    id: root

    property UiTokens tokens: UiPalette
    property bool password: false
    property bool reveal: false
    property string errorText: ""
    property string leadingIcon: ""
    property bool clearable: false
    property string suffix: ""
    property bool compact: false
    // Compact fields have no room below them; their owner shows the message.
    property bool messageVisible: !compact
    // Compact frames brighten to tokens.hover while hovered.
    property color fillColor: compact ? tokens.raised : tokens.hover
    readonly property int sidePadding: compact ? 10 : 12
    readonly property real trailingWidth: {
        const unitWidth = suffix !== "" ? unit.implicitWidth + 4 : 0;
        return (password ? 60 : 0) + (clearVisible ? 28 : 0) + unitWidth;
    }
    readonly property bool hasError: errorText !== ""
    readonly property real fieldHeight: height - messageSpace
    readonly property real frameInset: compact ? Math.max(0, (fieldHeight - UiMetrics.buttonVisualHeight) / 2) : 0
    readonly property real messageTarget: hasError && messageVisible ? message.implicitHeight + 6 : 0
    // Animated, so the field grows and shrinks around its message.
    property real messageSpace: messageTarget
    // The last message, kept while it fades out.
    property string shownError: ""
    readonly property bool clearVisible: clearable && text !== "" && enabled
    // Matches Control.visualFocus: the ring shows for keyboard focus only.
    readonly property bool keyboardFocus: {
        const keyboardReasons = [Qt.TabFocusReason, Qt.BacktabFocusReason, Qt.ShortcutFocusReason];
        return activeFocus && keyboardReasons.includes(focusReason);
    }

    signal cleared

    onErrorTextChanged: {
        if (errorText !== "")
            shownError = errorText;
    }

    Behavior on messageSpace {
        enabled: UiMetrics.animate

        UiNumberMotion {
            duration: UiMetrics.layoutDuration
        }
    }

    implicitHeight: UiMetrics.minimumTarget + messageSpace
    implicitWidth: 240
    leftPadding: leadingIcon !== "" ? 36 : sidePadding
    rightPadding: sidePadding + trailingWidth
    bottomPadding: padding + messageSpace
    // Compact frames are centered in the target; the message sits below.
    topInset: frameInset
    bottomInset: frameInset + messageSpace
    color: tokens.foreground
    placeholderTextColor: tokens.muted
    selectionColor: tokens.action
    selectedTextColor: tokens.inverse
    font.family: Theme.fontFamily
    font.pixelSize: compact ? 12 : 14
    echoMode: password && !reveal ? TextInput.Password : TextInput.Normal
    cursorVisible: root.activeFocus
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.description: errorText

    background: Rectangle {
        id: frame
        radius: UiMetrics.radius
        color: {
            const hovered = root.compact && root.hovered;
            if (root.hasError)
                return hovered ? root.tokens.dangerHover : root.tokens.dangerFill;
            return hovered ? root.tokens.hover : root.fillColor;
        }

        Behavior on color {
            enabled: UiMetrics.animate

            UiColorMotion {}
        }
    }

    UiErrorMessage {
        id: message
        objectName: "field-error"
        y: root.fieldHeight + 6
        width: root.width
        opacity: root.hasError && root.messageVisible ? 1 : 0
        visible: root.messageVisible && opacity > 0
        tokens: root.tokens
        text: root.shownError

        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: frame
        anchors.margins: -4
        tokens: root.tokens
        targetRadius: UiMetrics.radius
        visible: root.keyboardFocus
    }

    UiIcon {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: frame.verticalCenter
        visible: root.leadingIcon !== ""
        tokens: root.tokens
        name: root.leadingIcon
        color: root.tokens.muted
        iconSize: 16
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: root.password ? 0 : 6
        anchors.verticalCenter: frame.verticalCenter
        spacing: 0

        UiText {
            id: unit
            objectName: "field-suffix"
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: root.clearVisible || root.password ? 0 : 6
            visible: root.suffix !== ""
            tokens: root.tokens
            variant: "value"
            text: root.suffix
            color: root.tokens.muted
        }

        UiIconButton {
            objectName: "field-clear"
            anchors.verticalCenter: parent.verticalCenter
            visible: root.clearVisible
            compact: true
            tokens: root.tokens
            variant: "quiet"
            iconName: "close"
            accessibleLabel: "Clear"
            onClicked: {
                root.clear();
                root.forceActiveFocus();
                root.cleared();
            }
        }

        UiButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.password
            width: 64
            height: root.fieldHeight
            tokens: root.tokens
            text: root.reveal ? "Hide" : "Show"
            variant: "quiet"
            onClicked: root.reveal = !root.reveal
        }
    }
}
