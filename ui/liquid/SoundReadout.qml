pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.services
import qs.theme
import "../../liquid" as Liquid
import "../../services/AudioLogic.js" as AudioLogic
import "../components" as Components
import "SoundReadoutLayout.js" as SoundReadoutLayout

// The level and the devices of one direction of sound. A request shows one of
// the two parts. Pointing at the readout opens the other one above it, and the
// part that was there stays where it is on screen.
Liquid.LiquidDrawerPane {
    id: root

    required property Liquid.LiquidDrawer drawer
    property alias kind: direction.kind
    // The part at the screen edge, "level" or "devices".
    property string part: "level"
    property bool expanded: false
    // The pointer is using the readout.
    readonly property bool engaged: level.pressed || (expanded && hover.hovered)
    readonly property bool showsLevel: part === "level" || expanded
    readonly property bool showsDevices: part === "devices" || expanded
    readonly property var request: {
        const levelKey = direction.output ? "volume" : "microphone";
        return {
            key: AudioLogic.osdKey(root.part === "level" ? levelKey : root.kind)
        };
    }

    readonly property var sizes: ({
            cell: UiMetrics.minimumTarget,
            gap: UiMetrics.rowGap,
            padding: Theme.surfaceRadius - UiMetrics.cardRadius,
            inset: 58
        })
    readonly property real availableWidth: Math.max(1, drawer.sceneWidth - 2 * drawer.boundsMargin)
    readonly property var layout: {
        const widths = direction.devices.map(device => metrics.advanceWidth(direction.label(device)));
        const longest = Math.ceil(Math.max(0, ...widths));
        return SoundReadoutLayout.devices(direction.devices.length, longest, root.availableWidth, root.sizes);
    }
    readonly property string markedName: {
        return SoundPicker.kind === root.kind ? SoundPicker.name : direction.chosenNode?.name ?? "";
    }
    readonly property int markedIndex: direction.devices.findIndex(device => device.name === root.markedName)

    // The panel's inner bottom edge on screen, which stays still in a resize.
    readonly property real _floor: drawer.resolvedContentHeight - drawer.contentShift.y - sizes.padding
    // The panel's sides, so the level is as wide as the panel at every moment.
    readonly property bool _resizing: drawer.phase === Liquid.LiquidContainer.Phase.Switching
    readonly property real _left: _resizing ? drawer.currentRect.x - drawer.contentRect.x - drawer.contentShift.x : 0
    readonly property real _width: _resizing ? drawer.currentRect.width : drawer.resolvedContentWidth
    readonly property bool _animate: visible && drawer.settled && UiMetrics.animate

    // Shows `part`. An opened readout already shows both and keeps its order.
    function present(part: string): void {
        if (!root.expanded || !root.visible)
            root.part = part;
    }

    paneWidth: showsDevices ? layout.width : SoundReadoutLayout.levelPanelWidth(layout.width, availableWidth)
    paneHeight: {
        const parts = (showsLevel ? [sizes.cell] : []).concat(showsDevices ? [layout.height] : []);
        return parts.reduce((sum, height) => sum + height, 2 * sizes.padding + (parts.length - 1) * UiMetrics.gap);
    }
    Accessible.role: Accessible.Grouping
    Accessible.name: direction.output ? "Sound output" : "Sound input"
    Accessible.description: {
        const device = root.markedIndex < 0 ? "" : direction.label(direction.devices[root.markedIndex]) + ", ";
        return device + direction.percent + (direction.muted ? ", muted" : "");
    }

    onVisibleChanged: {
        if (!visible)
            root.expanded = false;
    }

    AudioDirection {
        id: direction
    }
    FontMetrics {
        id: metrics
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }

    // The panel can come up under a resting pointer, so only one that moves
    // opens the other part.
    HoverHandler {
        id: hover
        property point entered: Qt.point(0, 0)

        onHoveredChanged: {
            if (hovered)
                entered = point.scenePosition;
        }
        onPointChanged: {
            const position = point.scenePosition;
            const moved = Math.hypot(position.x - entered.x, position.y - entered.y) > 4;
            if (hovered && moved && root.drawer.open && root.drawer.settled)
                root.expanded = true;
        }
    }
    WheelHandler {
        property real turned: 0

        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            turned += event.angleDelta.y;
            const steps = Math.trunc(turned / 120);
            turned -= steps * 120;
            if (steps !== 0)
                AudioService.adjust(root.kind, Math.max(-100, Math.min(100, steps * 5)));
        }
    }

    Components.UiLevelBar {
        id: level
        objectName: "sound-level"
        x: root._left + root.sizes.padding
        y: root._floor - height - (root.part === "devices" ? root.layout.height + UiMetrics.gap : 0)
        width: root._width - 2 * root.sizes.padding
        height: root.sizes.cell
        visible: opacity > 0
        enabled: root.showsLevel
        opacity: root.showsLevel ? 1 : 0
        value: direction.percent
        muted: direction.muted
        animated: root._animate
        iconName: direction.iconName
        iconLabel: (direction.muted ? "Unmute " : "Mute ") + root.kind
        accessibleName: direction.output ? "Output volume" : "Input volume"
        onMoved: value => AudioService.setVolume(root.kind, value / 100)
        onIconClicked: AudioService.toggleMute(root.kind)
        // Touch has no pointer to point with.
        onPressedChanged: {
            if (pressed)
                root.expanded = true;
        }

        Behavior on opacity {
            enabled: root._animate

            Components.UiNumberMotion {}
        }
    }

    Item {
        objectName: "sound-devices"
        x: root.sizes.padding
        y: root._floor - height - (root.part === "level" ? root.sizes.cell + UiMetrics.gap : 0)
        width: root.layout.width - 2 * root.sizes.padding
        height: root.layout.height
        visible: opacity > 0
        enabled: root.showsDevices
        opacity: root.showsDevices ? 1 : 0

        Behavior on opacity {
            enabled: root._animate

            Components.UiNumberMotion {}
        }

        Repeater {
            model: direction.devices

            delegate: Controls.AbstractButton {
                id: cell

                required property var modelData
                required property int index
                readonly property var place: SoundReadoutLayout.position(index, root.layout, root.sizes)

                objectName: "sound-device-" + index
                x: place.x
                y: place.y
                width: root.layout.cell
                height: root.sizes.cell
                focusPolicy: Qt.NoFocus
                Accessible.role: Accessible.RadioButton
                Accessible.name: direction.label(modelData)
                Accessible.checked: index === root.markedIndex
                onClicked: {
                    SoundPicker.cancel();
                    AudioService.choose(root.kind, modelData.name);
                }
                background: Rectangle {
                    radius: UiMetrics.cardRadius
                    color: cell.hovered ? UiPalette.hover : UiPalette.raised

                    Behavior on color {
                        enabled: root._animate

                        Components.UiColorMotion {}
                    }
                }

                Components.UiPointerCursor {}
            }
        }

        // One mark slides between the devices, below their names.
        Rectangle {
            readonly property int index: Math.max(0, root.markedIndex)
            readonly property var place: SoundReadoutLayout.position(index, root.layout, root.sizes)

            objectName: "sound-mark"
            visible: root.markedIndex >= 0
            x: place.x
            y: place.y
            width: root.layout.cell
            height: root.sizes.cell
            radius: UiMetrics.cardRadius
            color: UiPalette.action

            Behavior on x {
                enabled: root._animate

                Components.UiNumberMotion {
                    duration: UiMetrics.layoutDuration
                }
            }
            Behavior on y {
                enabled: root._animate

                Components.UiNumberMotion {
                    duration: UiMetrics.layoutDuration
                }
            }
            Behavior on width {
                enabled: root._animate

                Components.UiNumberMotion {
                    duration: UiMetrics.layoutDuration
                }
            }
        }

        Repeater {
            model: direction.devices

            delegate: Item {
                id: caption

                required property var modelData
                required property int index
                readonly property var place: SoundReadoutLayout.position(index, root.layout, root.sizes)
                property color ink: index === root.markedIndex ? UiPalette.inverse : UiPalette.foreground

                x: place.x
                y: place.y
                width: root.layout.cell
                height: root.sizes.cell

                Behavior on ink {
                    enabled: root._animate

                    Components.UiColorMotion {}
                }

                Components.UiIcon {
                    x: 13
                    anchors.verticalCenter: parent.verticalCenter
                    name: AudioLogic.deviceIcon(caption.modelData, direction.output)
                    iconSize: 18
                    color: caption.ink
                }
                Components.UiText {
                    x: 42
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 54
                    variant: "title"
                    color: caption.ink
                    text: direction.label(caption.modelData)
                }
            }
        }
    }
}
