pragma ComponentBehavior: Bound

import QtQuick
import qs.ui.components
import qs.ui.drawers
import "../drawers/IndicatorDrawerLogic.js" as IndicatorDrawerLogic

// Right side status icons. Each icon governs its own visibility. Icons with a
// pane open it in `drawer`; while it is open, scrolling over the strip steps
// through the panes. The slots meet without gaps and the last one reaches
// the screen edge, so the whole strip is a target. A hidden percentage shows
// once the pointer rests on its icon and stays until the pointer leaves the
// strip, so passing over icons never moves them.
Row {
    id: root

    property IndicatorDrawers drawer: null
    readonly property bool drawerOpen: drawer?.open ?? false
    readonly property string activePaneId: drawer?.activePaneId ?? ""
    readonly property string shownPaneId: drawerOpen ? activePaneId : ""
    property point lastPoint: Qt.point(NaN, NaN)
    // Panes of the shown icons, left to right.
    readonly property var paneOrder: {
        const panes = [];
        for (const child of root.children) {
            const icon = child as BarIcon;
            if (icon && icon.visible && icon.paneId !== "" && !panes.includes(icon.paneId))
                panes.push(icon.paneId);
        }
        return panes;
    }

    // The screen X of the first shown icon with this pane.
    function paneCenter(paneId: string): real {
        const icon = root.children.find(child => (child as BarIcon)?.paneId === paneId && child.visible) as BarIcon;
        return icon ? root.centerOf(icon) : NaN;
    }

    function centerOf(icon: BarIcon): real {
        return icon.mapToItem(null, icon.iconCenter, 0).x;
    }

    function iconAt(position: point): BarIcon {
        return root.childAt(position.x, root.height / 2) as BarIcon;
    }

    function activate(icon: BarIcon, touch: bool): void {
        const action = IndicatorDrawerLogic.clickAction(root.drawerOpen, root.activePaneId, icon.paneId);
        if (action === "hide") {
            root.drawer.hide();
        } else if (action === "show") {
            root.drawer.touchOpened = touch;
            root.drawer.keyboardOpened = false;
            if (root.drawer.showPane(icon.paneId, root.centerOf(icon)))
                root.drawer.takeFocus();
        }
    }

    function pointerMoved(position: point): void {
        root.lastPoint = position;
        restTimer.restart();
    }

    function pointerRested(): void {
        const icon = root.iconAt(root.lastPoint);
        if (icon && !root.drawerOpen && icon.revealEnabled)
            percentReveal.enter(icon);
    }

    // Qt on Wayland can report a mouse wheel as a touchpad.
    WheelHandler {
        enabled: root.drawerOpen
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.drawer.scrollPanes(event)
    }

    HoverHandler {
        onPointChanged: {
            if (hovered)
                root.pointerMoved(point.position);
        }
        onHoveredChanged: {
            if (hovered)
                return;
            restTimer.stop();
            root.lastPoint = Qt.point(NaN, NaN);
            percentReveal.leave(percentReveal.current);
        }
    }

    Timer {
        id: restTimer
        interval: 120
        onTriggered: root.pointerRested()
    }

    UiExclusiveGroup {
        id: percentReveal
        hold: 250
    }

    BluetoothIcon {
        id: bluetooth
        paneId: "bluetooth"
        shownPaneId: root.shownPaneId
        onActivated: touch => root.activate(bluetooth, touch)
    }
    NetworkIcon {
        id: network
        paneId: "network"
        shownPaneId: root.shownPaneId
        onActivated: touch => root.activate(network, touch)
    }
    AudioIcon {
        id: output
        paneId: "sound"
        shownPaneId: root.shownPaneId
        revealGroup: percentReveal
        onActivated: touch => root.activate(output, touch)
    }
    AudioIcon {
        id: input
        isSource: true
        paneId: "sound"
        shownPaneId: root.shownPaneId
        revealGroup: percentReveal
        onActivated: touch => root.activate(input, touch)
    }
    BatteryIcon {
        id: battery
        revealGroup: percentReveal
        paneId: "battery"
        shownPaneId: root.shownPaneId
        onActivated: touch => root.activate(battery, touch)
    }
    BarIcon {
        id: controls
        name: "settings"
        paneId: "controls"
        shownPaneId: root.shownPaneId
        trailingPadding: 14
        onActivated: touch => root.activate(controls, touch)
    }
}
