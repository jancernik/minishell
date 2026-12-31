pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "../../liquid" as Liquid
import "../../services/AudioLogic.js" as AudioLogic
import "../components" as Components
import "DeviceSwitcherLayout.js" as DeviceSwitcherLayout

// The devices of one direction of sound while a key steps through them. The mark
// starts on the device in use and moves once it can be seen, so the change is
// visible even after a short press. A ring stays on the device in use.
Liquid.LiquidDrawerPane {
    id: root

    required property Liquid.LiquidDrawer drawer
    property alias kind: direction.kind
    // Names of the device in use when the key went down, and of the one stepped to.
    property string from: ""
    property string picked: ""
    // The mark has reached the picked device and there was time to see it.
    property bool shown: false
    readonly property bool readable: visible && opacity > 0.5 && drawer.open && drawer.settled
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
    readonly property int fromIndex: root.indexOf(root.from)
    readonly property int markedIndex: root.indexOf(root._departed ? root.picked : root.from)

    property bool _departed: false
    // Set before the mark departs, so its first move is animated too.
    property bool _animated: false
    readonly property bool _animate: _animated && UiMetrics.animate
    readonly property bool _arrived: {
        const away = Math.abs(mark.x - mark.place.x) + Math.abs(mark.y - mark.place.y);
        return root._departed && away < 2;
    }

    function indexOf(name: string): int {
        return direction.devices.findIndex(device => device.name === name);
    }

    function show(from: string, picked: string): void {
        if (!root.visible || !root.drawer.open) {
            root._animated = false;
            root._departed = false;
        }
        root.shown = false;
        root.from = from;
        root.picked = picked;
        if (root._arrived)
            sight.restart();
    }

    paneWidth: layout.width
    paneHeight: layout.height
    Accessible.role: Accessible.AlertMessage
    Accessible.name: direction.output ? "Sound output" : "Sound input"
    Accessible.description: {
        const device = direction.devices[root.indexOf(root.picked)];
        return device ? direction.label(device) : "";
    }

    onReadableChanged: {
        if (readable)
            lead.restart();
        else
            lead.stop();
    }
    on_ArrivedChanged: {
        if (root._arrived)
            sight.restart();
        else
            sight.stop();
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
    // Lets the content finish its fade, so the whole move is seen.
    Timer {
        id: lead
        interval: 120
        onTriggered: {
            root._animated = true;
            root._departed = true;
        }
    }
    Timer {
        id: sight
        objectName: "device-sight"
        interval: 150
        onTriggered: root.shown = true
    }

    component Cell: Rectangle {
        property int index: 0
        readonly property var place: DeviceSwitcherLayout.position(Math.max(0, index), root.layout, root.sizes)

        x: place.x
        y: place.y
        width: root.layout.cell
        height: root.sizes.cell
        radius: UiMetrics.cardRadius
    }

    Item {
        x: root.sizes.padding
        y: root.sizes.padding

        Repeater {
            model: direction.devices.length

            delegate: Cell {
                required index
                color: UiPalette.raised
            }
        }
        Cell {
            objectName: "device-ring"
            index: root.fromIndex
            visible: root.fromIndex >= 0
            color: "transparent"
            border.width: 2
            border.color: UiPalette.quiet
        }
        Cell {
            id: mark
            objectName: "device-mark"
            index: root.markedIndex
            visible: root.markedIndex >= 0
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
        }
        Repeater {
            model: direction.devices

            delegate: Cell {
                id: caption

                required property var modelData
                required index
                property color ink: index === root.markedIndex ? UiPalette.inverse : UiPalette.foreground

                objectName: "device-" + index
                color: "transparent"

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
