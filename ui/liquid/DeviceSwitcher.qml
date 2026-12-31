pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "../../liquid" as Liquid
import "../../services/AudioLogic.js" as AudioLogic
import "../components" as Components
import "DeviceSwitcherLayout.js" as DeviceSwitcherLayout

// The devices of one direction of sound while a key steps through them. The mark
// leaves the old device as the panel opens, and another press redirects it.
Liquid.LiquidDrawerPane {
    id: root

    required property Liquid.LiquidDrawer drawer
    property alias kind: direction.kind
    // Name of the device in use.
    property string marked: ""
    readonly property int markedIndex: root.indexOf(root.marked)
    // Where along the edge the panel comes from, and where it returns to.
    readonly property real origin: {
        const start = (root.drawer.sceneWidth - root.layout.width) / 2 + root.sizes.padding;
        return start + root.placeOf(root._originIndex).x + root.layout.cell / 2;
    }
    readonly property real originWidth: layout.cell + 2 * sizes.padding
    readonly property var request: ({
            key: AudioLogic.osdKey(root.kind)
        })

    readonly property var sizes: ({
            cell: UiMetrics.minimumTarget,
            gap: UiMetrics.rowGap,
            padding: Theme.surfaceRadius - UiMetrics.cardRadius,
            inset: 58
        })
    readonly property var layout: {
        const widths = direction.devices.map(device => metrics.advanceWidth(direction.label(device)));
        const longest = Math.ceil(Math.max(0, ...widths));
        const available = Math.max(1, drawer.sceneWidth - 2 * drawer.boundsMargin);
        return DeviceSwitcherLayout.devices(direction.devices.length, longest, available, root.sizes);
    }

    property int _originIndex: 0
    // The mark is `_progress` of the way from the device at `_fromIndex` to the
    // marked one. A redirected mark starts at the point where it was.
    property int _fromIndex: 0
    property var _fromPoint: null
    property real _progress: 1
    readonly property var _markPlace: {
        const from = root._fromPoint ?? root.placeOf(root._fromIndex);
        const to = root.placeOf(root.markedIndex);
        return {
            x: from.x + (to.x - from.x) * root._progress,
            y: from.y + (to.y - from.y) * root._progress
        };
    }
    readonly property bool _onScreen: {
        const Phase = Liquid.LiquidContainer.Phase;
        return visible && drawer.phase !== Phase.Closed && drawer.phase !== Phase.Preparing;
    }

    function indexOf(name: string): int {
        return direction.devices.findIndex(device => device.name === name);
    }

    function placeOf(index: int): var {
        return DeviceSwitcherLayout.position(Math.max(0, index), root.layout, root.sizes);
    }

    // Moves the mark from one device to another, starting with the first frame on
    // screen. A mark that is already there continues from where it is.
    function show(from: string, to: string): void {
        const redirected = root._onScreen;
        const point = root._markPlace;
        move.stop();
        root._fromPoint = redirected ? point : null;
        root._fromIndex = root.indexOf(from);
        root._progress = 0;
        root.marked = to;
        move.redirected = redirected;
        if (redirected)
            move.start();
        else
            root._originIndex = root._fromIndex;
    }

    // Makes the marked device the place the panel returns to.
    function aimAtMark(): void {
        root._originIndex = root.markedIndex;
    }

    on_OnScreenChanged: {
        if (_onScreen && _progress === 0)
            move.start();
    }

    paneWidth: layout.width
    paneHeight: layout.height
    Accessible.role: Accessible.AlertMessage
    Accessible.name: direction.output ? "Sound output" : "Sound input"
    Accessible.description: markedIndex < 0 ? "" : direction.label(direction.devices[markedIndex])

    AudioDirection {
        id: direction
    }
    FontMetrics {
        id: metrics
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }

    Components.UiNumberMotion {
        id: move

        // The first move starts gently, because the panel is still opening.
        property bool redirected: false

        target: root
        property: "_progress"
        to: 1
        duration: !UiMetrics.animate ? 0 : redirected ? UiMetrics.controlDuration : UiMetrics.layoutDuration
        easing.bezierCurve: redirected ? UiMetrics.motionCurve : UiMetrics.expansionCurve
    }

    component Names: Repeater {
        id: names

        property color ink

        model: direction.devices

        delegate: Item {
            id: caption

            required property var modelData
            required property int index
            readonly property var place: root.placeOf(index)

            x: place.x
            y: place.y
            width: root.layout.cell
            height: root.sizes.cell

            Components.UiIcon {
                x: 13
                anchors.verticalCenter: parent.verticalCenter
                name: AudioLogic.deviceIcon(caption.modelData, direction.output)
                iconSize: 18
                color: names.ink
            }
            Components.UiText {
                x: 42
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 54
                variant: "title"
                color: names.ink
                text: direction.label(caption.modelData)
            }
        }
    }

    Item {
        x: root.sizes.padding
        y: root.sizes.padding

        Names {
            ink: UiPalette.muted
        }
        // The names are drawn again inside the mark, so they stay readable where
        // its edge crosses them.
        Rectangle {
            id: mark
            objectName: "device-mark"

            visible: root.markedIndex >= 0
            x: root._markPlace.x
            y: root._markPlace.y
            width: root.layout.cell
            height: root.sizes.cell
            radius: UiMetrics.cardRadius
            color: UiPalette.action
            clip: true

            Item {
                x: -mark.x
                y: -mark.y

                Names {
                    ink: UiPalette.inverse
                }
            }
        }
    }
}
