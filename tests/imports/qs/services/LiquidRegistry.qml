pragma Singleton

import QtQuick

// Stand-in for services/LiquidRegistry.qml without other surfaces.
QtObject {
    readonly property bool anyModalActive: false

    function monitorName(surface: var): string {
        return surface?.monitorName ?? "";
    }
}
