pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A single choice among a few short options. `model` holds strings or
// { label, value, icon } objects, and an icon is drawn before its label. Left
// and Right move the selection.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property var model: []
    property int currentIndex: 0
    readonly property int count: model ? model.length : 0
    readonly property var currentValue: valueAt(currentIndex)
    // Space around the selected pill and between segments.
    readonly property int inset: 3
    readonly property real segmentWidth: (segments.width - segments.spacing * (count - 1)) / Math.max(1, count)
    // Tracked once for the control, so a missed leave cannot mark two segments.
    readonly property int hoverIndex: {
        if (!hover.hovered || !enabled || count === 0)
            return -1;
        const index = Math.floor((hover.point.position.x - segments.x) / (segmentWidth + segments.spacing));
        return Math.max(0, Math.min(count - 1, index));
    }

    signal activated(int index)

    function labelAt(index: int): string {
        const entry = model[index];
        if (entry === undefined)
            return "";
        if (typeof entry === "object")
            return String(entry.label);
        return String(entry);
    }

    function iconAt(index: int): string {
        const entry = model ? model[index] : undefined;
        return entry !== null && typeof entry === "object" ? String(entry.icon ?? "") : "";
    }

    function valueAt(index: int): var {
        const entry = model ? model[index] : undefined;
        return entry !== null && typeof entry === "object" ? entry.value : entry;
    }

    function select(index: int): void {
        if (index < 0 || index >= count || index === currentIndex)
            return;
        currentIndex = index;
        activated(index);
    }

    implicitWidth: Math.max(160, count * 72)
    implicitHeight: UiMetrics.minimumTarget
    opacity: enabled ? 1 : UiMetrics.disabledOpacity
    // Dimmed as one surface, so overlapping parts do not show through each other.
    layer.enabled: opacity < 1

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.role: Accessible.Grouping

    Rectangle {
        id: track
        y: (root.height - height) / 2
        width: root.width
        height: UiMetrics.buttonVisualHeight
        radius: UiMetrics.radius
        color: root.tokens.raised
    }

    HoverHandler {
        id: hover
    }

    // Under the selection, so it stays until the selection slides over it.
    Rectangle {
        id: hoverFill
        objectName: "segment-hover"

        property int shownIndex: 0

        x: segments.x + shownIndex * (root.segmentWidth + segments.spacing)
        y: (root.height - height) / 2
        width: root.segmentWidth
        height: UiMetrics.buttonVisualHeight - root.inset * 2
        radius: UiMetrics.iconRadius
        color: root.tokens.hover
        opacity: root.hoverIndex >= 0 ? 1 : 0

        Binding on shownIndex {
            when: root.hoverIndex >= 0
            value: root.hoverIndex
        }
        Behavior on x {
            enabled: UiMetrics.animate && hoverFill.opacity > 0

            UiNumberMotion {}
        }
        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
    }

    // One pill for the selection, so changing it slides instead of jumping.
    Rectangle {
        objectName: "segment-indicator"
        x: segments.x + root.currentIndex * (root.segmentWidth + segments.spacing)
        y: (root.height - height) / 2
        width: root.segmentWidth
        height: UiMetrics.buttonVisualHeight - root.inset * 2
        radius: UiMetrics.iconRadius
        visible: root.currentIndex >= 0 && root.currentIndex < root.count
        color: root.tokens.action

        Behavior on x {
            enabled: UiMetrics.animate

            UiNumberMotion {
                duration: UiMetrics.layoutDuration
            }
        }
    }

    Row {
        id: segments
        x: root.inset
        width: root.width - root.inset * 2
        height: root.height
        spacing: root.inset

        Repeater {
            id: repeater
            model: root.count

            delegate: Controls.Button {
                id: segment

                required property int index
                readonly property bool selected: index === root.currentIndex

                width: root.segmentWidth
                height: segments.height
                padding: 0
                text: root.labelAt(index)
                Accessible.role: Accessible.RadioButton
                Accessible.name: text
                Accessible.checkable: true
                Accessible.checked: selected

                onClicked: root.select(index)

                function move(step: int): void {
                    const next = Math.max(0, Math.min(root.count - 1, index + step));
                    root.select(next);
                    repeater.itemAt(next)?.forceActiveFocus(Qt.TabFocusReason);
                }

                Keys.onLeftPressed: move(-1)
                Keys.onRightPressed: move(1)

                background: Rectangle {
                    id: pill
                    y: (segment.height - height) / 2
                    width: segment.width
                    height: UiMetrics.buttonVisualHeight - root.inset * 2
                    radius: UiMetrics.iconRadius
                    color: "transparent"

                    UiFocusRing {
                        objectName: "focus-ring"
                        anchors.fill: parent
                        anchors.margins: -4
                        tokens: root.tokens
                        targetRadius: UiMetrics.iconRadius
                        visible: segment.visualFocus
                    }
                }

                UiPointerCursor {
                    objectName: "cursor-handler"
                    enabled: segment.enabled
                }

                contentItem: Item {
                    id: segmentContent

                    readonly property real iconSpace: icon.visible ? icon.width + 6 : 0
                    readonly property color tint: {
                        if (segment.selected)
                            return root.tokens.inverse;
                        return root.hoverIndex === segment.index ? root.tokens.foreground : root.tokens.muted;
                    }

                    implicitWidth: label.implicitWidth + iconSpace
                    implicitHeight: label.implicitHeight

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        UiIcon {
                            id: icon
                            objectName: "segment-icon"
                            anchors.verticalCenter: parent.verticalCenter
                            visible: name !== ""
                            tokens: root.tokens
                            name: root.iconAt(segment.index)
                            iconSize: 14
                            color: segmentContent.tint

                            Behavior on color {
                                enabled: UiMetrics.animate

                                UiColorMotion {}
                            }
                        }
                        UiText {
                            id: label
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, segmentContent.width - segmentContent.iconSpace)
                            tokens: root.tokens
                            variant: "value"
                            text: segment.text
                            color: segmentContent.tint

                            Behavior on color {
                                enabled: UiMetrics.animate

                                UiColorMotion {}
                            }
                        }
                    }
                }
            }
        }
    }
}
