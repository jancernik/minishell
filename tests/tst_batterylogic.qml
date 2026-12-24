import QtQuick
import QtTest
import "../services/BatteryLogic.js" as BatteryLogic

TestCase {
    name: "BatteryLogic"

    function test_stateTextNamesThePowerSource() {
        compare(BatteryLogic.stateText(BatteryLogic.Discharging, true), "On battery");
        compare(BatteryLogic.stateText(BatteryLogic.Charging, false), "Charging");
        compare(BatteryLogic.stateText(BatteryLogic.FullyCharged, false), "Fully charged");
        compare(BatteryLogic.stateText(BatteryLogic.PendingCharge, false), "Plugged in");
        compare(BatteryLogic.stateText(BatteryLogic.Unknown, false), "Plugged in");
        compare(BatteryLogic.stateText(BatteryLogic.Unknown, true), "On battery");
        compare(BatteryLogic.stateText(BatteryLogic.PendingCharge, true), "Plugged in");
        compare(BatteryLogic.stateText(BatteryLogic.Discharging, false), "On battery");
    }

    function test_estimatesReadAsHoursAndMinutes() {
        compare(BatteryLogic.duration(13200), "3 h 40 min");
        compare(BatteryLogic.duration(3600), "1 h");
        compare(BatteryLogic.duration(20), "1 min");
        compare(BatteryLogic.duration(0), "");
        compare(BatteryLogic.estimate(BatteryLogic.Discharging, 1500, 0), "25 min left");
        compare(BatteryLogic.estimate(BatteryLogic.Charging, 0, 2400), "40 min to full");
        compare(BatteryLogic.estimate(BatteryLogic.FullyCharged, 0, 0), "");
        compare(BatteryLogic.estimate(BatteryLogic.Discharging, 0, 0), "");
    }

    function test_samplesDropUnknownRows() {
        const known = BatteryLogic.samples([[30, 50, 2], [10, 0, 0], [20, 60, 1], "bad"]);
        compare(known.map(sample => sample.t), [20, 30]);
        compare(known[0].state, BatteryLogic.Charging);
    }

    function test_pointsCoverTheWindowEdgeToEdge() {
        const known = BatteryLogic.samples([[0, 90, 2], [150, 80, 2], [180, 70, 2]]);
        const points = BatteryLogic.points(known, 100, 200, 65);
        compare(points.map(point => point.t), [100, 150, 180, 200]);
        compare(points[0].v, 90);
        compare(points[3].v, 65);
        const edges = BatteryLogic.samples([[100, 90, 2], [200, 80, 2], [201, 70, 2]]);
        compare(BatteryLogic.points(edges, 100, 200, NaN).map(point => [point.t, point.v]), [[100, 90], [200, 80]]);
        compare(BatteryLogic.points([], 100, 200, 65), []);
    }

    function test_bandsSpanThePluggedInTime() {
        const known = BatteryLogic.samples([[0, 50, 2], [110, 55, 1], [140, 80, 4], [160, 78, 2], [180, 90, 1]]);
        compare(BatteryLogic.bands(known, 100, 200, true), [
            {
                from: 110,
                to: 160
            },
            {
                from: 180,
                to: 200
            }
        ]);
        compare(BatteryLogic.bands(known, 100, 200, false).length, 1);
        const before = BatteryLogic.samples([[50, 40, 1], [150, 60, 2]]);
        compare(BatteryLogic.bands(before, 100, 200, false), [
            {
                from: 100,
                to: 150
            }
        ]);
    }

    function test_lastFullIsWhenTheBatteryReachedIt() {
        const known = BatteryLogic.samples([[10, 100, 4], [20, 90, 2], [30, 100, 4], [40, 100, 4], [50, 95, 2]]);
        compare(BatteryLogic.lastFull(known), 30);
        compare(BatteryLogic.lastFull(BatteryLogic.samples([[10, 100, 4], [20, 100, 4]])), 10);
        verify(isNaN(BatteryLogic.lastFull(BatteryLogic.samples([[10, 90, 2]]))));
        verify(isNaN(BatteryLogic.lastFull([])));
    }

    function test_graphLabelsEndNow() {
        const now = new Date(2026, 9, 4, 12, 30).getTime() / 1000;
        compare(BatteryLogic.labels(now, 24, 5, false), ["12:00", "18:00", "00:00", "06:00", "Now"]);
        compare(BatteryLogic.labels(now, 24, 5, true)[0], "12 PM");
    }

    function test_timesNameTheDayWhenItIsNotToday() {
        const now = new Date(2026, 9, 4, 12, 30).getTime() / 1000;
        compare(BatteryLogic.whenText(new Date(2026, 9, 4, 8, 5).getTime() / 1000, now, false), "08:05");
        compare(BatteryLogic.whenText(new Date(2026, 9, 3, 21, 0).getTime() / 1000, now, true), "Yesterday 9:00 PM");
        compare(BatteryLogic.whenText(new Date(2026, 9, 1, 7, 0).getTime() / 1000, now, false), "Thu 07:00");
        compare(BatteryLogic.whenText(new Date(2026, 9, 4, 0, 5).getTime() / 1000, now, true), "12:05 AM");
        compare(BatteryLogic.whenText(new Date(2026, 9, 4, 12, 0).getTime() / 1000, now, true), "12:00 PM");
        compare(BatteryLogic.whenText(NaN, now, false), "");
    }

    function test_upowerPathsAndRepliesParse() {
        compare(BatteryLogic.devicePath("BAT0"), "/org/freedesktop/UPower/devices/battery_BAT0");
        compare(BatteryLogic.devicePath(""), "");
        compare(BatteryLogic.historyRows('{"type":"a(udu)","data":[[[1,2,3]]]}'), [[1, 2, 3]]);
        compare(BatteryLogic.historyRows("nope"), []);
    }
}
