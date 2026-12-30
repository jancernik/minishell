pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.services
import qs.theme

// The workspaces of one monitor side by side, under their dots in the bar. It
// opens from the key or the dot of the workspace on screen. Left and Right move
// between workspaces, and Enter or a number goes to one. Going to a workspace or
// another monitor in any way closes it.
LiquidDrawerGroup {
    id: root

    property alias triggerHovered: closing.triggerHovered
    readonly property alias dismissal: closing
    // The bar's workspace dots.
    required property var triggers
    readonly property int count: Theme.workspacesPerMonitor
    readonly property int current: triggers.activeIndex
    readonly property bool elsewhere: HyprlandService.focusedMonitorName !== LiquidRegistry.monitorName(liquidSurface)
    readonly property size screenSize: Qt.size(Math.max(1, sceneWidth), Math.max(1, sceneHeight - contactY))
    readonly property real tileWidth: {
        const room = root.sceneWidth * 0.94 - UiMetrics.drawerPadding * 2 - UiMetrics.gap * (root.count - 1);
        return Math.max(UiMetrics.minimumTarget, Math.floor(Math.min(280, room / root.count)));
    }
    readonly property real pictureWidth: tileWidth - UiMetrics.gap * 2
    readonly property real pictureHeight: Math.round(pictureWidth * screenSize.height / screenSize.width)

    function toggleFromKeyboard(): void {
        if (root.open) {
            root.hide();
            return;
        }
        root.reveal();
        closing.openedFromKeyboard();
        tiles.focusTile(root.current);
    }

    function toggleFromPointer(touch: bool): void {
        if (root.open) {
            root.hide();
            return;
        }
        root.reveal();
        closing.openedByPointer(touch);
    }

    function reveal(): void {
        HyprlandService.refreshCoverage();
        root.showPane("workspaces", root.triggers.width / 2);
    }

    function choose(index: int): void {
        if (index < 0 || index >= root.count)
            return;
        root.hide();
        if (index !== root.current)
            HyprlandService.focusWorkspace(root.triggers.workspaceId(index));
    }

    presentationId: "shell-workspaces"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignLeft
    emergeWidth: triggers.width

    onCurrentChanged: root.hide()
    onElsewhereChanged: {
        if (root.elsewhere)
            root.hide();
    }
    Keys.onPressed: event => {
        const number = event.key - Qt.Key_0;
        if (event.modifiers & ~Qt.KeypadModifier || number < 1 || number > root.count)
            return;
        root.choose(number - 1);
        event.accepted = true;
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.presented
        onActivated: root.hide()
    }

    LiquidDismissal {
        id: closing
        drawer: root
        held: LiquidRegistry.anyModalActive
        onDismissed: root.hide()
    }

    LiquidDrawerPane {
        paneId: "workspaces"
        implicitWidth: tiles.width + UiMetrics.drawerPadding * 2
        implicitHeight: tiles.height + UiMetrics.drawerPadding * 2

        Row {
            id: tiles

            function focusTile(index: int): void {
                tileRepeater.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason);
            }

            x: UiMetrics.drawerPadding
            y: UiMetrics.drawerPadding
            spacing: UiMetrics.gap

            Repeater {
                id: tileRepeater
                model: root.count

                delegate: WorkspaceTile {
                    required property int index

                    workspaceId: root.triggers.workspaceId(index)
                    number: index + 1
                    current: index === root.current
                    pictures: root.presented
                    pictureHeight: root.pictureHeight
                    width: root.tileWidth
                    onClicked: root.choose(index)
                    Keys.onLeftPressed: tiles.focusTile(Math.max(0, index - 1))
                    Keys.onRightPressed: tiles.focusTile(Math.min(root.count - 1, index + 1))
                    Keys.onReturnPressed: root.choose(index)
                    Keys.onEnterPressed: root.choose(index)
                }
            }
        }
    }
}
