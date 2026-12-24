import QtQuick
import QtTest
import "../liquid" as Liquid

TestCase {
    id: testCase

    name: "LiquidPresentations"
    when: windowShown

    Item {
        id: scene
        width: 800
        height: 600
    }

    Item {
        id: narrowScene
        width: 80
        height: 50
    }

    Item {
        id: unmeasuredScene
        width: 0
        height: 0
    }

    Component {
        id: drawerComponent

        Liquid.LiquidDrawer {
            duration: 0
            contentWidth: 100
            contentHeight: 80
            cornerBleed: 24
            deformScale: 0

            Item {
                objectName: "drawer-content-probe"
                width: 1
                height: 1
            }
        }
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

    function findByObjectName(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const match = findByObjectName(child, name);
            if (match !== null)
                return match;
        }
        return null;
    }

    function test_drawerFrameBleedsWhileContentStaysOnscreen() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Right,
            alignment: Qt.AlignTop,
            inset: 0,
            offset: 0
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);

        compareRect(drawer.contentRect, Qt.rect(700, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(700, -24, 124, 104));
        const probe = findByObjectName(drawer, "drawer-content-probe");
        verify(probe !== null);
        const position = probe.mapToItem(scene, 0, 0);
        expectNear(position.x, 700, 0.001, "content x");
        expectNear(position.y, 0, 0.001, "content y");
    }

    function test_drawerBleedsItsAttachedEdge_data() {
        return [
            {
                tag: "top",
                edge: Liquid.LiquidDrawer.Edge.Top,
                alignment: Qt.AlignHCenter,
                content: Qt.rect(350, 0, 100, 80),
                frame: Qt.rect(350, -24, 100, 104)
            },
            {
                tag: "right",
                edge: Liquid.LiquidDrawer.Edge.Right,
                alignment: Qt.AlignVCenter,
                content: Qt.rect(700, 260, 100, 80),
                frame: Qt.rect(700, 260, 124, 80)
            },
            {
                tag: "bottom",
                edge: Liquid.LiquidDrawer.Edge.Bottom,
                alignment: Qt.AlignHCenter,
                content: Qt.rect(350, 520, 100, 80),
                frame: Qt.rect(350, 520, 100, 104)
            },
            {
                tag: "left",
                edge: Liquid.LiquidDrawer.Edge.Left,
                alignment: Qt.AlignVCenter,
                content: Qt.rect(0, 260, 100, 80),
                frame: Qt.rect(-24, 260, 124, 80)
            }
        ];
    }

    function test_drawerBleedsItsAttachedEdge(data) {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: data.edge,
            alignment: data.alignment,
            inset: 0,
            offset: 0
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, data.content);
        compareRect(drawer.targetRect, data.frame);
        if (data.edge === Liquid.LiquidDrawer.Edge.Top)
            compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_insetDrawerKeepsFreeCorners() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            inset: 40
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(drawer.radii, Qt.vector4d(24, 24, 24, 24));
        drawer.inset = 0;
        compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
        drawer.edge = Liquid.LiquidDrawer.Edge.Right;
        drawer.inset = 40;
        compare(drawer.radii, Qt.vector4d(24, 24, 24, 24));
        drawer.inset = 20;
        compare(drawer.radii, Qt.vector4d(24, 20, 20, 24));
        drawer.inset = 1;
        compare(drawer.radii, Qt.vector4d(24, 1, 1, 24));
        drawer.inset = 0;
        compare(drawer.radii, Qt.vector4d(24, 0, 0, 24));
    }

    function test_topDrawerJoinsSolidBarBoundary() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            inset: 40,
            topContactY: 40
        });
        verify(drawer !== null);
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, Qt.rect(350, 40, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(350, 40, 100, 80));
        compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_sideDrawerJoinsSolidBarBoundary_data() {
        return [
            {
                tag: "left",
                edge: Liquid.LiquidDrawer.Edge.Left,
                content: Qt.rect(0, 40, 100, 80),
                frame: Qt.rect(-24, 40, 124, 80),
                joined: Qt.vector4d(0, 0, 24, 0),
                free: Qt.vector4d(0, 24, 24, 0)
            },
            {
                tag: "right",
                edge: Liquid.LiquidDrawer.Edge.Right,
                content: Qt.rect(700, 40, 100, 80),
                frame: Qt.rect(700, 40, 124, 80),
                joined: Qt.vector4d(0, 0, 0, 24),
                free: Qt.vector4d(24, 0, 0, 24)
            }
        ];
    }

    function test_sideDrawerJoinsSolidBarBoundary(data) {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: data.edge,
            alignment: Qt.AlignTop,
            offset: 40,
            topContactY: 40
        });
        verify(drawer !== null);
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, data.content);
        compareRect(drawer.targetRect, data.frame);
        compare(drawer.radii, data.joined);

        drawer.topContactY = 0;
        compare(drawer.radii, data.free);
    }

    function test_drawerBoundsContentOnNarrowScene() {
        const drawer = createTemporaryObject(drawerComponent, narrowScene, {
            edge: Liquid.LiquidDrawer.Edge.Right,
            alignment: Qt.AlignBottom,
            inset: 40,
            offset: -30
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, Qt.rect(0, 0, 80, 50));
        compareRect(drawer.targetRect, Qt.rect(-24, -24, 128, 98));
    }

    function test_drawerWaitsForSceneBeforeOpening() {
        const drawer = createTemporaryObject(drawerComponent, unmeasuredScene, {
            edge: Liquid.LiquidDrawer.Edge.Right
        });
        drawer.show();
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Closed);
        verify(drawer.open);
        verify(!drawer.presented);

        unmeasuredScene.width = 400;
        unmeasuredScene.height = 300;
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, Qt.rect(300, 0, 100, 80));
        unmeasuredScene.width = 0;
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Closed);
        verify(!drawer.visible);
        unmeasuredScene.width = 0;
        unmeasuredScene.height = 0;
    }

    function test_drawerViewportRidesFrameDuringMotion() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Left,
            duration: 180
        });
        const probe = findByObjectName(drawer, "drawer-content-probe");
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Opening);
        wait(30);
        const viewport = probe.parent.parent;
        const origin = viewport.mapToItem(scene, 0, 0);
        expectNear(origin.x, drawer.currentRect.x + drawer.contentRect.x - drawer.targetRect.x, 1.5, "moving viewport x");
        expectNear(origin.y, drawer.currentRect.y + drawer.contentRect.y - drawer.targetRect.y, 1.5, "moving viewport y");
    }

    function test_insetRetargetKeepsViewportContinuous() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            inset: 40,
            duration: 180
        });
        const probe = findByObjectName(drawer, "drawer-content-probe");
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const viewport = probe.parent.parent;
        const before = viewport.mapToItem(scene, 0, 0);
        drawer.inset = 0;
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Switching);
        expectNear(drawer.radii.x, 24, 1.5, "initial corner radius");
        const after = viewport.mapToItem(scene, 0, 0);
        expectNear(after.y, before.y, 1.5, "retarget viewport y");
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        expectNear(viewport.mapToItem(scene, 0, 0).y, 0, 0.01, "final viewport y");
        compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_switchingTopContactPreservesViewportAndCorner() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            inset: 40,
            topContactY: 40,
            duration: 180
        });
        verify(drawer !== null);
        const probe = findByObjectName(drawer, "drawer-content-probe");
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const viewport = probe.parent.parent;
        const before = viewport.mapToItem(scene, 0, 0);
        drawer.topContactY = 0;
        drawer.inset = 0;
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Switching);
        expectNear(drawer.radii.x, 0, 1.5, "contact corner");
        expectNear(viewport.mapToItem(scene, 0, 0).y, before.y, 1.5, "switch viewport y");
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(drawer.contentRect, Qt.rect(350, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(350, -24, 100, 104));
        compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_sideDrawerSwitchesTopContactContinuously() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Left,
            alignment: Qt.AlignTop,
            offset: 40,
            topContactY: 40,
            duration: 180
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const probe = findByObjectName(drawer, "drawer-content-probe");
        const viewport = probe.parent.parent;
        const before = viewport.mapToItem(scene, 0, 0);
        drawer.topContactY = 0;
        drawer.offset = 0;
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Switching);
        expectNear(drawer.radii.y, 0, 1.5, "initial free top corner");
        expectNear(viewport.mapToItem(scene, 0, 0).y, before.y, 1.5, "side switch viewport y");
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(drawer.contentRect, Qt.rect(0, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(-24, -24, 124, 104));
    }

    function test_twoDrawersOpenAndRetargetIndependently() {
        const first = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Left
        });
        const second = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Right
        });
        first.show();
        second.show();
        tryCompare(first, "phase", Liquid.LiquidContainer.Phase.Open);
        tryCompare(second, "phase", Liquid.LiquidContainer.Phase.Open);
        first.edge = Liquid.LiquidDrawer.Edge.Bottom;
        compareRect(first.contentRect, Qt.rect(0, 520, 100, 80));
        compareRect(second.contentRect, Qt.rect(700, 0, 100, 80));
        first.hide();
        tryCompare(first, "phase", Liquid.LiquidContainer.Phase.Closed);
        verify(second.presented);
        verify(second.interactive);
    }

    function test_drawerOnlyBleedsEdgesItTouches() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignRight,
            inset: 40,
            offset: 0
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);

        compareRect(drawer.contentRect, Qt.rect(700, 40, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(700, 40, 124, 80));
    }
}
