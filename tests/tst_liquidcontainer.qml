import QtQuick
import QtTest
import "../liquid" as Liquid

TestCase {
    id: testCase

    name: "LiquidContainer"
    when: windowShown

    Item {
        id: scene
        width: 800
        height: 600
    }

    Component {
        id: containerComponent

        Liquid.LiquidContainer {
            contentWidth: 100
            contentHeight: 80
            targetRect: Qt.rect(20, 30, 100, 80)
        }
    }

    Component {
        id: implicitComponent

        Liquid.LiquidContainer {
            id: implicitRoot

            property real probeWidth: 140
            property real probeHeight: 90

            contentWidth: -1
            contentHeight: -1
            followImplicitSize: true
            duration: 0
            targetRect: Qt.rect(20, 30, resolvedContentWidth, resolvedContentHeight)

            Item {
                implicitWidth: implicitRoot.probeWidth
                implicitHeight: implicitRoot.probeHeight
            }
        }
    }

    Component {
        id: initialOpenComponent

        Liquid.LiquidContainer {
            open: true
            duration: 0
            contentWidth: 100
            contentHeight: 80
            targetRect: Qt.rect(20, 30, 100, 80)
        }
    }

    Component {
        id: boundOpenComponent

        Liquid.LiquidContainer {
            property bool requested: false

            open: requested
            duration: 0
            contentWidth: 100
            contentHeight: 80
            targetRect: Qt.rect(20, 30, 100, 80)
        }
    }

    Component {
        id: invalidContentComponent

        Liquid.LiquidContainer {
            contentWidth: 0
            contentHeight: 80
            duration: 0
            targetRect: Qt.rect(20, 30, resolvedContentWidth, resolvedContentHeight)

            Item {
                implicitWidth: 100
            }
        }
    }

    Component {
        id: multiContentComponent

        Liquid.LiquidContainer {
            id: multiRoot

            property real secondWidth: 95

            contentWidth: -1
            contentHeight: -1
            followImplicitSize: true
            duration: 0
            targetRect: Qt.rect(20, 30, resolvedContentWidth, resolvedContentHeight)

            Item {
                x: 10
                implicitWidth: 110
                implicitHeight: 80
            }

            Item {
                x: 180
                y: 40
                implicitWidth: multiRoot.secondWidth
                implicitHeight: 50
            }
        }
    }

    Component {
        id: signalSpyComponent

        SignalSpy {}
    }

    function expectNear(actual, expected, tolerance, message) {
        verify(Math.abs(actual - expected) <= tolerance, (message || "value") + ": expected " + expected + ", got " + actual);
    }

    function compareRect(actual, expected, tolerance) {
        const epsilon = tolerance === undefined ? 0.001 : tolerance;
        expectNear(actual.x, expected.x, epsilon, "x");
        expectNear(actual.y, expected.y, epsilon, "y");
        expectNear(actual.width, expected.width, epsilon, "width");
        expectNear(actual.height, expected.height, epsilon, "height");
    }

    function test_initialRequestedOpenSettles() {
        const container = createTemporaryObject(initialOpenComponent, scene);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(container.currentRect, container.targetRect);
        verify(container.interactive);
    }

    function test_boundRequestedStateControlsLifecycle() {
        const container = createTemporaryObject(boundOpenComponent, scene);
        container.requested = true;
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        container.requested = false;
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed);
    }

    function test_zeroDurationOpensAndClosesWithOneSignalEach() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 0
        });
        verify(container !== null);
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "opened"
        });
        const closed = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "closed"
        });

        compare(container.phase, Liquid.LiquidContainer.Phase.Closed);
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(container.currentRect, container.targetRect);
        compare(opened.count, 1);
        verify(container.presented);
        verify(container.interactive);

        container.hide();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed);
        compareRect(container.currentRect, container.closedRect);
        compare(closed.count, 1);
        verify(!container.presented);
    }

    function test_cancelDuringPreparationNeverOpens() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 0
        });
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "opened"
        });

        container.show();
        compare(container.phase, Liquid.LiquidContainer.Phase.Preparing);
        container.hide();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed);
        compare(opened.count, 0);
        verify(!container.open);
    }

    function test_reversalKeepsContinuousGeometry() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 120
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        wait(24);

        const beforeClose = container.currentRect;
        container.hide();
        compare(container.phase, Liquid.LiquidContainer.Phase.Closing);
        compareRect(container.currentRect, beforeClose, 1.5);
        wait(24);

        const beforeReopen = container.currentRect;
        container.show();
        compare(container.phase, Liquid.LiquidContainer.Phase.Opening);
        compareRect(container.currentRect, beforeReopen, 1.5);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(container.currentRect, container.targetRect);
    }

    function openLingering(): var {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 120
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 1000);
        container.lingers = true;
        container.hide();
        return container;
    }

    function test_aLingeringPanelStaysInViewWithoutInput() {
        const container = openLingering();
        verify(container.lingering);
        verify(!container.acceptsInput);
        verify(!container.acceptsContentInput);
        wait(300);
        compareRect(container.currentRect, container.targetRect);
        verify(container.presented);
    }

    function test_aLingeringPanelClosesOnceItIsLet() {
        const container = openLingering();
        container.lingers = false;
        verify(container.presented);
        tryCompare(container, "presented", false, 1000);
    }

    function test_aLingeringPanelVanishesWithoutMotion() {
        const container = openLingering();
        const closed = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "closed"
        });
        container.vanish();
        verify(!container.presented);
        compare(closed.count, 1);
        container.lingers = false;
        compare(container.phase, Liquid.LiquidContainer.Phase.Closed);
        compare(closed.count, 1);
    }

    function test_aLingeringPanelThatWasOpeningOpensFully() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 120
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        container.lingers = true;
        container.hide();
        wait(700);
        verify(container.lingering);
        compareRect(container.currentRect, container.targetRect);
    }

    function test_vanishLeavesAnOpenPanelAlone() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 0
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        container.vanish();
        compare(container.phase, Liquid.LiquidContainer.Phase.Open);
    }

    function test_contentFadesInWithRoomAndOutFirst() {
        const container = createTemporaryObject(containerComponent, scene, {
            closedRect: Qt.rect(60, 30, 20, 0),
            duration: 300
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        while (container.currentRect.width < 60) {
            verify(container._contentLevel < 0.05, "content waits for room");
            wait(5);
        }
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        compare(container._contentLevel, 1);
        container.hide();
        tryVerify(() => container._contentLevel < 0.2, 500);
        verify(container.phase === Liquid.LiquidContainer.Phase.Closing, "content leaves before the frame");
        verify(container.currentRect.height > 5);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed, 1500);
    }

    function test_aMovedAttachmentLeavesThePanelInPlace() {
        const container = createTemporaryObject(containerComponent, scene, {
            contactLine: 30,
            duration: 200
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        const bottom = container.currentRect.y + container.currentRect.height;
        container.contactLine = 10;
        expectNear(container.currentRect.y + container.currentRect.height, bottom, 0.01, "bottom");
    }

    function test_aCarriedPanelGoesWithItsLine() {
        const container = createTemporaryObject(containerComponent, scene, {
            contactLine: 30,
            duration: 120
        });
        container.open = true;
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        container.carried = true;
        for (const line of [24, 11, 0]) {
            container.contactLine = line;
            container.targetRect = Qt.rect(20, line, 100, 80);
            compare(container.phase, Liquid.LiquidContainer.Phase.Open);
            compare(container.currentRect, Qt.rect(20, line, 100, 80));
        }
    }

    function test_aPanelAtRestJoinsWhatItHangsFrom() {
        const container = createTemporaryObject(containerComponent, scene, {
            onBar: true,
            duration: 0,
            open: true
        });
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(container.joins.w, Liquid.LiquidShape.Attachment.Bar);
        container.onBar = false;
        compare(container.joins.w, Liquid.LiquidShape.Attachment.TopEdge);
        container.onBar = true;
        compare(container.joins.w, Liquid.LiquidShape.Attachment.Bar);
    }

    function test_aCarriedPanelStillOpens() {
        const container = createTemporaryObject(containerComponent, scene, {
            contactLine: 30,
            duration: 120,
            carried: true
        });
        container.open = true;
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        container.contactLine = 10;
        container.targetRect = Qt.rect(20, 10, 100, 80);
        compare(container.currentRect.y, 10);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(container.currentRect, Qt.rect(20, 10, 100, 80));
    }

    function test_rapidReopenEmitsOnlyCompletedSignals() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 90
        });
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "opened"
        });
        const closed = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "closed"
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        wait(15);
        container.hide();
        wait(15);
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compare(opened.count, 1);
        compare(closed.count, 0);
        container.show();
        compare(opened.count, 1);
        container.hide();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed, 500);
        compare(closed.count, 1);
    }

    function test_retargetDuringOpeningCompletesOnce() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 90
        });
        const opened = createTemporaryObject(signalSpyComponent, testCase, {
            target: container,
            signalName: "opened"
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Opening);
        container.targetRect = Qt.rect(240, 180, 180, 130);
        compare(container.phase, Liquid.LiquidContainer.Phase.Opening);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 1000);
        compare(opened.count, 1);
        compareRect(container.currentRect, container.targetRect);
    }

    function test_openContainerRetargetsWithoutClosing() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 80
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 500);

        container.targetRect = Qt.rect(240, 180, 180, 130);
        compare(container.phase, Liquid.LiquidContainer.Phase.Switching);
        verify(container.presented);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(container.currentRect, Qt.rect(240, 180, 180, 130));
    }

    function test_implicitSizeIsMeasuredBeforeReveal() {
        const container = createTemporaryObject(implicitComponent, scene);
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(container.resolvedContentWidth, 140);
        compare(container.resolvedContentHeight, 90);
        compareRect(container.currentRect, Qt.rect(20, 30, 140, 90));
    }

    function test_followImplicitSizeRetargetsBothAxes() {
        const container = createTemporaryObject(implicitComponent, scene);
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);

        container.probeWidth = 260;
        container.probeHeight = 170;
        tryCompare(container, "resolvedContentWidth", 260, 500);
        tryCompare(container, "resolvedContentHeight", 170, 500);
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(container.currentRect, Qt.rect(20, 30, 260, 170));
    }

    function test_onlyMinusOneRequestsImplicitMeasurement() {
        const container = createTemporaryObject(invalidContentComponent, scene);
        ignoreWarning("Liquid presentation <unnamed> has no usable content size; using its fallback.");
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(container.resolvedContentWidth, 320);
    }

    function test_multipleImplicitChildrenFitAndFollowChanges() {
        const container = createTemporaryObject(multiContentComponent, scene);
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(container.targetRect, Qt.rect(20, 30, 275, 90));

        container.secondWidth = 140;
        tryCompare(container, "resolvedContentWidth", 320);
        compareRect(container.targetRect, Qt.rect(20, 30, 320, 90));
    }

    function test_destroyDuringPreparationDoesNotUseDeadItem() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 0
        });
        container.show();
        container.destroy();
        wait(30);
    }

    function test_explicitSizeIsBoundedBySceneAndMargin() {
        const container = createTemporaryObject(containerComponent, scene, {
            contentWidth: 1000,
            contentHeight: 900,
            boundsMargin: 20,
            duration: 0
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(container.resolvedContentWidth, 760);
        compare(container.resolvedContentHeight, 560);
    }

    function test_unavailableContainerCloses() {
        const container = createTemporaryObject(containerComponent, scene, {
            duration: 0
        });
        container.show();
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Open);
        container.available = false;
        tryCompare(container, "phase", Liquid.LiquidContainer.Phase.Closed);
        verify(container.open);
        verify(!container.effectiveOpen);
        verify(!container.visible);
    }
}
