pragma Singleton

import QtQuick

// Stand-in for services/OsdService.qml that records each request.
QtObject {
    property var levelRequests: []
    property var messageRequests: []
    // Each as "kind from picked".
    property var deviceRequests: []
    property var withheldKeys: []
    // Off when no monitor has a readout.
    property bool shows: true

    function reset(): void {
        levelRequests = [];
        messageRequests = [];
        deviceRequests = [];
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

    function showDevices(kind: string, from: string, picked: string, _monitorName = ""): bool {
        deviceRequests = deviceRequests.concat([[kind, from, picked].join(" ")]);
        return shows;
    }
}
