import QtQuick
import QtTest
import "../services/HyprlandLogic.js" as HyprlandLogic

TestCase {
    name: "HyprlandLogic"

    function client(workspace, fullscreen) {
        return {
            workspace: {
                id: workspace
            },
            fullscreen
        };
    }

    function monitor(name, active, special) {
        return {
            name,
            activeWorkspace: {
                id: active
            },
            specialWorkspace: {
                name: special ?? ""
            }
        };
    }

    function test_onlyFullscreenModeTwoCovers() {
        const covered = HyprlandLogic.coverage({
            clients: [client(1, 1), client(2, 2)],
            monitors: [monitor("DP-1", 1), monitor("DP-2", 2)]
        });
        compare(covered, {
            "DP-1": false,
            "DP-2": true
        });
    }

    function test_openSpecialWorkspaceCovers() {
        const covered = HyprlandLogic.coverage({
            clients: [
                {
                    workspace: {
                        name: "special:chat"
                    },
                    fullscreen: 2
                }
            ],
            monitors: [monitor("DP-1", 1, "special:chat"), monitor("DP-2", 2, "special:home")]
        });
        compare(covered, {
            "DP-1": true,
            "DP-2": false
        });
    }

    function test_unexpectedAnswersGiveNoCoverage() {
        compare(HyprlandLogic.coverage(null), null);
        compare(HyprlandLogic.coverage({
            clients: []
        }), null);
        compare(HyprlandLogic.coverage({
            clients: {},
            monitors: []
        }), null);
        compare(HyprlandLogic.coverage({
            clients: [null,
                {}
            ],
            monitors: [monitor("DP-1", 1)]
        }), {
            "DP-1": false
        });
    }

    function test_aWindowOfAnySizeOccupiesItsWorkspace() {
        const client = {
            size: [1, -5],
            workspace: {
                id: 3
            }
        };
        compare(HyprlandLogic.occupied({
            clients: [client]
        }), [3]);
    }

    function test_occupiedWorkspacesAreListedOnceWithoutSpecialOnes() {
        const on = id => ({
                    workspace: {
                        id
                    }
                });
        const special = {
            workspace: {
                name: "special:chat"
            }
        };
        compare(HyprlandLogic.occupied({
            clients: [on(4), on(1), on(4), on(-98), special, null]
        }), [1, 4]);
        compare(HyprlandLogic.occupied(null), []);
    }

    function test_monitorOnANamedWorkspaceIsUnnumbered() {
        const on = (name, id) => ({
                    name,
                    activeWorkspace: {
                        id
                    }
                });
        compare(HyprlandLogic.unnumberedMonitors({
            monitors: [on("A", 3), on("B", -1337), on("C", undefined)]
        }), ["B", "C"]);
        compare(HyprlandLogic.unnumberedMonitors(null), []);
    }

    function test_onlySoundKeysOfThisShellAreRead() {
        compare(HyprlandLogic.soundKey("minishell-sound:output:7"), {
            kind: "output",
            press: 7
        });
        compare(HyprlandLogic.soundKey("minishell-sound:input:12").kind, "input");
        compare(HyprlandLogic.soundKey("minishell-sound:done").kind, "done");
        for (const other of ["minishell-sound:output", "minishell-sound:output:0", "minishell-sound:both:1", "minishell-sound:done:1", "minishell-workspace:3", undefined])
            compare(HyprlandLogic.soundKey(other), null);
    }

    function test_monitorsWithAnOpenSpecialWorkspace() {
        compare(HyprlandLogic.specialMonitors({
            monitors: [
                {
                    name: "DP-1",
                    specialWorkspace: {
                        id: 0,
                        name: ""
                    }
                },
                {
                    name: "DP-2",
                    specialWorkspace: {
                        address: "special:chat",
                        name: "special:chat"
                    }
                },
                {
                    name: "DP-3"
                }
            ]
        }), ["DP-2"]);
        compare(HyprlandLogic.specialMonitors(null), []);
    }
}
