pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.services
import "OsdStatusLogic.js" as OsdStatusLogic

// Script readouts kept in status files under $XDG_RUNTIME_DIR/minishell/osd,
// for jobs such as dictation. The OSD follows the files, so a readout
// returns after a reload or restart, and one whose owner process died goes
// away. OsdStatusLogic.js describes the format.
Singleton {
    id: root

    readonly property string runtimeHome: String(Quickshell.env("XDG_RUNTIME_DIR") ?? "")
    readonly property string directory: runtimeHome.startsWith("/") ? runtimeHome + "/minishell/osd" : ""
    property bool directoryReady: false
    // How often a held readout's owner is checked.
    readonly property int ownerCheckInterval: 1000

    function initialize(): void {
        if (root.directory !== "")
            ensureDirectory.running = true;
    }

    Process {
        id: ensureDirectory
        command: ["mkdir", "-p", "-m", "700", root.directory]
        onRunningChanged: {
            if (running)
                return;
            root.directoryReady = true;
            reader.setText(JSON.stringify({
                pid: Quickshell.processId
            }));
        }
    }

    // Tells scripts which process reads the status files, so they can fall
    // back to IPC while no shell does.
    FileView {
        id: reader
        path: root.directory + "/.reader"
        atomicWrites: true
        printErrors: false
    }

    FolderListModel {
        id: folder
        folder: root.directoryReady ? "file://" + root.directory : ""
        nameFilters: ["*.json"]
        showDirs: false
        showHidden: false
    }

    Instantiator {
        model: folder

        delegate: QtObject {
            id: entry

            required property string fileName
            required property string filePath

            readonly property string key: OsdStatusLogic.keyFor(entry.fileName)
            property var status: null
            // The owner's /proc stat line; undefined until read, null once gone.
            property var ownerStat: undefined
            readonly property bool alive: OsdStatusLogic.ownerAlive(entry.status, entry.ownerStat)
            // What this entry put on screen: "hold", "final" or "".
            property string shown: ""
            property string shownMonitor: ""
            property string shownSignature: ""

            function showOn(monitor: string, held: bool, holdMs: int): bool {
                const status = entry.status;
                return OsdService.showExternal({
                    key: entry.key,
                    text: status.text,
                    icon: status.icon,
                    monitor,
                    hold: held,
                    holdMs
                });
            }

            // A readout for a monitor that is gone shows on the focused one.
            function show(holdMs: int): bool {
                const monitor = entry.status.monitor;
                if (entry.showOn(monitor, true, holdMs)) {
                    entry.shownMonitor = monitor;
                    return true;
                }
                if (monitor !== "" && entry.showOn("", true, holdMs)) {
                    entry.shownMonitor = "";
                    return true;
                }
                return false;
            }

            function clear(): void {
                if (entry.shown === "hold")
                    OsdService.dismissExternal(entry.key, entry.shownMonitor);
                entry.shown = "";
                entry.shownSignature = "";
            }

            // Applies the status. `force` shows it again, such as when the
            // monitors changed.
            function apply(force: bool): void {
                if (entry.key === "")
                    return;
                const status = entry.status;
                // A held readout waits until its owner has been read.
                if (status?.held && entry.ownerStat === undefined)
                    return;
                const now = Date.now();
                const action = OsdStatusLogic.action(status, now, entry.alive);
                const signature = OsdStatusLogic.signature(status);
                if (action === "none") {
                    entry.clear();
                    return;
                }
                if (!force && action === entry.shown && signature === entry.shownSignature)
                    return;
                if (entry.shown === "hold" && status.monitor !== entry.shownMonitor)
                    entry.clear();
                const holdMs = action === "final" ? OsdStatusLogic.remainingMs(status, now) : status.holdMs;
                if (!entry.show(holdMs)) {
                    entry.shown = "";
                    return;
                }
                if (action === "final")
                    OsdService.unlockExternal(entry.key, entry.shownMonitor);
                entry.shown = action;
                entry.shownSignature = signature;
            }

            function update(): void {
                const next = OsdStatusLogic.parse(file.text());
                if (next?.pid !== entry.status?.pid)
                    entry.ownerStat = undefined;
                entry.status = next;
                entry.apply(false);
            }

            property FileView file: FileView {
                path: entry.filePath
                watchChanges: true
                printErrors: false
                onFileChanged: reload()
                onLoaded: entry.update()
            }

            // Read on a timer, since procfs raises no change events.
            property FileView owner: FileView {
                path: entry.status?.held ? "/proc/" + entry.status.pid + "/stat" : ""
                printErrors: false
                onLoaded: {
                    entry.ownerStat = text();
                    entry.apply(false);
                }
                onLoadFailed: {
                    entry.ownerStat = null;
                    entry.apply(false);
                }
            }

            property Timer ownerTimer: Timer {
                interval: root.ownerCheckInterval
                repeat: true
                running: entry.status?.held ?? false
                onTriggered: entry.owner.reload()
            }

            // Surfaces come and go with monitors and reloads.
            property Connections surfaces: Connections {
                target: LiquidRegistry
                function onSurfacesChanged(): void {
                    Qt.callLater(() => entry.apply(true));
                }
            }

            // A removed file ends a held readout as an unlock does.
            Component.onDestruction: {
                if (entry.shown === "hold")
                    OsdService.unlockExternal(entry.key, entry.shownMonitor);
            }
        }
    }
}
