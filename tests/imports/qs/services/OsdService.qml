pragma Singleton

import QtQuick

// Stand-in for services/OsdService.qml that records each request.
QtObject {
    property var levelRequests: []
    property var messageRequests: []
    // Each as "kind part".
    property var soundRequests: []
    property var withheldKeys: []
    // Off when no monitor has a readout.
    property bool shows: true

    function reset(): void {
        levelRequests = [];
        messageRequests = [];
        soundRequests = [];
        withheldKeys = [];
        shows = true;
    }

    function showLevel(payload, monitorName = ""): bool {
        levelRequests = levelRequests.concat([
            {
                payload,
                monitorName
            }
        ]);
        return true;
    }

    function showMessage(payload, monitorName = ""): bool {
        messageRequests = messageRequests.concat([
            {
                payload,
                monitorName
            }
        ]);
        return true;
    }

    function isWithheld(key: string): bool {
        return withheldKeys.includes(key);
    }

    function showSound(kind: string, part: string, _monitorName = ""): bool {
        soundRequests = soundRequests.concat([kind + " " + part]);
        return shows;
    }
}
