import QtQuick
import QtTest
import "../services/WallpaperLogic.js" as WallpaperLogic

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
}
