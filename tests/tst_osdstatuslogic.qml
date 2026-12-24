import QtQuick
import QtTest
import "../services/OsdStatusLogic.js" as OsdStatusLogic

TestCase {
    name: "OsdStatusLogic"

    function status(overrides) {
        return JSON.stringify(Object.assign({
            version: 1,
            pid: 4242,
            pidStart: 777,
            held: true,
            text: "Recording…",
            icon: "mic",
            monitor: "DP-1",
            holdMs: 3000,
            updatedAt: 10000
        }, overrides ?? {}));
    }

    function statLine(start) {
        const fields = ["S", "1", "4242", "4242", "0", "-1", "4194560", "100", "0", "0", "0", "5", "1", "0", "0", "20", "0", "1", "0", String(start), "1000"];
        return "4242 (python3 main) " + fields.join(" ");
    }

    function test_parsesValidStatus() {
        const parsed = OsdStatusLogic.parse(status());
        compare(parsed.pid, 4242);
        compare(parsed.pidStart, 777);
        compare(parsed.held, true);
        compare(parsed.text, "Recording…");
        compare(parsed.icon, "mic");
        compare(parsed.monitor, "DP-1");
        compare(parsed.holdMs, 3000);
    }

    function test_optionalFieldsDefault() {
        const parsed = OsdStatusLogic.parse(JSON.stringify({
            version: 1,
            pid: 9,
            held: false,
            text: "  Done  ",
            updatedAt: 1
        }));
        compare(parsed.pidStart, -1);
        compare(parsed.icon, "");
        compare(parsed.monitor, "");
        compare(parsed.holdMs, 3000);
        compare(parsed.text, "Done");
    }

    function test_rejectsInvalidStatus() {
        compare(OsdStatusLogic.parse("not json"), null);
        compare(OsdStatusLogic.parse("[]"), null);
        compare(OsdStatusLogic.parse(status({
            version: 2
        })), null);
        compare(OsdStatusLogic.parse(status({
            pid: 0
        })), null);
        compare(OsdStatusLogic.parse(status({
            pid: "4242"
        })), null);
        compare(OsdStatusLogic.parse(status({
            held: "yes"
        })), null);
        compare(OsdStatusLogic.parse(status({
            text: "   "
        })), null);
        compare(OsdStatusLogic.parse(status({
            holdMs: 100
        })), null);
        compare(OsdStatusLogic.parse(status({
            updatedAt: "now"
        })), null);
        compare(OsdStatusLogic.parse(status({
            pidStart: 1.5
        })), null);
    }

    function test_onlyJsonFilesNameAKey() {
        compare(OsdStatusLogic.keyFor("dictate.json"), "dictate");
        compare(OsdStatusLogic.keyFor("dictate.json.tmp"), "");
        compare(OsdStatusLogic.keyFor(".json"), "");
        compare(OsdStatusLogic.keyFor("x".repeat(65) + ".json"), "");
    }

    function test_startTimeSkipsCommandWithSpacesAndParens() {
        compare(OsdStatusLogic.startTime(statLine(777)), 777);
        compare(OsdStatusLogic.startTime("4242 (a) b) c) S " + "1 ".repeat(18) + "888 0"), 888);
        compare(OsdStatusLogic.startTime(""), -1);
        compare(OsdStatusLogic.startTime(null), -1);
    }

    function test_ownerAliveChecksStartTime() {
        const parsed = OsdStatusLogic.parse(status());
        verify(OsdStatusLogic.ownerAlive(parsed, statLine(777)));
        verify(!OsdStatusLogic.ownerAlive(parsed, statLine(778)));
        verify(!OsdStatusLogic.ownerAlive(parsed, null));
        const unpinned = OsdStatusLogic.parse(status({
            pidStart: undefined
        }));
        verify(OsdStatusLogic.ownerAlive(unpinned, statLine(1)));
    }

    function test_unreadableOwnersAreNotAlive() {
        const unpinned = OsdStatusLogic.parse(status({
            pidStart: undefined
        }));
        verify(!OsdStatusLogic.ownerAlive(unpinned, undefined));
        verify(!OsdStatusLogic.ownerAlive(unpinned, "garbage"));
        verify(!OsdStatusLogic.ownerAlive(null, statLine(1)));
    }

    function test_heldReadoutsLastWhileTheirOwnerLives() {
        const held = OsdStatusLogic.parse(status());
        compare(OsdStatusLogic.action(held, 50000, true), "hold");
        compare(OsdStatusLogic.action(held, 50000, false), "none");
        const last = OsdStatusLogic.parse(status({
            held: false
        }));
        compare(OsdStatusLogic.action(last, 12000, false), "final");
        compare(OsdStatusLogic.action(last, 13000, true), "none");
        compare(OsdStatusLogic.action(null, 0, true), "none");
    }

    function test_lastReadoutsKeepWhatIsLeftOfTheirHold() {
        const last = OsdStatusLogic.parse(status({
            held: false
        }));
        compare(OsdStatusLogic.remainingMs(last, 11000), 2000);
        compare(OsdStatusLogic.remainingMs(last, 12900), 500);
        compare(OsdStatusLogic.remainingMs(last, 5000), 3000);
    }

    function test_signatureFollowsVisibleFields() {
        const a = OsdStatusLogic.parse(status());
        const b = OsdStatusLogic.parse(status({
            updatedAt: 99999
        }));
        const c = OsdStatusLogic.parse(status({
            text: "Transcribing…"
        }));
        compare(OsdStatusLogic.signature(a), OsdStatusLogic.signature(b));
        verify(OsdStatusLogic.signature(a) !== OsdStatusLogic.signature(c));
        compare(OsdStatusLogic.signature(null), "");
    }
}
