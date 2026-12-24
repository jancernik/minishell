import QtQuick
import QtTest
import "../ui/components"

TestCase {
    name: "ExclusiveGroup"

    Item {
        id: volume
    }
    Item {
        id: battery
    }
    UiExclusiveGroup {
        id: held
        hold: 250
    }
    UiExclusiveGroup {
        id: instant
    }

    function init() {
        held.clear();
        instant.clear();
    }

    // Leaving one item and entering the next swaps them at once.
    function test_swapsInOneStep() {
        held.enter(volume);
        held.leave(volume);
        held.enter(battery);
        compare(held.current, battery);
        verify(!held.timer.running);
    }

    function test_enterBeforeLeaveKeepsTheNewItem() {
        held.enter(volume);
        held.enter(battery);
        held.leave(volume);
        compare(held.current, battery);
        verify(!held.timer.running);
    }

    function test_leavingReleasesAfterHold() {
        held.enter(volume);
        held.leave(volume);
        compare(held.current, volume);
        tryCompare(held, "current", null, 1000);
    }

    function test_leavingWithoutHoldReleasesAtOnce() {
        instant.enter(volume);
        instant.leave(volume);
        compare(instant.current, null);
    }

    function test_selectAndClearSkipTheHold() {
        held.enter(volume);
        held.leave(volume);
        held.select(battery);
        compare(held.current, battery);
        verify(!held.timer.running);
        held.clear();
        compare(held.current, null);
        verify(!held.timer.running);
    }
}
