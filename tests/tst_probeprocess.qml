import QtQuick
import QtTest
import "../services" as Services

TestCase {
    name: "ProbeProcess"

    Services.ProbeProcess {
        id: probe
    }

    function init() {
        if (probe.running)
            probe.finish();
        probe._rerun = false;
        probe.starts = 0;
    }

    function test_requestStartsIdleProcess() {
        probe.request();
        verify(probe.running);
        compare(probe.starts, 1);
        probe.finish();
        verify(!probe.running);
        compare(probe.starts, 1);
    }

    function test_requestsWhileRunningCoalesceIntoOneRerun() {
        probe.request();
        probe.request();
        probe.request();
        compare(probe.starts, 1);
        probe.finish();
        verify(probe.running);
        compare(probe.starts, 2);
        probe.finish();
        verify(!probe.running);
        compare(probe.starts, 2);
    }

    function test_busyStaysTrueAcrossRerun() {
        const seen = [];
        const record = () => seen.push(probe.busy);
        probe.busyChanged.connect(record);
        probe.request();
        probe.request();
        probe.finish();
        verify(probe.busy);
        probe.finish();
        probe.busyChanged.disconnect(record);
        compare(seen, [true, false]);
    }
}
