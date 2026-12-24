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
        const top = Qt.rect(836, 0.5, 300, 200);
        compareRect(LiquidGeometry.drawerBud(1, top, 0.5, 800, 600), Qt.rect(836, 0.5, 300, 100));
        compareRect(LiquidGeometry.drawerCorner(1, top, 0.5, 800, 600), Qt.rect(836, -99.5, 300, 200));
        const bottom = Qt.rect(836, 399.5, 300, 200);
        compareRect(LiquidGeometry.drawerBud(1, bottom, 0.5, 800, 600), Qt.rect(836, 499.5, 300, 100));
        compareRect(LiquidGeometry.drawerCorner(1, bottom, 0.5, 800, 600), Qt.rect(836, 499.5, 300, 200));
        const right = Qt.rect(499.5, 636, 300, 200);
        compareRect(LiquidGeometry.drawerBud(2, right, 0.5, 800, 600), Qt.rect(649.5, 636, 150, 200));
        compareRect(LiquidGeometry.drawerCorner(2, right, 0.5, 800, 600), Qt.rect(649.5, 636, 300, 200));
        const left = Qt.rect(0.5, 636, 300, 200);
        compareRect(LiquidGeometry.drawerCorner(2, left, 0.5, 800, 600), Qt.rect(-149.5, 636, 300, 200));
    }

    function test_closedDrawersParkPastTheirEdge() {
        const target = Qt.rect(100, 44, 300, 200);
        compareRect(LiquidGeometry.drawerClosed(0, target, 36, 1200, 800), Qt.rect(100, -236, 300, 200));
        compareRect(LiquidGeometry.drawerClosed(1, target, 36, 1200, 800), Qt.rect(1236, 44, 300, 200));
        compareRect(LiquidGeometry.drawerClosed(2, target, 36, 1200, 800), Qt.rect(100, 836, 300, 200));
        compareRect(LiquidGeometry.drawerClosed(3, target, 36, 1200, 800), Qt.rect(-336, 44, 300, 200));
    }

    function test_emergingDrawerNarrowsTowardItsScreenEdge() {
        const closed = Qt.rect(100, -236, 300, 200);
        compareRect(LiquidGeometry.drawerBud(0, closed, 1, 1200, 800), closed);
        compareRect(LiquidGeometry.drawerBud(0, closed, 0.5, 1200, 800), Qt.rect(175, -236, 150, 200));
        const atRight = Qt.rect(924, -236, 300, 200);
        compareRect(LiquidGeometry.drawerBud(0, atRight, 0.5, 1200, 800), Qt.rect(1074, -236, 150, 200));
        const atLeft = Qt.rect(-24, -236, 300, 200);
        compareRect(LiquidGeometry.drawerBud(0, atLeft, 0.5, 1200, 800), Qt.rect(-24, -236, 150, 200));
        const side = Qt.rect(-336, 44, 300, 200);
        compareRect(LiquidGeometry.drawerBud(3, side, 0.5, 1200, 800), Qt.rect(-336, 94, 300, 100));
    }

    function test_emergingDrawerCentersOnItsOrigin() {
        const closed = Qt.rect(900, -236, 300, 200);
        compareRect(LiquidGeometry.drawerBud(0, closed, 0.5, 1200, 800, 1000), Qt.rect(925, -236, 150, 200));
        compareRect(LiquidGeometry.drawerBud(0, closed, 0.5, 1200, 800, 1500), Qt.rect(1125, -236, 150, 200));
        const side = Qt.rect(1236, 300, 300, 200);
        compareRect(LiquidGeometry.drawerBud(1, side, 0.5, 1200, 800, 450), Qt.rect(1236, 400, 300, 100));
    }

    function test_cornerDrawerStartsInsideTheSideEdge() {
        const centered = Qt.rect(450, -236, 300, 200);
        compareRect(LiquidGeometry.drawerCorner(0, centered, 0.5, 1200, 800), centered);
        const atRight = Qt.rect(924, -236, 300, 200);
        compareRect(LiquidGeometry.drawerCorner(0, atRight, 0.5, 1200, 800), Qt.rect(1074, -236, 300, 200));
        const atLeft = Qt.rect(-24, -236, 300, 200);
        compareRect(LiquidGeometry.drawerCorner(0, atLeft, 0, 1200, 800), atLeft);
        compareRect(LiquidGeometry.drawerCorner(0, atLeft, 1, 1200, 800), Qt.rect(-324, -236, 300, 200));
        const side = Qt.rect(1236, 624, 300, 200);
        compareRect(LiquidGeometry.drawerCorner(1, side, 0.5, 1200, 800), Qt.rect(1236, 724, 300, 200));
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
}
