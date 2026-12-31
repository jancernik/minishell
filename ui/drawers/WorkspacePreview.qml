pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.services
import qs.theme

// The workspaces of one monitor side by side, under their dots in the bar. It
// opens from the key or the dot of the workspace on screen. Left and Right move
// between workspaces, and Enter or a number goes to one. Going to a workspace or
// another monitor in any way closes it. A picture chosen here grows into its
// workspace, in place of Hyprland's own animation.
LiquidDrawerGroup {
    id: root

    property alias triggerHovered: closing.triggerHovered
    readonly property alias dismissal: closing
    // The bar's workspace dots.
    required property var triggers
    // The area windows can use, for a picture that grows into its workspace.
    required property Item stage
    readonly property int count: Theme.workspacesPerMonitor
    readonly property int current: triggers.activeIndex
    readonly property string monitorName: LiquidRegistry.monitorName(liquidSurface)
    // Not over a fullscreen window, which covers the stage.
    readonly property bool grows: {
        const possible = UiMetrics.animate && HyprlandService.workspaceAnimation !== null;
        return possible && !HyprlandService.monitorCovered(root.monitorName);
    }
    readonly property bool elsewhere: HyprlandService.focusedMonitorName !== monitorName
    readonly property size screenSize: Qt.size(Math.max(1, sceneWidth), Math.max(1, stage.height))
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
        tileRepeater.itemAt(root.current)?.forceActiveFocus(Qt.MouseFocusReason);
    }

    function reveal(): void {
        HyprlandService.refreshCoverage();
        HyprlandService.refreshStyle();
        WallpaperService.refresh();
        root.showPane("workspaces", root.triggers.width / 2);
    }

    // The workspace at `arrived` is on screen now, or -1 as the focus went to
    // another monitor.
    function leave(arrived: int): void {
        root.hide();
        for (let index = 0; index < root.count; index++)
            (tileRepeater.itemAt(index) as WorkspaceTile)?.follow(index === arrived);
    }

    function choose(index: int): void {
        if (index < 0 || index >= root.count)
            return;
        const tile = tileRepeater.itemAt(index) as WorkspaceTile;
        const here = index === root.current && !root.triggers.away;
        if (!here && root.grows)
            tile.grow();
        else if (!here)
            HyprlandService.focusWorkspace(tile.workspaceId);
        root.hide();
    }

    presentationId: "shell-workspaces"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignLeft
    emergeWidth: triggers.width

    onOpenChanged: HyprlandService.takeWorkspaceKeys(root.open)
    onCurrentChanged: root.leave(root.current)
    onElsewhereChanged: {
        if (root.elsewhere)
            root.leave(-1);
    }
    Keys.onPressed: event => {
        const number = event.key - Qt.Key_0;
        if (event.modifiers & ~Qt.KeypadModifier || number < 1 || number > root.count)
            return;
        root.choose(number - 1);
        event.accepted = true;
    }

    Connections {
        target: HyprlandService
        enabled: !root.elsewhere

        function onWorkspaceKeyPressed(number: int): void {
            if (root.open)
                root.choose(number - 1);
            else if (number - 1 === root.current)
                root.toggleFromKeyboard();
            else if (number <= root.count)
                HyprlandService.focusWorkspace(root.triggers.workspaceId(number - 1));
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.open
        onActivated: root.hide()
    }

    // Hyprland says nothing when two windows change places or one is resized.
    Timer {
        interval: 500
        repeat: true
        running: root.open
        onTriggered: HyprlandService.refreshCoverage()
    }

    WorkspaceBackdrop {
        id: wallpaper
        image: WallpaperService.imageFor(root.monitorName)
        screenSize: Qt.size(Math.max(1, root.sceneWidth), Math.max(1, root.sceneHeight))
        barHeight: root.stage.y
        detailed: root.presented || tiles.growing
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

            readonly property bool growing: children.some(tile => tile.growing === true)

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
                    backdrop: wallpaper
                    stage: root.stage
                    width: root.tileWidth
                    onClicked: root.choose(index)
                    onCovered: HyprlandService.switchInstantly(workspaceId)
                    Keys.onLeftPressed: tiles.focusTile(Math.max(0, index - 1))
                    Keys.onRightPressed: tiles.focusTile(Math.min(root.count - 1, index + 1))
                    Keys.onReturnPressed: root.choose(index)
                    Keys.onEnterPressed: root.choose(index)
                }
            }
        }
    }
}
