import Quickshell.Io

// A process that reads some state. A request made while it runs starts one
// more run once it ends, so the last result always postdates the last request.
Process {
    id: root

    property bool _rerun: false
    // Running, or about to run again.
    readonly property bool busy: root.running || root._rerun

    function request(): void {
        if (root.running)
            root._rerun = true;
        else
            root.running = true;
    }

    // `running` is set before the flag is cleared, so `busy` stays true
    // across the restart.
    onRunningChanged: {
        if (root.running || !root._rerun)
            return;
        root.running = true;
        root._rerun = false;
    }
}
