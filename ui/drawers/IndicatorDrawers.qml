pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.services
import "../../services/AudioLogic.js" as AudioLogic
import "IndicatorDrawerLogic.js" as IndicatorDrawerLogic

// The bar indicators' drawers: one linked group in the screen's top-right
// corner, one pane per indicator view. It closes from its indicator, from
// Escape, or shortly after the pointer leaves both the drawer and the bar.
// Opened by touch, it closes from a tap outside it. Opened from the keyboard
// or a click, it takes keyboard focus; Left and Right, when no control uses
// them, and Ctrl+Tab step through the panes in the bar's order, and so does
// scrolling over a pane's title or the bar's indicators. A pane lists
// the OSD keys it shows in `osdKeys`; they are withheld while that pane is up.
LiquidDrawerGroup {
    id: root

    // Set by the bar while the pointer is over it.
    property bool triggerHovered: false
    // A touchscreen hovers only while touching, so hover never closes these.
    property bool touchOpened: false
    // Cleared once the pointer is over the drawer or the bar, which returns
    // focus to the pointer.
    property bool keyboardOpened: false
    // The chrome takes input across the screen, so a tap or click outside
    // closes the drawer. With the pointer always over the chrome, Hyprland
    // also keeps keyboard focus on it.
    readonly property bool capturesOutside: open && (touchOpened || keyboardOpened || typing)
    // The bar's status icons: `paneOrder` and `paneCenter(paneId)`.
    property var triggers: null
    property string lastPaneId: ""
    // Shown by a toggle before any pane has been.
    property string defaultPaneId: "controls"
    // Wheel travel towards the next pane step.
    property real wheelTravel: 0

    function centerOf(paneId: string): real {
        return root.triggers?.paneCenter(paneId) ?? NaN;
    }

    function showFromKeyboard(paneId: string): bool {
        root.touchOpened = false;
        if (!root.showPane(paneId, root.centerOf(paneId)))
            return false;
        root.keyboardOpened = true;
        root.takeFocus();
        return true;
    }

    // Opened from a click too, so the arrow keys step panes at once.
    function takeFocus(): void {
        root.forceActiveFocus();
        root.grabsKeyboard = true;
        focusRelax.restart();
    }

    // An empty `paneId` toggles the drawer on its last pane.
    function toggleFromKeyboard(paneId: string): bool {
        const order = root.triggers?.paneOrder ?? [];
        const remembered = [root.lastPaneId, root.defaultPaneId].find(pane => order.includes(pane));
        const target = paneId || (remembered ?? order[0] ?? "");
        if (root.open && (paneId === "" || root.activePaneId === paneId)) {
            root.hide();
            return true;
        }
        return target !== "" && root.showFromKeyboard(target);
    }

    // One spin of the wheel or one touchpad swipe steps once: after a step,
    // scrolling waits for a pause, momentum included.
    function scrollPanes(event: var): void {
        if (scrollPause.running) {
            scrollPause.restart();
            return;
        }
        const angle = event.angleDelta;
        const delta = Math.abs(angle.x) > Math.abs(angle.y) ? angle.x : angle.y;
        const move = IndicatorDrawerLogic.wheelStep(root.wheelTravel, delta);
        root.wheelTravel = move.travel;
        if (move.steps === 0)
            return;
        scrollPause.restart();
        root.step(move.steps);
    }

    function step(delta: int): void {
        const next = IndicatorDrawerLogic.stepPane(root.triggers?.paneOrder, root.activePaneId, delta);
        if (next !== "" && next !== root.activePaneId) {
            root.showPane(next, root.centerOf(next));
            root.forceActiveFocus();
        }
    }
    readonly property bool pointerNear: pointerInside || triggerHovered
    // Leaving closes the drawer only after the pointer has been over it or the
    // indicators, so a drawer opened from the keyboard stays.
    property bool pointerVisited: false
    readonly property bool pointerLeft: root.pointerVisited && !root.pointerNear
    readonly property string osdOwner: presentationId + "@" + LiquidRegistry.monitorName(liquidSurface)
    readonly property var withheldOsdKeys: presented ? (paneFor(activePaneId)?.osdKeys ?? []) : []

    onWithheldOsdKeysChanged: OsdService.withhold(osdOwner, withheldOsdKeys)
    onPointerNearChanged: {
        if (root.pointerNear)
            root.keyboardOpened = false;
        if (root.pointerNear && root.presented)
            root.pointerVisited = true;
    }
    // What was typed, such as a password, gets its answer here, so the drawer
    // then waits for the pointer like one opened from the keyboard.
    onTypingChanged: {
        if (root.typing || !root.open || root.pointerNear || !root.Window.active)
            return;
        root.pointerVisited = false;
        root.keyboardOpened = true;
    }
    onPresentedChanged: root.pointerVisited = root.presented && root.pointerNear
    onActivePaneIdChanged: {
        if (root.activePaneId !== "")
            root.lastPaneId = root.activePaneId;
    }
    Keys.onLeftPressed: root.step(-1)
    Keys.onRightPressed: root.step(1)
    onOpenChanged: {
        if (root.open)
            return;
        root.touchOpened = false;
        root.keyboardOpened = false;
    }
    Component.onDestruction: OsdService.withhold(osdOwner, [])

    presentationId: "shell-indicators"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignRight
    // The width of one indicator.
    emergeWidth: 40

    Shortcut {
        sequence: "Escape"
        enabled: root.presented
        onActivated: root.hide()
    }

    Shortcut {
        sequence: "Ctrl+Tab"
        enabled: root.open
        onActivated: root.step(1)
    }

    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        enabled: root.open
        onActivated: root.step(-1)
    }

    // Exclusive focus withholds pointer input from other surfaces, so the
    // grab only takes focus and then relaxes to on demand.
    Timer {
        id: focusRelax
        interval: 100
        onTriggered: root.grabsKeyboard = false
    }

    Timer {
        id: scrollPause
        interval: 150
    }

    // A modal over the drawer, such as the power menu, holds it open, so it is
    // still there when the modal closes.
    Timer {
        interval: 400
        running: root.open && !root.touchOpened && !root.typing && root.pointerLeft && !LiquidRegistry.anyModalActive
        onTriggered: root.hide()
    }

    LiquidDrawerPane {
        paneId: "bluetooth"
        implicitWidth: bluetooth.implicitWidth
        implicitHeight: bluetooth.implicitHeight

        BluetoothPane {
            id: bluetooth
            anchors.fill: parent
            headerScrolls: true
            onHeaderScrolled: event => root.scrollPanes(event)
            owner: root.osdOwner
            active: root.presented && root.activePaneId === "bluetooth"
        }
    }

    LiquidDrawerPane {
        paneId: "network"
        implicitWidth: network.implicitWidth
        implicitHeight: network.implicitHeight

        NetworkPane {
            id: network
            anchors.fill: parent
            headerScrolls: true
            onHeaderScrolled: event => root.scrollPanes(event)
            owner: root.osdOwner
            active: root.presented && root.activePaneId === "network"
        }
    }

    LiquidDrawerPane {
        paneId: "battery"
        implicitWidth: battery.implicitWidth
        implicitHeight: battery.implicitHeight

        BatteryPane {
            id: battery
            anchors.fill: parent
            headerScrolls: true
            onHeaderScrolled: event => root.scrollPanes(event)
            owner: root.osdOwner
            active: root.presented && root.activePaneId === "battery"
        }
    }

    LiquidDrawerPane {
        paneId: "controls"
        readonly property var osdKeys: controls.osdKeys
        implicitWidth: controls.implicitWidth
        implicitHeight: controls.implicitHeight

        ControlsPane {
            id: controls
            anchors.fill: parent
            headerScrolls: true
            onHeaderScrolled: event => root.scrollPanes(event)
            owner: root.osdOwner
            active: root.presented && root.activePaneId === "controls"
            onDismissRequested: root.hide()
            onPowerRequested: LiquidRegistry.show("power", LiquidRegistry.monitorName(root.liquidSurface))
        }
    }

    LiquidDrawerPane {
        paneId: "sound"
        readonly property var osdKeys: AudioLogic.osdKeys()
        implicitWidth: sound.implicitWidth
        implicitHeight: sound.implicitHeight

        SoundPane {
            id: sound
            anchors.fill: parent
            headerScrolls: true
            onHeaderScrolled: event => root.scrollPanes(event)
        }
    }
}
