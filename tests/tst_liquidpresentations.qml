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

    Item {
        id: barSurface
        readonly property real contactY: 37
        width: 800
        height: 600

        function activatePresentation(presentation) {
        }
    }

    Component {
        id: drawerComponent

        Liquid.LiquidDrawer {
            duration: 0
            contentWidth: 100
            contentHeight: 80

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
            offset: 0
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);

        compareRect(drawer.contentRect, Qt.rect(700, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(700, -40, 140, 120));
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
                frame: Qt.rect(350, -40, 100, 120)
            },
            {
                tag: "right",
                edge: Liquid.LiquidDrawer.Edge.Right,
                alignment: Qt.AlignVCenter,
                content: Qt.rect(700, 260, 100, 80),
                frame: Qt.rect(700, 260, 140, 80)
            },
            {
                tag: "bottom",
                edge: Liquid.LiquidDrawer.Edge.Bottom,
                alignment: Qt.AlignHCenter,
                content: Qt.rect(350, 520, 100, 80),
                frame: Qt.rect(350, 520, 100, 120)
            },
            {
                tag: "left",
                edge: Liquid.LiquidDrawer.Edge.Left,
                alignment: Qt.AlignVCenter,
                content: Qt.rect(0, 260, 100, 80),
                frame: Qt.rect(-40, 260, 140, 80)
            }
        ];
    }

    function test_drawerBleedsItsAttachedEdge(data) {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: data.edge,
            alignment: data.alignment,
            offset: 0
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, data.content);
        compareRect(drawer.targetRect, data.frame);
        if (data.edge === Liquid.LiquidDrawer.Edge.Top)
            compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_topDrawerJoinsSolidBarBoundary() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            contactY: 40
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
                frame: Qt.rect(-40, 40, 140, 80),
                joined: Qt.vector4d(0, 0, 24, 0)
            },
            {
                tag: "right",
                edge: Liquid.LiquidDrawer.Edge.Right,
                content: Qt.rect(700, 40, 100, 80),
                frame: Qt.rect(700, 40, 140, 80),
                joined: Qt.vector4d(0, 0, 0, 24)
            }
        ];
    }

    function test_sideDrawerJoinsSolidBarBoundary(data) {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: data.edge,
            alignment: Qt.AlignTop,
            contactY: 40
        });
        verify(drawer !== null);
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, data.content);
        compareRect(drawer.targetRect, data.frame);
        compare(drawer.radii, data.joined);
    }

    function test_drawerBoundsContentOnNarrowScene() {
        const drawer = createTemporaryObject(drawerComponent, narrowScene, {
            edge: Liquid.LiquidDrawer.Edge.Right,
            alignment: Qt.AlignBottom,
            offset: -30
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);
        compareRect(drawer.contentRect, Qt.rect(0, 0, 80, 50));
        compareRect(drawer.targetRect, Qt.rect(-40, -40, 160, 130));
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

    function test_contentStaysAtItsPlaceWhileTheFrameGrows() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Left,
            duration: 180
        });
        const probe = findByObjectName(drawer, "drawer-content-probe");
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Opening);
        wait(60);
        verify(drawer.currentRect.width < drawer.targetRect.width);
        const origin = probe.mapToItem(scene, 0, 0);
        expectNear(origin.x, drawer.contentRect.x, 0.01, "content x");
        expectNear(origin.y, drawer.contentRect.y, 0.01, "content y");
    }

    function test_switchingTopContactPreservesViewportAndCorner() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Top,
            alignment: Qt.AlignHCenter,
            contactY: 40,
            duration: 180
        });
        verify(drawer !== null);
        const probe = findByObjectName(drawer, "drawer-content-probe");
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const viewport = probe.parent.parent;
        const before = viewport.mapToItem(scene, 0, 0);
        drawer.contactY = 0;
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Switching);
        expectNear(viewport.mapToItem(scene, 0, 0).y, before.y, 1.5, "switch viewport y");
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(drawer.contentRect, Qt.rect(350, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(350, -40, 100, 120));
        compare(drawer.radii, Qt.vector4d(0, 0, 24, 24));
    }

    function test_sideDrawerSwitchesTopContactContinuously() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            edge: Liquid.LiquidDrawer.Edge.Left,
            alignment: Qt.AlignTop,
            contactY: 40,
            duration: 180
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        const probe = findByObjectName(drawer, "drawer-content-probe");
        const viewport = probe.parent.parent;
        const before = viewport.mapToItem(scene, 0, 0);
        drawer.contactY = 0;
        compare(drawer.phase, Liquid.LiquidContainer.Phase.Switching);
        expectNear(viewport.mapToItem(scene, 0, 0).y, before.y, 1.5, "side switch viewport y");
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        compareRect(drawer.contentRect, Qt.rect(0, 0, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(-40, -40, 140, 120));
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
            contactY: 40
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open);

        compareRect(drawer.contentRect, Qt.rect(700, 40, 100, 80));
        compareRect(drawer.targetRect, Qt.rect(700, 40, 140, 80));
    }

    function test_theSurfacePlacesDrawersBelowItsBar() {
        const top = createTemporaryObject(drawerComponent, scene, {
            liquidSurface: barSurface,
            alignment: Qt.AlignRight
        });
        const side = createTemporaryObject(drawerComponent, scene, {
            liquidSurface: barSurface,
            edge: Liquid.LiquidDrawer.Edge.Right
        });
        const bottom = createTemporaryObject(drawerComponent, scene, {
            liquidSurface: barSurface,
            edge: Liquid.LiquidDrawer.Edge.Bottom
        });
        compareRect(top.contentRect, Qt.rect(700, 37, 0, 0), 101);
        compare([top.contentRect.y, top.onBar, top.endHeld], [37, true, true]);
        compare([side.contentRect.y, side.onBar, side.besideBar], [37, false, true]);
        compare([bottom.contactLine, bottom.onBar, bottom.besideBar], [600, false, false]);
    }

    function test_aCornerDrawerKeepsItsScreenSideStill() {
        const drawer = createTemporaryObject(drawerComponent, scene, {
            alignment: Qt.AlignRight,
            contactY: 40,
            emergeFrom: 730,
            emergeWidth: 20,
            duration: 180
        });
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Opening);
        compareRect(drawer.closedRect, Qt.rect(720, 40, 120, 0));
        const seen = [];
        while (drawer.phase === Liquid.LiquidContainer.Phase.Opening && seen.length < 100) {
            seen.push(drawer.currentRect);
            wait(8);
        }
        verify(seen.every(rect => Math.abs(rect.x + rect.width - 840) < 0.01), "right side holds still");
        verify(seen.every(rect => rect.y === 40), "stays on the bar");
    }
}
