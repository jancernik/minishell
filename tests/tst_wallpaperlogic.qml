import QtQuick
import QtTest
import "../modules/workspacePreview/services/WallpaperLogic.js" as WallpaperLogic

TestCase {
    name: "WallpaperLogic"

    function test_imagesAreFoundPerMonitor() {
        compare(WallpaperLogic.images({
            "": [
                {
                    name: "DP-1",
                    displaying: {
                        image: "/pictures/a.jpg"
                    }
                },
                {
                    name: "DP-2",
                    displaying: {
                        color: "000000"
                    }
                }
            ]
        }), {
            "DP-1": "/pictures/a.jpg"
        });
    }

    function test_unexpectedAnswersGiveNoImages() {
        compare(WallpaperLogic.images(null), {});
        compare(WallpaperLogic.images({
            "": null
        }), {});
        compare(WallpaperLogic.images({
            "": [null,
                {
                    name: "DP-1"
                }
            ]
        }), {});
    }

    function test_aCopyKeepsTheProportionsOfTheScreen() {
        compare(WallpaperLogic.copySize(640, 2560, 1440).height, 360);
        compare(WallpaperLogic.copySize(640, 1440, 2560).height, 1138);
        compare(WallpaperLogic.copySize(640, 5120, 1440).height, 180);
    }

    function test_aCopyNeverTakesAnImpossibleShape_data() {
        return [
            {
                tag: "no width",
                width: 0,
                height: 1440
            },
            {
                tag: "one pixel wide",
                width: 1,
                height: 1440
            },
            {
                tag: "no height",
                width: 2560,
                height: 0
            },
            {
                tag: "one pixel high",
                width: 2560,
                height: 1
            },
            {
                tag: "nothing",
                width: 0,
                height: 0
            },
            {
                tag: "negative",
                width: -1,
                height: -1440
            },
            {
                tag: "unknown",
                width: undefined,
                height: undefined
            }
        ];
    }

    function test_aCopyNeverTakesAnImpossibleShape(data) {
        const size = WallpaperLogic.copySize(640, data.width, data.height);
        compare(size.width, 640);
        compare(size.height, 360);
    }
}
