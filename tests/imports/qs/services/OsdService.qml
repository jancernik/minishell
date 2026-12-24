pragma Singleton

import QtQuick

// Stand-in for services/OsdService.qml that records each request.
QtObject {
    property var levelRequests: []
    property var messageRequests: []

    function reset(): void {
        levelRequests = [];
        messageRequests = [];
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
}
