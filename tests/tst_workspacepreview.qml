pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import qs.services
import qs.theme
import "../liquid"
import "../ui/drawers"

TestCase {
    id: suite
    name: "WorkspacePreview"
    when: windowShown
    visible: true
    width: 1920
    height: 1080

    property var preview: null

    Item {
        id: usable
        y: 40
        width: 1920
        height: 1040
    }
    Item {
        id: below
        anchors.fill: usable
    }
    QtObject {
        id: dots

        property int activeIndex: 0
        property bool away: false
        property int width: 150

        function workspaceId(index: int): int {
            return index + 6;
        }
    }
    QtObject {
        id: surface

        readonly property string monitorName: "A"
        property int width: 1920
        property int height: 1080
        readonly property var modelData: ({
                width: 1920,
                height: 1080
            })

        function activatePresentation(_presentation: var): void {
        }
    }

    Component {
        id: previewComponent

        WorkspacePreview {
            triggers: dots
            stage: usable
            cover: below
            liquidSurface: surface
        }
    }

    function window(address: string, workspace: int, more: var): var {
        return Object.assign({
            address: address,
            title: address,
            workspace: workspace,
            fullscreen: false,
            latest: true,
            shown: workspace === 6,
            pictured: true,
            x: 0,
            y: 0,
            width: 1,
            height: 1
        }, more);
    }

    // What Hyprland does once it is told to go to a workspace.
    function arrive(index: int): void {
        dots.away = false;
        dots.activeIndex = index;
    }

    function items(parent: Item, type: string): var {
        let found = [];
        for (const child of parent.children) {
            if (child.toString().startsWith(type))
                found.push(child);
            found = found.concat(items(child, type));
        }
        return found;
    }

    function init() {
        Theme.liquidMotionDuration = 160;
        Theme.workspaceLivePreviews = false;
        HyprlandService.focusedMonitorName = "A";
        HyprlandService.specialMonitors = [];
        HyprlandService.workspaceAnimation = {};
        HyprlandService.covered = false;
        HyprlandService.windows = [window("0xa", 6), window("0xb", 8)];
        HyprlandService.switches = [];
        HyprlandService.plainSwitches = [];
        HyprlandService.keyOwners = [];
        HyprlandService.woken = [];
        WallpaperService.image = "";
        surface.width = 1920;
        dots.activeIndex = 0;
        dots.away = false;
        preview = createTemporaryObject(previewComponent, suite);
        preview.toggleFromKeyboard();
        tryCompare(preview, "phase", LiquidContainer.Phase.Open);
    }

    function test_aChoiceSwitchesUnderThePictureAndLeavesNothing() {
        const panel = preview.currentRect.height;
        preview.choose(2);
        verify(!preview.open);
        tryCompare(HyprlandService, "switches", [8]);
        verify(preview.lingering);
        arrive(2);
        wait(60);
        compare(preview.currentRect.height, panel);
        verify(!preview.growsToFullscreen);
        tryCompare(preview, "lingering", false);
        verify(!preview.presented);
        tryVerify(() => items(usable, "WorkspacePicture").length === 0);
        compare(items(below, "WorkspacePicture")[0].opacity, 0);
        compare(HyprlandService.switches, [8]);
        compare(HyprlandService.plainSwitches, []);
    }

    function test_aFullscreenWindowIsReachedAtOnceAboveIt() {
        HyprlandService.windows = [window("0xa", 6), window("0xb", 8, {
                fullscreen: true
            })];
        verify(!preview.growsToFullscreen);
        Theme.liquidMotionDuration = 1000;
        preview.choose(2);
        verify(preview.growsToFullscreen);
        tryCompare(HyprlandService, "switches", [8], 300);
        arrive(2);
        tryCompare(preview, "presented", false);
        verify(!preview.growsToFullscreen);
    }

    function test_anUnreadableWallpaperDoesNotHoldUpTheSwitch() {
        WallpaperService.image = Qt.resolvedUrl("no-such-wallpaper.png");
        wait(50);
        Theme.liquidMotionDuration = 1000;
        preview.choose(2);
        tryCompare(HyprlandService, "switches", [8], 300);
    }

    // `leaves` is how the choice is taken back before Hyprland is told of it.
    function test_aChoiceCanBeTakenBack_data() {
        return [
            {
                tag: "with the key of the workspace on screen",
                leaves: () => HyprlandService.workspaceKeyPressed(1)
            },
            {
                tag: "in the preview opened again",
                leaves: () => {
                    preview.toggleFromKeyboard();
                    preview.choose(0);
                }
            },
            {
                tag: "by going to another monitor",
                leaves: () => HyprlandService.focusedMonitorName = "B"
            },
            {
                tag: "by going to a workspace without a number",
                leaves: () => dots.away = true
            }
        ];
    }

    function test_aChoiceCanBeTakenBack(data) {
        preview.choose(2);
        data.leaves();
        wait(300);
        compare(HyprlandService.switches, []);
        compare(HyprlandService.plainSwitches, []);
        verify(!preview.open);
        tryCompare(preview, "presented", false);
        tryVerify(() => items(usable, "WorkspacePicture").length === 0);
    }

    function test_goingBackAfterTheSwitchIsAskedForGoesBack() {
        preview.choose(2);
        tryCompare(HyprlandService, "switches", [8]);
        preview.choose(0);
        tryCompare(HyprlandService, "switches", [8, 6]);
    }

    function test_choosingTheSameAgainChangesNothing() {
        preview.choose(2);
        preview.choose(2);
        tryCompare(HyprlandService, "switches", [8]);
        arrive(2);
        preview.choose(2);
        tryCompare(preview, "presented", false);
        compare(HyprlandService.switches, [8]);
    }

    function test_leavingClosesIt_data() {
        return [
            {
                tag: "another workspace",
                leaves: () => dots.activeIndex = 3
            },
            {
                tag: "a workspace without a number",
                leaves: () => dots.away = true
            },
            {
                tag: "a special workspace",
                leaves: () => HyprlandService.specialMonitors = ["A"]
            },
            {
                tag: "another monitor",
                leaves: () => HyprlandService.focusedMonitorName = "B"
            }
        ];
    }

    function test_leavingClosesIt(data) {
        HyprlandService.specialMonitors = ["B"];
        verify(preview.open);
        data.leaves();
        verify(!preview.open);
        compare(HyprlandService.switches, []);
    }

    function test_fromAWorkspaceWithoutANumberTheSwitchWaitsForThePicture() {
        preview.hide();
        dots.away = true;
        preview.toggleFromKeyboard();
        tryCompare(preview, "phase", LiquidContainer.Phase.Open);
        preview.choose(0);
        wait(100);
        compare(HyprlandService.switches, []);
        tryCompare(HyprlandService, "switches", [6]);
        arrive(0);
        tryCompare(preview, "presented", false);
    }

    function test_withoutAnAnimationItSwitchesInTheOrdinaryWay_data() {
        return [
            {
                tag: "none in Hyprland",
                off: () => HyprlandService.workspaceAnimation = null
            },
            {
                tag: "none in the shell",
                off: () => Theme.liquidMotionDuration = 0
            },
            {
                tag: "a fullscreen window on screen",
                off: () => HyprlandService.covered = true
            }
        ];
    }

    function test_withoutAnAnimationItSwitchesInTheOrdinaryWay(data) {
        data.off();
        preview.choose(2);
        compare(HyprlandService.plainSwitches, [8]);
        compare(HyprlandService.switches, []);
        compare(items(below, "WindowPicture").length, 0);
        tryCompare(preview, "presented", false);
    }

    function test_theKeysAreTakenWhileItIsOpen() {
        compare(HyprlandService.keyOwners, [preview]);
        preview.hide();
        compare(HyprlandService.keyOwners, []);
    }

    function test_aMonitorThatGoesGivesTheKeysBack() {
        preview.choose(2);
        preview.toggleFromKeyboard();
        compare(HyprlandService.keyOwners.length, 1);
        preview.destroy();
        tryVerify(() => HyprlandService.keyOwners.length === 0);
        wait(300);
        compare(HyprlandService.switches, []);
        compare(usable.children.length, 0);
        compare(below.children.length, 0);
    }

    function test_theKeyOfTheWorkspaceOnScreenOpensAndCloses() {
        preview.hide();
        HyprlandService.workspaceKeyPressed(1);
        verify(preview.open);
        HyprlandService.workspaceKeyPressed(1);
        verify(!preview.open);
        HyprlandService.workspaceKeyPressed(3);
        compare(HyprlandService.plainSwitches, [8]);
    }

    function test_numbersChooseAWorkspace() {
        preview.forceActiveFocus();
        keyClick(Qt.Key_9);
        verify(preview.open);
        keyClick(Qt.Key_3);
        verify(!preview.open);
        tryCompare(HyprlandService, "switches", [8]);
    }

    function test_hiddenWindowsAreWokenOnlyForLivePictures() {
        HyprlandService.windowsSuspended();
        compare(HyprlandService.woken, []);
        HyprlandService.windows = [window("0xa", 6), window("0xb", 8), window("0xc", 9, {
                fullscreen: true
            }), window("0xd", 9, {
                pictured: false
            }), window("0xe", 11)];
        Theme.workspaceLivePreviews = true;
        compare(HyprlandService.woken, [["0xb"]]);
        verify(items(preview, "WindowPicture").every(picture => picture.live));
        HyprlandService.windowsSuspended();
        compare(HyprlandService.woken.length, 2);
        preview.hide();
        HyprlandService.windowsSuspended();
        compare(HyprlandService.woken.length, 2);
    }

    function test_aWindowOverTheLimitHasNoPicture() {
        HyprlandService.windows = [window("0xa", 6), window("0xb", 8, {
                pictured: false
            })];
        const pictures = items(preview, "WindowPicture");
        const sources = pictures.map(picture => items(picture, "ScreencopyView")[0].captureSource);
        compare(sources.length, 2);
        compare(sources.filter(source => source !== null), ["0xa"]);
    }

    function test_theWallpaperKeepsItsSizeWhileTheSurfaceHasNone() {
        const backdrop = items(preview, "WorkspaceBackdrop")[0];
        compare(backdrop.previewSize, Qt.size(640, 360));
        surface.width = 0;
        compare(backdrop.previewSize, Qt.size(640, 360));
        compare(backdrop.screenSize, Qt.size(1920, 1080));
    }
}
