import QtQuick
import QtTest
import "../liquid" as Liquid
import "../liquid/LiquidSlots.js" as LiquidSlots

TestCase {
    id: testCase

    name: "LiquidDrawerGroup"
    when: windowShown

    Window {
        id: stage
        width: 800
        height: 600
        visible: true

        Item {
            id: scene
            anchors.fill: parent
        }
    }

    Item {
        id: smallScene
        width: 240
        height: 180
    }

    Component {
        id: groupComponent

        Liquid.LiquidDrawerGroup {
            duration: 0
            edge: Liquid.LiquidDrawer.Edge.Top
            alignment: Qt.AlignLeft

            Liquid.LiquidDrawerPane {
                paneId: "overview"
                paneWidth: 180
                paneHeight: 100
            }
            Liquid.LiquidDrawerPane {
                paneId: "details"
                implicitWidth: 320
                implicitHeight: 200
            }
            Liquid.LiquidDrawerPane {
                paneId: "status"
                paneWidth: 230
                paneHeight: 150
            }
        }
    }

    Component {
        id: boundComponent

        Item {
            property string chosen: "missing"
            property bool wantOpen: true
            width: 800
            height: 600

            Liquid.LiquidDrawerGroup {
                selectedPaneId: parent.chosen
                open: parent.wantOpen
                duration: 0

                Liquid.LiquidDrawerPane {
                    paneId: "valid"
                    paneWidth: 145
                    paneHeight: 90
                }
            }
        }
    }

    Component {
        id: duplicateComponent

        Liquid.LiquidDrawerGroup {
            duration: 0

            Liquid.LiquidDrawerPane {
                paneId: "same"
                paneWidth: 154
                paneHeight: 80
            }
            Liquid.LiquidDrawerPane {
                paneId: "same"
                paneWidth: 254
                paneHeight: 120
            }
            Liquid.LiquidDrawerPane {
                paneId: "fallback"
            }
        }
    }

    Component {
        id: signalSpyComponent

        SignalSpy {}
    }

    Component {
        id: independentComponent

        Liquid.LiquidDrawer {
            duration: 0
            edge: Liquid.LiquidDrawer.Edge.Right
            contentWidth: 140
            contentHeight: 120
        }
    }

    function compareRect(actual, expected) {
        compare(actual.x, expected.x);
        compare(actual.y, expected.y);
        compare(actual.width, expected.width);
        compare(actual.height, expected.height);
    }

    function test_groupShowsOnePaneAndTakesInputOnceOpen() {
        const group = createTemporaryObject(groupComponent, scene);
        const independent = createTemporaryObject(independentComponent, scene);
        verify(group !== null);
        verify(independent !== null);
        compare(group.activePaneId, "overview");
        verify(group.showPane("overview", 120));
        independent.show();
        verify(group._pages[0].enabled);
        compare(group.acceptsContentInput, false);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        tryCompare(independent, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(group.contentRect, Qt.rect(0, 0, 180, 100));
        compare(group._pages.filter(pane => pane.visible).length, 1);
        // Content stays enabled through motion. Only input waits for Open.
        verify(group._pages[0].enabled);
        compare(group.acceptsContentInput, true);
        compare(LiquidSlots.select([group, independent], 8, 8).painted.length, 2);
        group.hide();
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Closed);
        verify(independent.presented);
    }

    function test_morphAndDirectionFromTriggerPositions() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180,
            contactY: 40,
            offset: 120
        });
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: group,
            signalName: "opened"
        });
        const closed = createTemporaryObject(signalSpyComponent, testCase, {
            target: group,
            signalName: "closed"
        });
        verify(group.showPane("overview", 100));
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        compare(opened.count, 1);
        const overview = group._pages[0];
        verify(group.showPane("details", 270));
        compare(group.slideDirection, 1);
        compare(group.activePaneId, "details");
        compare(group.phase, Liquid.LiquidContainer.Phase.Switching);
        verify(group.contentSwitching);
        compare(overview.width, 180);
        compareRect(group.contentRect, Qt.rect(120, 40, 320, 200));
        const entranceX = group._pages[1].x;
        verify(entranceX > 0);
        compare(group._pages.filter(pane => pane.visible).length, 2);
        wait(32);
        verify(group._pages[1].x > 0 && group._pages[1].x < entranceX);
        verify(group._pages[1].opacity > 0 && group._pages[1].opacity < 1);
        compare(LiquidSlots.select([group], 8, 8).painted.length, 1);
        tryCompare(group, "contentSwitching", false, 500);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        compare(group._pages.filter(pane => pane.visible).length, 1);
        verify(group.showPane("status", 190));
        compare(group.slideDirection, -1);
        verify(group._pages[2].x < 0);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        compareRect(group.contentRect, Qt.rect(120, 40, 230, 150));
        compare(opened.count, 1);
        compare(closed.count, 0);
    }

    function test_slideDirectionFollowsPaneOrderAndSizeFollowsPanes() {
        const group = createTemporaryObject(groupComponent, scene);
        group.showPane("details");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(group.resolvedContentWidth, 320);
        group._pages[1].implicitWidth = 360;
        tryCompare(group, "resolvedContentWidth", 360, 500);
        group.showPane("overview");
        compare(group.slideDirection, -1);
        group.showPane("status");
        compare(group.slideDirection, 1);
        compare(group.resolvedContentWidth, 230);
        compare(group.resolvedContentHeight, 150);
    }

    function test_boundSelectionOpensPanesAndIgnoresUnknownIds() {
        const controller = createTemporaryObject(boundComponent, scene);
        verify(controller !== null);
        const group = controller.children[0];
        compare(group.phase, Liquid.LiquidContainer.Phase.Closed);
        compare(group.activePaneId, "");
        controller.chosen = "valid";
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(group.activePaneId, "valid");
        controller.chosen = "missing";
        compare(group.activePaneId, "valid");
        verify(group.presented);
        controller.wantOpen = false;
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Closed);
    }

    function test_duplicatePaneIdsAndMissingSizesStillResolve() {
        const group = createTemporaryObject(duplicateComponent, scene);
        verify(group.showPane("same"));
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(group.resolvedContentWidth, 154);
        group.showPane("fallback");
        tryCompare(group, "resolvedContentWidth", 320, 500);
        compare(group.resolvedContentHeight, 240);
    }

    function test_openWithoutSelectionShowsFirstPaneWithinScene() {
        const group = createTemporaryObject(groupComponent, smallScene);
        group.show();
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(group.activePaneId, "overview");
        group.showPane("details");
        tryCompare(group, "resolvedContentWidth", 240, 500);
        compare(group.resolvedContentHeight, 180);
        compareRect(group.contentRect, Qt.rect(0, 0, 240, 180));
        compare(group._pages[1].width, 240);
        compare(group._pages[1].height, 180);
    }

    function test_unknownPanesAreRefusedAndReselectionDoesNothing() {
        const group = createTemporaryObject(groupComponent, scene);
        verify(!group.showPane("missing"));
        verify(!group.open);
        group.showPane("details", 200);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        verify(group.showPane("details", 210));
        compare(group.activePaneId, "details");
        verify(!group.contentSwitching);
        group.selectedPaneId = "missing";
        compare(group.activePaneId, "details");
        verify(group.presented);
    }

    function test_changingPaneIdDoesNotLeaveOldViewMounted() {
        const group = createTemporaryObject(groupComponent, scene);
        group.showPane("overview");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        const overview = group._pages[0];
        overview.paneId = "";
        group.showPane("details");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(overview.visible, false);
    }

    function test_fadeChangesPanesInPlace() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        const overview = group._activePane;
        group.showPane("details", NaN, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        const details = group._activePane;
        wait(32);
        compare(overview.x, 0);
        compare(details.x, 0);
        verify(overview.opacity < 1 && details.opacity > 0);
        tryCompare(group, "contentSwitching", false, 500);
        verify(!overview.visible);
    }

    function test_centeredPanesChangeAroundTheMiddle() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180,
            alignment: Qt.AlignHCenter
        });
        group.showPane("overview");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        const [overview, details, status] = group._pages;
        const middle = pane => pane.mapToItem(scene, pane.width / 2, 0).x;
        const fade = Liquid.LiquidDrawerGroup.ContentTransition.Fade;
        group.showPane("details", NaN, fade);
        for (let i = 0; i < 4; ++i) {
            wait(16);
            fuzzyCompare(middle(overview), 400, 0.5);
            fuzzyCompare(middle(details), 400, 0.5);
        }
        group.showPane("status", NaN, fade);
        wait(16);
        fuzzyCompare(middle(details), 400, 0.5);
        fuzzyCompare(middle(status), 400, 0.5);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        tryCompare(group, "contentSwitching", false, 500);
        compare([status.inset, details.inset], [0, 0]);
    }

    function test_aThirdPaneLetsTheFirstFinishLeaving() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        const [overview, details, status] = group._pages;
        group.showPane("details", 200);
        wait(40);
        const before = [overview.opacity, overview.x, details.opacity, details.x];
        verify(before[0] > 0.05 && before[2] > 0.05);
        group.showPane("status", 300);
        compare([overview.opacity, overview.x, details.opacity, details.x], before);
        verify(overview.visible && details.visible && status.visible);
        tryCompare(group, "contentSwitching", false, 500);
        compare([overview.visible, details.visible, status.visible], [false, false, true]);
        compare([status.x, status.opacity], [0, 1]);
    }

    function test_closingMidSlideLeavesThePanesMoving() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        const [overview, details] = group._pages;
        group.showPane("details", 200);
        wait(40);
        const before = [overview.opacity, overview.x, details.opacity, details.x];
        group.hide();
        compare([overview.opacity, overview.x, details.opacity, details.x], before);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Closed, 1500);
        compare(group._pages.filter(pane => pane.visible).length, 0);
    }

    function test_returnToOutgoingPaneKeepsPositionContinuous() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        group.showPane("details", 200);
        wait(32);
        const outgoingX = group._pages[0].x;
        verify(outgoingX < 0);
        group.showPane("overview", 100);
        verify(Math.abs(group._pages[0].x - outgoingX) < 2);
        tryCompare(group, "contentSwitching", false, 500);
        compare(group.activePaneId, "overview");
        compare(group._pages.filter(pane => pane.visible).length, 1);
    }

    function test_surfaceHoverSurvivesContentSwitch() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 160
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        mouseMove(group, 70, 90);
        tryCompare(group, "pointerInside", true, 500);
        group.showPane("details", 200);
        compare(group.phase, Liquid.LiquidContainer.Phase.Switching);
        verify(group.pointerInside);
        mouseMove(scene, 770, 550);
        tryCompare(group, "pointerInside", false, 500);
    }

    function test_switchDuringOpeningCompletesOnce() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: group,
            signalName: "opened"
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Opening);
        group.showPane("details", 200);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        compare(group.activePaneId, "details");
        compare(opened.count, 1);
    }

    function test_rapidSwitchesCloseCleanlyAndZeroDurationOpensAtOnce() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 160
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        group.showPane("details", 200);
        wait(35);
        group.showPane("status", 300);
        compare(group.activePaneId, "status");
        group.hide();
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Closed, 1500);
        compare(group._pages.filter(pane => pane.visible).length, 0);
        group.duration = 0;
        group.showPane("details", 200);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        group.showPane("overview", 100);
        verify(!group.contentSwitching);
        compare(group._pages.filter(pane => pane.visible).length, 1);
    }
}
