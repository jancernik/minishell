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
                id: special ?? 0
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
            clients: [client(-98, 2)],
            monitors: [monitor("DP-1", 1, -98), monitor("DP-2", 2)]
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
}
