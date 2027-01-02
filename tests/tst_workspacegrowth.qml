import QtQuick
import QtTest
import "../modules/workspacePreview"

TestCase {
    id: suite
    name: "WorkspaceGrowth"
    when: windowShown
    visible: true
    width: 100
    height: 100

    property int current: 0
    property bool coverComplete: true
    property var asked: []
    property int arrivals: 0
    property var first: null
    property var second: null
    property var third: null

    Repeater {
        id: tileRow
        model: 3

        delegate: Item {
            property bool coming: false
            property bool grown: false
            property int order: 0
            property string end: ""

            function grow(place: int): void {
                order = place;
                coming = true;
                grown = false;
                end = "";
            }
            function release(): void {
                if (coming)
                    end = "released";
                coming = false;
            }
            function drop(): void {
                if (coming)
                    end = "dropped";
                coming = false;
            }
        }
    }

    QtObject {
        id: picture

        function isComplete(): bool {
            return suite.coverComplete;
        }
    }

    Connections {
        id: coveredFrames

        property int count: 0

        target: suite.Window.window
        enabled: growth.coverOpacity === 1 && suite.asked.length === 0

        function onFrameSwapped(): void {
            coveredFrames.count++;
        }
    }

    WorkspaceGrowth {
        id: growth
        current: suite.current
        tiles: tileRow
        cover: picture
        onSwitchRequested: index => suite.asked = suite.asked.concat(index)
        onArrived: {
            suite.verify(growth.heading >= 0);
            suite.arrivals++;
        }
    }

    function reachFull(index: int): void {
        const tile = growth.tileAt(index);
        growth.hidden(index);
        tile.grown = true;
        growth.finished(index);
    }

    function initTestCase() {
        suite.first = tileRow.itemAt(0);
        suite.second = tileRow.itemAt(1);
        suite.third = tileRow.itemAt(2);
    }

    function init() {
        growth.letGo();
        tryCompare(growth, "active", false);
        suite.current = 0;
        suite.coverComplete = true;
        suite.asked = [];
        suite.arrivals = 0;
        for (const tile of [suite.first, suite.second, suite.third]) {
            tile.coming = false;
            tile.grown = false;
            tile.end = "";
        }
    }

    function test_switchesUnderTheCoverBeforeThePictureIsGrown() {
        growth.go(1, true);
        compare(suite.asked, []);
        tryCompare(suite, "asked", [1]);
        compare(growth.coverOpacity, 1);
        verify(!suite.second.grown);
        suite.current = 1;
        compare(growth.leaving, 0);
        compare(suite.second.end, "");
        reachFull(1);
        compare(suite.second.end, "released");
        compare(growth.coverOpacity, 0);
        verify(!growth.active);
        compare(suite.asked, [1]);
    }

    function test_withoutACoverTheSwitchWaitsForThePicture() {
        growth.go(1, false);
        wait(80);
        compare(suite.asked, []);
        growth.hidden(1);
        compare(suite.asked, [1]);
        compare(growth.coverOpacity, 0);
    }

    function test_anIncompleteCoverIsNotShown() {
        suite.coverComplete = false;
        growth.go(1, true);
        wait(80);
        compare(growth.coverOpacity, 0);
        compare(suite.asked, []);
        suite.coverComplete = true;
        tryCompare(suite, "asked", [1]);
        compare(growth.coverOpacity, 1);
    }

    function test_arrivingAfterThePictureIsGrownEndsIt() {
        growth.go(1, false);
        reachFull(1);
        compare(suite.second.end, "");
        compare(suite.arrivals, 0);
        suite.current = 1;
        compare(suite.second.end, "released");
        compare(suite.arrivals, 1);
        verify(!growth.active);
    }

    function test_aSecondChoiceGrowsOverTheFirst() {
        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        growth.go(2, true);
        tryCompare(suite, "asked", [1, 2]);
        verify(suite.third.order > suite.second.order);
        suite.current = 1;
        verify(suite.second.coming);
        verify(suite.third.coming);
        reachFull(1);
        verify(suite.second.coming);
        suite.current = 2;
        reachFull(2);
        compare(suite.second.end, "dropped");
        compare(suite.third.end, "released");
        compare(growth.leaving, 0);
    }

    function test_anotherWorkspaceMakesThePictureGiveWay() {
        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        suite.current = 2;
        compare(suite.second.end, "released");
        compare(growth.heading, -1);
        compare(suite.arrivals, 0);
        tryCompare(growth, "coverOpacity", 0);
    }

    function test_aSwitchThatNeverComesIsGivenUp() {
        growth.go(1, true);
        reachFull(1);
        compare(suite.asked, [1]);
        compare(suite.second.end, "");
        tryCompare(suite.second, "end", "released", 1500);
        verify(growth.heading < 0);
    }

    function test_asksOnlyOnceForEachChoice() {
        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        growth.hidden(1);
        growth.hidden(1);
        compare(suite.asked, [1]);
    }

    function test_aSecondChoiceWithoutACoverWaitsForItsPicture_data() {
        return [
            {
                tag: "before the first cover is there",
                complete: false,
                asked: []
            },
            {
                tag: "under the first cover",
                complete: true,
                asked: [1]
            }
        ];
    }

    function test_aSecondChoiceWithoutACoverWaitsForItsPicture(data) {
        suite.coverComplete = data.complete;
        growth.go(1, true);
        if (data.complete)
            tryCompare(suite, "asked", [1]);
        growth.go(2, false);
        suite.coverComplete = true;
        wait(120);
        compare(suite.asked, data.asked);
        growth.hidden(1);
        compare(suite.asked, data.asked);
        growth.hidden(2);
        compare(suite.asked, data.asked.concat(2));
    }

    // The last frame before the switch only goes out once the one with the cover was shown.
    function test_theCoverIsOnScreenBeforeTheSwitch() {
        coveredFrames.count = 0;
        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        verify(coveredFrames.count >= 2, coveredFrames.count);
    }

    function test_aChoiceIsTakenBackOnlyBeforeTheSwitch() {
        suite.coverComplete = false;
        growth.go(1, true);
        verify(growth.pending);
        growth.cancel();
        compare(growth.heading, -1);
        compare(suite.second.end, "released");
        suite.coverComplete = true;
        wait(80);
        compare(suite.asked, []);

        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        verify(!growth.pending);
        growth.cancel();
        compare(growth.heading, 1);
    }

    function test_anotherPictureThatIsGrownEndsNothing() {
        growth.go(1, true);
        tryCompare(suite, "asked", [1]);
        growth.finished(2);
        wait(600);
        compare(growth.heading, 1);
        compare(suite.second.end, "");
    }
}
