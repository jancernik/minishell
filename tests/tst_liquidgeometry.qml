import QtQuick 2.15
import QtTest 1.3
import "../liquid/LiquidGeometry.js" as LiquidGeometry

TestCase {
    name: "LiquidGeometry"

    function expectNear(actual, expected, message) {
        verify(Math.abs(actual - expected) < 0.001, message + ": expected " + expected + ", got " + actual);
    }

    function compareRect(actual, expected) {
        expectNear(actual.x, expected.x, "x");
        expectNear(actual.y, expected.y, "y");
        expectNear(actual.width, expected.width, "width");
        expectNear(actual.height, expected.height, "height");
    }

    function bounded(requested, minimum, maximum, scene, margin) {
        return LiquidGeometry.boundedSize(requested, minimum, maximum, scene, margin);
    }

    function test_boundedSizeClampsToScene() {
        const size = bounded(Qt.size(900, 700), Qt.size(100, 80), Qt.size(1000, 1000), Qt.size(800, 600), 20);
        compare(size.width, 760);
        compare(size.height, 560);
    }

    function test_boundedSizeRespectsMinimums() {
        const size = bounded(Qt.size(20, 10), Qt.size(100, 80), Qt.size(500, 400), Qt.size(800, 600), 20);
        compare(size.width, 100);
        compare(size.height, 80);
    }

    function test_boundedSizeHandlesImpossibleMinimums() {
        const size = bounded(Qt.size(500, 500), Qt.size(400, 300), Qt.size(1000, 1000), Qt.size(220, 140), 20);
        compare(size.width, 180);
        compare(size.height, 100);
    }

    function test_wholePixelsEndOnADisplayPixel() {
        compare(LiquidGeometry.wholePixels(37, 1), 37);
        compare(LiquidGeometry.wholePixels(37, 2), 37);
        for (const scale of [1.25, 1.5, 1.6]) {
            const pixels = LiquidGeometry.wholePixels(37, scale) * scale;
            expectNear(pixels, Math.round(pixels), "pixels at " + scale);
            verify(Math.abs(pixels - 37 * scale) <= 0.5);
        }
        compare(LiquidGeometry.wholePixels(37, 0), 37);
    }

    function test_drawerTargetsFollowEdgeAndAlignment() {
        const size = Qt.size(300, 200);
        const scene = Qt.size(1200, 800);
        compareRect(LiquidGeometry.drawerTarget(0, Qt.AlignRight, 44, 12, size, scene), Qt.rect(888, 44, 300, 200));
        compareRect(LiquidGeometry.drawerTarget(1, Qt.AlignVCenter, 10, 5, size, scene), Qt.rect(890, 305, 300, 200));
        compareRect(LiquidGeometry.drawerTarget(2, Qt.AlignHCenter, 8, -10, size, scene), Qt.rect(440, 592, 300, 200));
        compareRect(LiquidGeometry.drawerTarget(3, Qt.AlignBottom, 6, 14, size, scene), Qt.rect(6, 586, 300, 200));
    }

    function test_boundedSizeHandlesInvalidLimitsAndOversizedMargin() {
        const size = bounded(Qt.size(Infinity, NaN), Qt.size(NaN, 0), Qt.size(0, -10), Qt.size(80, 50), 100);
        compare(size.width, 1);
        compare(size.height, 1);
    }

    function test_drawerTargetStaysOnScreenWithExtremeInsetsAndOffsets() {
        const size = Qt.size(100, 80);
        const scene = Qt.size(800, 600);
        compareRect(LiquidGeometry.drawerTarget(0, Qt.AlignRight, 800, -1000, size, scene), Qt.rect(700, 520, 100, 80));
        compareRect(LiquidGeometry.drawerTarget(1, Qt.AlignBottom, 900, -100, size, scene), Qt.rect(0, 520, 100, 80));
        compareRect(LiquidGeometry.drawerTarget(3, Qt.AlignTop, -15, -60, size, scene), Qt.rect(0, 0, 100, 80));
    }

    function test_boundedSizeWithNoSceneHasNoVisibleExtent() {
        const size = bounded(Qt.size(100, 80), Qt.size(1, 1), Qt.size(500, 500), Qt.size(0, 0), 0);
        compare(size.width, 0);
        compare(size.height, 0);
    }

    function test_drawerTargetRejectsNonFiniteGeometry() {
        const size = Qt.size(100, 80);
        const target = LiquidGeometry.drawerTarget(3, Qt.AlignBottom, Infinity, NaN, size, Qt.size(800, 600));
        compareRect(target, Qt.rect(0, 520, 100, 80));
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(0, 0, 100, 80), Infinity, 800, 600), Qt.rect(0, 0, 100, 80));
    }

    function test_drawerFrameBleedsThroughCorners() {
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(0, 0, 100, 80), 24, 800, 600), Qt.rect(-24, -24, 124, 104));
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(700, 520, 100, 80), 24, 800, 600), Qt.rect(700, 520, 124, 104));
    }

    function test_drawerFrameBleedsBothHorizontalEdges() {
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(0, 50, 800, 80), 24, 800, 600), Qt.rect(-24, 50, 848, 80));
    }

    function test_drawerFrameLeavesInteriorRectAlone() {
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(30, 40, 100, 80), 24, 800, 600), Qt.rect(30, 40, 100, 80));
        compareRect(LiquidGeometry.drawerFrame(Qt.rect(0, 0, 100, 80), -10, 800, 600), Qt.rect(0, 0, 100, 80));
    }

    function test_halfAPixelFromAnEdgeCountsAsTouching() {
        const near = Qt.rect(0.5, 0.5, 799, 599);
        compareRect(LiquidGeometry.drawerFrame(near, 24, 800, 600), Qt.rect(-23.5, -23.5, 847, 647));
        const apart = Qt.rect(1, 1, 798, 598);
        compareRect(LiquidGeometry.drawerFrame(apart, 24, 800, 600), apart);
    }

    function test_edgeFramesReachAwayFromTheirEdge() {
        compareRect(LiquidGeometry.edgeFrame(0, 100, 400, 200, 40, 10), Qt.rect(100, 30, 300, 210));
        compareRect(LiquidGeometry.edgeFrame(1, 100, 400, 200, 1200, 10), Qt.rect(1000, 100, 210, 300));
        compareRect(LiquidGeometry.edgeFrame(2, 100, 400, 200, 800, 10), Qt.rect(100, 600, 300, 210));
        compareRect(LiquidGeometry.edgeFrame(3, 100, 400, 200, 0, 10), Qt.rect(-10, 100, 210, 300));
    }

    function test_depthIsMeasuredFromTheAttachedLine() {
        for (const [edge, contact] of [[0, 40], [1, 1200], [2, 800], [3, 0]]) {
            const frame = LiquidGeometry.edgeFrame(edge, 100, 400, 200, contact, 24);
            compare(LiquidGeometry.depthFrom(edge, frame, contact), 200);
        }
    }

    function test_onlyTheCornersAwayFromTheEdgeAreRound() {
        compare(LiquidGeometry.freeCorners(0, 1, 2), Qt.vector4d(0, 0, 2, 1));
        compare(LiquidGeometry.freeCorners(1, 1, 2), Qt.vector4d(1, 0, 0, 2));
        compare(LiquidGeometry.freeCorners(2, 1, 2), Qt.vector4d(1, 2, 0, 0));
        compare(LiquidGeometry.freeCorners(3, 1, 2), Qt.vector4d(0, 1, 2, 0));
    }

    function test_closedDrawersLieFlatAroundTheirOrigin() {
        const target = Qt.rect(100, 40, 300, 200);
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, NaN, 72, false, false), Qt.rect(214, 40, 72, 0));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, 300, 72, false, false), Qt.rect(264, 40, 72, 0));
        compareRect(LiquidGeometry.drawerClosed(2, target, 800, NaN, 72, false, false), Qt.rect(214, 800, 72, 0));
        compareRect(LiquidGeometry.drawerClosed(1, target, 1200, NaN, 72, false, false), Qt.rect(1200, 104, 0, 72));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, 9000, 72, false, false), Qt.rect(364, 40, 72, 0));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, NaN, 900, false, false), Qt.rect(100, 40, 300, 0));
    }

    function test_heldSidesStayWhereTheyAre() {
        const target = Qt.rect(800, 40, 440, 200);
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, 1000, 40, false, true), Qt.rect(980, 40, 260, 0));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, NaN, 40, false, true), Qt.rect(1200, 40, 40, 0));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, NaN, 40, true, false), Qt.rect(800, 40, 40, 0));
        compareRect(LiquidGeometry.drawerClosed(0, target, 40, 1000, 40, true, true), Qt.rect(800, 40, 440, 0));
    }

    function test_screenPositionsPlaceItemsByName_data() {
        return [
            {
                tag: "top-left",
                key: "top-left",
                point: Qt.point(12, 52)
            },
            {
                tag: "top-center",
                key: "top-center",
                point: Qt.point(350, 52)
            },
            {
                tag: "top-right",
                key: "top-right",
                point: Qt.point(688, 52)
            },
            {
                tag: "left-center",
                key: "left-center",
                point: Qt.point(12, 260)
            },
            {
                tag: "center",
                key: "center",
                point: Qt.point(350, 260)
            },
            {
                tag: "right-center",
                key: "right-center",
                point: Qt.point(688, 260)
            },
            {
                tag: "bottom-left",
                key: "bottom-left",
                point: Qt.point(12, 508)
            },
            {
                tag: "bottom-center",
                key: "bottom-center",
                point: Qt.point(350, 508)
            },
            {
                tag: "bottom-right",
                key: "bottom-right",
                point: Qt.point(688, 508)
            }
        ];
    }

    function test_screenPositionsPlaceItemsByName(data) {
        const point = LiquidGeometry.screenPosition(data.key, Qt.size(100, 80), Qt.size(800, 600), 40, 12);
        expectNear(point.x, data.point.x, "x");
        expectNear(point.y, data.point.y, "y");
    }

    function test_rectanglesOverlapOnlyWithSharedArea() {
        const panel = Qt.rect(100, 40, 200, 100);
        verify(LiquidGeometry.overlap(Qt.rect(250, 100, 100, 100), panel));
        verify(LiquidGeometry.overlap(Qt.rect(150, 60, 10, 10), panel));
        verify(!LiquidGeometry.overlap(Qt.rect(300, 40, 50, 50), panel));
        verify(!LiquidGeometry.overlap(Qt.rect(100, 0, 200, 40), panel));
    }
}
