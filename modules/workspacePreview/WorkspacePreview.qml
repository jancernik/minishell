pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.modules.workspacePreview.services
import qs.services
import qs.theme

// The workspaces of one monitor side by side, under their dots in the bar. It
// opens from the key or the dot of the workspace on screen. Left and Right move
// between workspaces, and Enter or a number goes to one. Going to a workspace or
// another monitor in any way closes it. A picture chosen here grows into its
// workspace, in place of Hyprland's own animation, and the panel stays as it is
// until the picture hides it.
LiquidDrawerGroup {
    id: root

    property alias triggerHovered: closing.triggerHovered
    readonly property alias dismissal: closing
    // The monitor's MonitorWorkspaces.
    required property var workspaces
    // The width of their dots at the bar's left end, or 0 without them.
    property real dotsWidth: 0
    // The area windows can use, for a picture that grows into its workspace.
    required property Item stage
    // The same area below the panels, for a picture of the workspace being left.
    required property Item cover
    readonly property int count: Theme.workspacesPerMonitor
    readonly property int current: workspaces.activeIndex
    readonly property string monitorName: LiquidRegistry.monitorName(liquidSurface)
    // Not over a fullscreen window, which covers the stage.
    readonly property bool grows: {
        const possible = UiMetrics.animate && PreviewService.workspaceAnimation !== null;
        return possible && !HyprlandService.monitorCovered(root.monitorName);
    }
    // Whether the pictures follow their windows while the preview is open.
    property bool livePictures: false
    readonly property bool live: root.livePictures && root.open
    // The picture grows into a workspace with a fullscreen window, which would hide
    // the chrome surface on its usual layer.
    readonly property bool growsToFullscreen: {
        const destination = growth.heading < 0 ? 0 : root.workspaces.workspaceId(growth.heading);
        return PreviewService.windows.some(window => window.workspace === destination && window.fullscreen);
    }
    readonly property bool special: HyprlandService.specialMonitors.includes(monitorName)
    readonly property bool elsewhere: HyprlandService.focusedMonitorName !== monitorName
    // The monitor's own size. The surface has none while it is mapped anew to come
    // above a fullscreen window.
    readonly property size monitorSize: {
        const screen = root.liquidSurface?.modelData;
        return Qt.size(Math.max(1, screen?.width ?? 0), Math.max(1, screen?.height ?? 0));
    }
    readonly property size screenSize: Qt.size(monitorSize.width, Math.max(1, monitorSize.height - stage.y))
    readonly property real tileWidth: {
        const room = root.monitorSize.width * 0.94 - UiMetrics.drawerPadding * 2 - UiMetrics.gap * (root.count - 1);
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
        PreviewService.refreshStyle();
        WallpaperService.refresh();
        root.showPane("workspaces", root.dotsWidth > 0 ? root.dotsWidth / 2 : NaN);
    }

    function choose(index: int): void {
        if (index < 0 || index >= root.count)
            return;
        const tile = tileRepeater.itemAt(index) as WorkspaceTile;
        const undecided = growth.heading < 0 || growth.pending;
        if (index === root.current && !root.workspaces.away && undecided)
            growth.cancel();
        else if (index !== growth.heading && root.grows)
            // A workspace without a number has no picture for the cover.
            growth.go(index, !root.workspaces.away);
        else if (index !== growth.heading)
            HyprlandService.focusWorkspace(tile.workspaceId);
        root.hide();
    }

    // A window on a hidden workspace draws only when it is let to. Hyprland does
    // not take this back when the preview closes, but at the next change of
    // workspace. Until then the windows get no frames, so most stay still.
    function wakeWindows(): void {
        if (!root.live)
            return;
        const first = root.workspaces.workspaceId(0);
        const here = window => window.workspace >= first && window.workspace < first + root.count;
        const asleep = window => !window.shown && !window.fullscreen && window.pictured;
        const hidden = PreviewService.windows.filter(window => here(window) && asleep(window));
        PreviewService.wakeWindows(hidden.map(window => window.address));
    }

    presentationId: "shell-workspaces"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignLeft
    emergeWidth: dotsWidth > 0 ? dotsWidth : 72
    lingers: growth.heading >= 0

    onOpenChanged: PreviewService.takeWorkspaceKeys(root, root.open)
    onLiveChanged: root.wakeWindows()
    onCurrentChanged: root.hide()
    onElsewhereChanged: {
        if (!root.elsewhere)
            return;
        growth.cancel();
        root.hide();
    }
    onSpecialChanged: {
        if (root.special)
            root.hide();
    }
    Component.onDestruction: {
        if (root.open)
            PreviewService?.takeWorkspaceKeys(root, false);
    }
    Keys.onPressed: event => {
        const number = event.key - Qt.Key_0;
        if (event.modifiers & ~Qt.KeypadModifier || number < 1 || number > root.count)
            return;
        root.choose(number - 1);
        event.accepted = true;
    }

    Connections {
        target: PreviewService
        enabled: root.live

        function onWindowsSuspended(): void {
            root.wakeWindows();
        }
    }

    Connections {
        target: PreviewService
        enabled: !root.elsewhere

        function onWorkspaceKeyPressed(number: int): void {
            if (root.open || growth.pending)
                root.choose(number - 1);
            else if (number - 1 === root.current)
                root.toggleFromKeyboard();
            else if (number <= root.count)
                HyprlandService.focusWorkspace(root.workspaces.workspaceId(number - 1));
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

    Connections {
        target: root.workspaces

        // Going to a workspace without a number leaves the index as it was.
        function onAwayChanged(): void {
            if (!root.workspaces.away)
                return;
            growth.letGo();
            root.hide();
        }
    }

    WorkspaceBackdrop {
        id: wallpaper
        image: WallpaperService.imageFor(root.monitorName)
        screenSize: root.monitorSize
        barHeight: root.stage.y
        detailed: root.presented || growth.active || tiles.growing
    }

    WorkspaceGrowth {
        id: growth
        current: root.current
        tiles: tileRepeater
        cover: coverPicture
        onSwitchRequested: index => PreviewService.switchInstantly(root.workspaces.workspaceId(index))
        onArrived: root.vanish()
    }

    WorkspacePicture {
        id: coverPicture

        readonly property int workspaceId: root.workspaces.workspaceId(growth.active ? growth.leaving : root.current)

        parent: root.cover
        anchors.fill: parent
        opacity: growth.coverOpacity
        // Leaves the bar's own corners in view.
        radius: ScreenShape.radius
        live: growth.preparing
        backdrop: wallpaper
        windows: {
            const needed = root.presented && root.grows || growth.active;
            return needed ? PreviewService.windows.filter(window => window.workspace === workspaceId) : [];
        }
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

                    workspaceId: root.workspaces.workspaceId(index)
                    number: index + 1
                    current: index === (root.lingering ? growth.leaving : root.current)
                    pictures: root.presented
                    live: root.live
                    pictureHeight: root.pictureHeight
                    backdrop: wallpaper
                    stage: root.stage
                    width: root.tileWidth
                    onClicked: root.choose(index)
                    onCovered: growth.hidden(index)
                    onFinished: growth.finished(index)
                    Keys.onLeftPressed: tiles.focusTile(Math.max(0, index - 1))
                    Keys.onRightPressed: tiles.focusTile(Math.min(root.count - 1, index + 1))
                    Keys.onReturnPressed: root.choose(index)
                    Keys.onEnterPressed: root.choose(index)
                }
            }
        }
    }
}
