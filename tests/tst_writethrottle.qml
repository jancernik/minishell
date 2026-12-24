import QtQuick
import QtTest
import "../services"

TestCase {
    name: "WriteThrottle"

    property var written: []

    WriteThrottle {
        id: throttle
        interval: 50
    }

    function init() {
        throttle.timer.stop();
        throttle.pending = {};
        written = [];
    }

    function test_firstWriteRunsAtOnce() {
        throttle.run("output", () => written.push("a"));
        compare(written, ["a"]);
    }

    function test_burstKeepsLatestPerKey() {
        throttle.run("output", () => written.push(1));
        throttle.run("output", () => written.push(2));
        throttle.run("output", () => written.push(3));
        throttle.run("input", () => written.push("in"));
        compare(written, [1]);
        tryVerify(() => written.length === 3, 500);
        verify(written.includes(3) && written.includes("in"));
        verify(!written.includes(2));
    }
}
