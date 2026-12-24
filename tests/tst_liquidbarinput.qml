import QtQuick
import QtTest
import "../liquid" as Liquid
import "../liquid/LiquidBarGeometry.js" as LiquidBarGeometry

TestCase {
    id: testCase
    name: "LiquidBarInput"
    when: windowShown

    Window {
        width: 800
        height: 600
        visible: true

        Item {
            id: scene
            anchors.fill: parent
            property int barClicks: 0
            property int triggerClicks: 0
            property int contentClicks: 0
            // Mirrors ChromeWindow: only shapes above the bar cover its controls.
            readonly property var barOccluders: drawer.presented && drawer.z > barButton.z ? [drawer] : []

            Item {
                id: barButton
                x: 350
                y: 0
                z: 0
                width: 100
                height: 37
                enabled: !LiquidBarGeometry.covered(Qt.rect(x, y, width, height), scene.barOccluders)
                TapHandler {
                    onTapped: scene.barClicks++
                }
            }

            Liquid.LiquidDrawer {
                id: drawer
                edge: Liquid.LiquidDrawer.Edge.Top
                alignment: Qt.AlignHCenter
                contentWidth: 360
                contentHeight: 244
                duration: 140
                deformScale: 0
                Item {
                    anchors.fill: parent
                    TapHandler {
                        onTapped: scene.contentClicks++
                    }
                }
            }

            Item {
                x: 200
                y: 5
                z: 100000
                width: 40
                height: 24
                TapHandler {
                    onTapped: scene.triggerClicks++
                }
            }
        }
    }

    function test_onlyOverlappingShapesCoverTheBar() {
        const area = Qt.rect(100, 0, 40, 37);
        verify(!LiquidBarGeometry.covered(area, []));
        verify(!LiquidBarGeometry.covered(area, [Qt.rect(140, 0, 20, 37)]));
        verify(!LiquidBarGeometry.covered(area, [Qt.rect(0, 37, 200, 50)]));
        verify(LiquidBarGeometry.covered(area, [Qt.rect(139, 10, 20, 10)]));
    }

    function test_coveredBarDoesNotReceiveInput() {
        scene.barClicks = 0;
        scene.triggerClicks = 0;
        scene.contentClicks = 0;
        mouseClick(scene, 400, 18);
        compare(scene.barClicks, 1);
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Opening);
        tryCompare(barButton, "enabled", false, 500);
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        mouseClick(scene, 400, 18);
        compare(scene.barClicks, 1);
        compare(scene.contentClicks, 1);
        mouseClick(scene, 400, 100);
        compare(scene.contentClicks, 2);
        mouseClick(scene, 220, 18);
        compare(scene.triggerClicks, 1);
        drawer.hide();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Closed, 500);
        mouseClick(scene, 400, 18);
        compare(scene.barClicks, 2);
    }

    function test_solidBarStaysAboveDrawer() {
        scene.barClicks = 0;
        barButton.z = 1000000;
        drawer.show();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Open, 500);
        verify(barButton.enabled);
        mouseClick(scene, 400, 18);
        compare(scene.barClicks, 1);
        drawer.hide();
        tryCompare(drawer, "phase", Liquid.LiquidContainer.Phase.Closed, 500);
        barButton.z = 0;
    }
}
