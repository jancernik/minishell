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
            deformScale: 0
            cornerBleed: 24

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
            inset: 40,
            topContactY: 40,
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
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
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
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compare(group._pages.filter(pane => pane.visible).length, 1);
        verify(group.showPane("status", 190));
        compare(group.slideDirection, -1);
        verify(group._pages[2].x < 0);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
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

    function test_eachSwitchChoosesFadeOrScroll() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview");
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const overview = group._activePane;
        const Transition = Liquid.LiquidDrawerGroup.ContentTransition;
        group.showPane("details", NaN, Transition.Fade);
        const details = group._activePane;
        compare(group._switchTransition, Transition.Fade);
        compare(overview.x, 0);
        compare(overview.y, 0);
        compare(details.x, 0);
        compare(details.y, 0);
        wait(32);
        compare(overview.y, 0);
        compare(details.y, 0);
        verify(overview.opacity < 1 && details.opacity > 0);
        tryCompare(group, "contentSwitching", false, 500);

        group.showPane("status", NaN, Transition.ScrollDown);
        const status = group._activePane;
        const clip = findChild(group, "pane-host");
        compare(group._switchTransition, Transition.ScrollDown);
        compare(status.y, -Math.max(details.height, status.height));
        compare(status.opacity, 1);
        compare(details.opacity, 1);
        verify(clip.clip);
        wait(32);
        verify(status.y < 0 && details.y > 0);
        compare(status.opacity, 1);
        compare(details.opacity, 1);
        tryCompare(group, "contentSwitching", false, 500);
        compare(status.y, 0);
        compare(details.visible, false);
        compare(clip.clip, false);

        group.showPane("overview", NaN, Transition.ScrollUp);
        const incoming = group._activePane;
        compare(group._switchTransition, Transition.ScrollUp);
        compare(incoming.y, Math.max(status.height, incoming.height));
        compare(incoming.opacity, 1);
        compare(status.opacity, 1);
        verify(clip.clip);
        wait(32);
        verify(incoming.y > 0 && status.y < 0);
        compare(incoming.opacity, 1);
        compare(status.opacity, 1);
        tryCompare(group, "contentSwitching", false, 500);
        compare(incoming.y, 0);
        compare(status.visible, false);
        compare(clip.clip, false);
    }

    function test_verticalSlideRisesAndRetainsInterruptedPosition() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180,
            contentSlideAxis: Qt.Vertical
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const overview = group._activePane;
        group.showPane("details", 200);
        compare(group.slideDirection, 1);
        verify(group._activePane.y > 0);
        compare(group._activePane.x, 0);
        wait(32);
        const outgoingY = overview.y;
        verify(outgoingY < 0);
        group.showPane("overview", 100);
        verify(Math.abs(overview.y - outgoingY) < 2);
        tryCompare(group, "contentSwitching", false, 500);
        compare(overview.x, 0);
        compare(overview.y, 0);
        compare(group._pages.filter(pane => pane.visible).length, 1);
    }

    function test_returnToOutgoingPaneKeepsPositionContinuous() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 180
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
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
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        mouseMove(group, 30, 50);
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
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compare(group.activePaneId, "details");
        compare(opened.count, 1);
    }

    function test_rapidSwitchesCloseCleanlyAndZeroDurationOpensAtOnce() {
        const group = createTemporaryObject(groupComponent, scene, {
            duration: 160
        });
        group.showPane("overview", 100);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        group.showPane("details", 200);
        wait(35);
        group.showPane("status", 300);
        compare(group.activePaneId, "status");
        compare(group._pages[0].visible, false);
        compare(group._pages.filter(pane => pane.visible).length, 2);
        group.hide();
        verify(!group.contentSwitching);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Closed, 500);
        compare(group._pages.filter(pane => pane.visible).length, 0);
        group.duration = 0;
        group.showPane("details", 200);
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open);
        group.showPane("overview", 100);
        verify(!group.contentSwitching);
        compare(group._pages.filter(pane => pane.visible).length, 1);
    }
}
