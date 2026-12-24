import QtQuick
import QtTest
import "../ui/components/LevelGraph.js" as LevelGraph

TestCase {
    name: "LevelGraph"

    function test_rangeFollowsDataUnlessGiven() {
        const points = [
            {
                t: 4,
                v: 1
            },
            {
                t: 1,
                v: 2
            }
        ];
        compare(LevelGraph.timeRange(points, NaN, NaN), {
            from: 1,
            to: 4
        });
        compare(LevelGraph.timeRange(points, 0, 10), {
            from: 0,
            to: 10
        });
        compare(LevelGraph.timeRange([], NaN, NaN), {
            from: 0,
            to: 0
        });
    }

    function test_coordinatesSortClampAndInset() {
        const points = [
            {
                t: 10,
                v: 150
            },
            {
                t: 0,
                v: 0
            },
            {
                t: 5,
                v: 50
            },
            {
                t: 2,
                v: NaN
            }
        ];
        const range = {
            from: 0,
            to: 10
        };
        const levels = {
            minimum: 0,
            maximum: 100
        };
        const plot = {
            width: 200,
            height: 102,
            inset: 1
        };
        const coords = LevelGraph.coordinates(points, range, levels, plot);
        compare(coords.length, 3);
        compare(coords[0], {
            x: 0,
            y: 101
        });
        compare(coords[1], {
            x: 100,
            y: 51
        });
        compare(coords[2], {
            x: 200,
            y: 1
        });
    }

    function test_linePathNeedsTwoPointsAndAreaClosesToBottom() {
        compare(LevelGraph.linePath([
            {
                x: 0,
                y: 5
            }
        ]), "");
        const coords = [
            {
                x: 0,
                y: 5
            },
            {
                x: 10,
                y: 2
            }
        ];
        compare(LevelGraph.linePath(coords), "M 0 5 L 10 2");
        compare(LevelGraph.areaPath(coords, 20), "M 0 5 L 10 2 L 10 20 L 0 20 Z");
        compare(LevelGraph.areaPath([], 20), "");
    }

    function test_coordinatesMeasureFromTheRangeStart() {
        const point = {
            t: 15,
            v: 60
        };
        const range = {
            from: 10,
            to: 20
        };
        const levels = {
            minimum: 20,
            maximum: 100
        };
        const plot = {
            width: 100,
            height: 42,
            inset: 1
        };
        compare(LevelGraph.coordinates([point], range, levels, plot), [
            {
                x: 50,
                y: 21
            }
        ]);
        range.to = 10;
        compare(LevelGraph.coordinates([point], range, levels, plot)[0].x, 0);
    }

    function test_bandsClipToRange() {
        const spans = LevelGraph.bandSpans([
            {
                from: -5,
                to: 5
            },
            {
                from: 8,
                to: 20
            },
            {
                from: 30,
                to: 40
            }
        ], {
            from: 0,
            to: 10
        }, 100);
        compare(spans, [
            {
                x: 0,
                width: 50
            },
            {
                x: 80,
                width: 20
            }
        ]);
    }
}
