pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// A labeled control. Children go in the control slot on the right. A child
// with `Layout.fillWidth: true` fills `controlWidth`. While `modified`, a
// reset button follows the title. `errorText` replaces the detail, for errors
// of a control too small to show its own. The row is not clickable itself.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string title: ""
    property string detail: ""
    property string errorText: ""
    // The last error, kept while it fades out.
    property string shownError: ""
    property bool modified: false
    // Dependent rows use a lighter title.
    property bool nested: false
    property real controlWidth: -1
    default property alias control: controlSlot.data

    signal resetRequested

    onErrorTextChanged: {
        if (errorText !== "")
            shownError = errorText;
    }

    implicitWidth: 320
    implicitHeight: Math.max(UiMetrics.rowMinHeight, layout.implicitHeight + 12)

    RowLayout {
        id: layout
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: UiMetrics.rowPadding
            rightMargin: UiMetrics.rowPadding
        }
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2

            // Space for the reset button is always reserved, so the row does not
            // shift when a value changes.
            Item {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitWidth: titleText.implicitWidth + reset.width + 4
                implicitHeight: Math.max(titleText.implicitHeight, reset.height)

                UiText {
                    id: titleText
                    objectName: "row-title"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - reset.width - 4)
                    tokens: root.tokens
                    variant: "title"
                    font.weight: root.nested ? Font.Medium : Font.DemiBold
                    opacity: root.enabled ? 1 : UiMetrics.disabledOpacity
                    text: root.title
                }
                UiIconButton {
                    id: reset
                    objectName: "row-reset"
                    x: titleText.width + 4
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.modified
                    compact: true
                    tokens: root.tokens
                    variant: "quiet"
                    iconName: "undo"
                    accessibleLabel: "Reset " + root.title
                    onClicked: root.resetRequested()
                }
            }

            UiErrorMessage {
                id: rowError
                objectName: "row-error"
                Layout.fillWidth: true
                opacity: root.errorText !== "" ? 1 : 0
                visible: opacity > 0
                tokens: root.tokens
                text: root.shownError

                Behavior on opacity {
                    enabled: UiMetrics.animate

                    UiNumberMotion {}
                }
            }

            UiText {
                Layout.fillWidth: true
                visible: root.detail !== "" && !rowError.visible
                tokens: root.tokens
                variant: "detail"
                opacity: root.enabled ? 1 : UiMetrics.disabledOpacity
                text: root.detail
            }
        }

        RowLayout {
            id: controlSlot
            // A fixed width, so children that fill width cannot widen the slot
            // and shift the row.
            Layout.fillWidth: false
            Layout.preferredWidth: root.controlWidth >= 0 ? root.controlWidth : implicitWidth
            Layout.minimumWidth: Layout.preferredWidth
            Layout.maximumWidth: Layout.preferredWidth
            spacing: UiMetrics.gap
        }
    }
}
