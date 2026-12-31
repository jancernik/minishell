import QtQuick
import QtTest
import qs.services
import qs.theme
import "../ui/bar" as Bar

Rectangle {
    id: scene
    width: 1000
    height: 400
    color: "#808080"

    TestCase {
        id: testCase
        name: "SpecialPanelEdge"
        when: windowShown

        readonly property var panel: ({
                monitor: "A",
                x: 200,
                y: 40,
                width: 500
            })

        Component {
            id: edgeComponent

            Bar.SpecialPanelEdge {
                monitorName: "A"
            }
        }

        function init() {
            Theme.liquidMotionDuration = 300;
        }

        function cleanup() {
            HyprlandService.specialPanels = [];
        }

        function test_itFollowsThePanelOfItsMonitor() {
            const edge = createTemporaryObject(edgeComponent, scene);
            verify(!edge.visible);
            HyprlandService.specialPanels = [Object.assign({}, panel, {
                    monitor: "B"
                })];
            verify(!edge.visible);
            HyprlandService.specialPanels = [panel];
            tryCompare(edge, "progress", 1);
            verify(edge.visible);
            compare([edge.x, edge.y, edge.width], [200, 40, 500]);
        }

        function test_theCurvesStayInPlaceWhileTheyShrink() {
            const edge = createTemporaryObject(edgeComponent, scene);
            HyprlandService.specialPanels = [panel];
            tryCompare(edge, "progress", 1);
            HyprlandService.specialPanels = [];
            compare([edge.x, edge.width], [200, 500]);
            verify(edge.visible);
            tryCompare(edge, "visible", false);
        }

        function test_theyMeetTheBarAndLeaveThePanelFree() {
            const edge = createTemporaryObject(edgeComponent, scene);
            HyprlandService.specialPanels = [panel];
            tryCompare(edge, "progress", 1);
            const picture = grabImage(scene);
            const black = (x, y) => Qt.colorEqual(picture.pixel(x, y), "#000000");
            // Beside the panel, close to the bar and further down.
            verify(black(200 - 3, 41));
            verify(!black(200 - Theme.morphRadius + 4, 40 + Theme.morphRadius - 4));
            // The panel's own corner, and what the window shows.
            verify(black(201, 41));
            verify(!black(200 + Theme.surfaceRadius, 40 + Theme.surfaceRadius));
            // The same on the other side.
            verify(black(700 + 2, 41));
            verify(black(698, 41));
            verify(!black(700 - Theme.surfaceRadius, 40 + Theme.surfaceRadius));
        }
    }
}
