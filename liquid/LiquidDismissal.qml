import QtQuick

// Decides when a drawer opened from the bar closes by itself, and keeps the
// keyboard on it until then. Opened with the pointer, it closes shortly after
// the pointer moves away from it and the bar. While it is open by touch or from
// the keyboard, or a text field in it is used, it takes input across the
// screen, so focus stays and a tap or click outside closes it. The owner closes
// the drawer on `dismissed`.
Item {
    id: root

    required property LiquidDrawerGroup drawer
    // Whether the drawer shows what this closes.
    property bool active: root.drawer.open
    // The pointer is over the bar.
    property bool triggerHovered: false
    // A touchscreen hovers only while touching, so hover never closes these.
    property bool touchOpened: false
    // Cleared once the pointer is over the drawer or the bar, which returns
    // focus to the pointer.
    property bool keyboardOpened: false
    // Leaving closes the drawer only after the pointer has been over it or the
    // bar, so a drawer opened from the keyboard stays.
    property bool pointerVisited: false
    // The drawer shrank away from under a resting pointer. It has not left
    // until it moves, which only a surface under it can tell.
    property bool pointerStranded: false
    readonly property bool pointerNear: root.drawer.pointerInside || root.triggerHovered
    readonly property bool clickCloses: root.active && (root.touchOpened || root.keyboardOpened || root.drawer.typing)
    readonly property bool capturesOutside: root.clickCloses || root.drawer.typing || root.pointerStranded
    // Keeps the drawer open wherever the pointer is, as while a modal such as
    // the power menu is over it.
    property bool held: false
    readonly property bool leaving: {
        const left = root.active && root.pointerVisited && !root.pointerNear && !root.pointerStranded;
        return left && !root.touchOpened && !root.drawer.typing && !root.held;
    }

    signal dismissed

    function openedByPointer(touch: bool): void {
        root.touchOpened = touch;
        root.keyboardOpened = false;
        root.takeFocus();
    }

    function openedFromKeyboard(): void {
        root.touchOpened = false;
        root.keyboardOpened = true;
        root.takeFocus();
    }

    function takeFocus(): void {
        root.drawer.forceActiveFocus();
        root.drawer.grabsKeyboard = true;
        focusRelax.restart();
    }

    // The pointer is at `position`, outside the drawer, in scene coordinates.
    function pointerMoved(position: point): void {
        const from = root.drawer.lastPointer;
        const moved = Math.max(Math.abs(position.x - from.x), Math.abs(position.y - from.y));
        if (moved >= 4)
            root.pointerStranded = false;
    }

    visible: false

    onPointerNearChanged: {
        if (root.pointerNear) {
            root.keyboardOpened = false;
            root.pointerStranded = false;
            if (root.active)
                root.pointerVisited = true;
        } else if (root.active && !root.touchOpened) {
            root.pointerStranded = !root.drawer.covers(root.drawer.lastPointer);
        }
    }
    onActiveChanged: {
        root.pointerVisited = root.active && root.pointerNear;
        if (root.active)
            return;
        root.touchOpened = false;
        root.keyboardOpened = false;
        root.pointerStranded = false;
    }

    Connections {
        target: root.drawer

        // What was typed, such as a password, gets its answer in the drawer,
        // which then waits for the pointer like one opened from the keyboard.
        function onTypingChanged(): void {
            if (root.drawer.typing || !root.active || root.pointerNear || !root.drawer.Window.active)
                return;
            root.pointerVisited = false;
            root.keyboardOpened = true;
        }
    }

    // Exclusive focus withholds pointer input from other surfaces, so the
    // grab only takes focus and then relaxes to on demand.
    Timer {
        id: focusRelax
        interval: 100
        onTriggered: root.drawer.grabsKeyboard = false
    }

    Timer {
        interval: 400
        running: root.leaving
        onTriggered: root.dismissed()
    }
}
