pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A drop-down choice in the shared field style.
Controls.ComboBox {
    id: root

    property UiTokens tokens: UiPalette

    implicitHeight: UiMetrics.minimumTarget
    implicitWidth: 200
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    font.family: Theme.fontFamily
    font.pixelSize: 12

    background: Rectangle {
        id: frame
        y: (root.height - height) / 2
        width: root.width
        height: Math.min(root.height, UiMetrics.buttonVisualHeight)
        radius: UiMetrics.radius
        color: root.tokens.raised
    }

    UiFocusRing {
        objectName: "focus-ring"
        x: frame.x - 4
        y: frame.y - 4
        width: frame.width + 8
        height: frame.height + 8
        tokens: root.tokens
        targetRadius: UiMetrics.radius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: UiText {
        leftPadding: 10
        rightPadding: 34
        tokens: root.tokens
        text: root.displayText
        font: root.font
        verticalAlignment: Text.AlignVCenter
    }

    indicator: UiIcon {
        x: root.width - width - 12
        y: (root.height - height) / 2
        tokens: root.tokens
        name: "chevron"
        iconSize: 16
        rotation: root.popup.visible ? -90 : 90
        Behavior on rotation {
            enabled: UiMetrics.animate
            UiNumberMotion {}
        }
    }

    delegate: Controls.ItemDelegate {
        id: option
        required property int index
        width: popupList.width
        height: 36
        // Content insets come from the margins below. The style's padding is
        // removed so the horizontal and vertical insets match.
        padding: 0
        text: root.textAt(index)
        highlighted: root.highlightedIndex === index

        UiPointerCursor {
            objectName: "cursor-handler"
            enabled: option.enabled
        }

        background: Rectangle {
            radius: UiMetrics.iconRadius
            color: option.highlighted || option.hovered ? root.tokens.hover : "transparent"

            UiFocusRing {
                objectName: "focus-ring"
                anchors.fill: parent
                tokens: root.tokens
                targetRadius: UiMetrics.iconRadius
                gap: -2
                visible: option.visualFocus
            }
        }
        contentItem: Item {
            UiText {
                anchors {
                    left: parent.left
                    right: marker.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: 10
                    rightMargin: 8
                }
                tokens: root.tokens
                text: option.text
                font: root.font
            }
            UiIcon {
                id: marker
                objectName: "select-option-check"
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    rightMargin: 10
                }
                tokens: root.tokens
                name: "check"
                iconSize: 16
                visible: option.index === root.currentIndex
            }
        }
    }

    popup: UiPopover {
        anchorItem: root
        tokens: root.tokens
        width: root.width
        gap: 4
        padding: 4
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        implicitHeight: popupBody.implicitHeight + topPadding + bottomPadding

        contentItem: Item {
            id: popupBody
            implicitHeight: Math.min(256, popupList.contentHeight)

            ListView {
                id: popupList
                objectName: "select-options"
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                    rightMargin: optionScrollBar.visible ? 12 : 0
                }
                spacing: 2
                clip: true
                model: root.popup.visible ? root.delegateModel : null
                currentIndex: root.highlightedIndex

                Controls.ScrollBar.vertical: UiScrollBar {
                    id: optionScrollBar
                    objectName: "select-scrollbar"
                    parent: popupBody
                    anchors {
                        right: parent.right
                        top: parent.top
                        bottom: parent.bottom
                        topMargin: 2
                        bottomMargin: 2
                    }
                    tokens: root.tokens
                    visible: root.popup.visible && popupList.contentHeight > popupList.height + 1
                }
            }
        }
    }
}
