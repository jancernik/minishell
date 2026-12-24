import QtQuick
import QtTest
import "../services/Lists.js" as Lists

TestCase {
    name: "Lists"

    function test_sameNeedsEqualItemsInOrder() {
        const a = {};
        const b = {};
        verify(Lists.same([], []));
        verify(Lists.same([a, b], [a, b]));
        verify(!Lists.same([a, b], [b, a]));
        verify(!Lists.same([a, b], [a, a]));
        verify(!Lists.same([a], [a, b]));
        verify(!Lists.same([a, b], [a]));
        verify(!Lists.same([a], [b]));
    }

    function test_ownersAreHeldOnceAndReleasedByName() {
        const one = Lists.withOwner([], "DP-1", true);
        compare(one, ["DP-1"]);
        compare(Lists.withOwner(one, "DP-1", true), ["DP-1"]);
        const two = Lists.withOwner(one, "DP-2", true);
        compare(two, ["DP-1", "DP-2"]);
        compare(Lists.withOwner(two, "DP-1", false), ["DP-2"]);
        compare(Lists.withOwner(two, "DP-3", false), two);
        compare(one, ["DP-1"]);
    }
}
