pragma Singleton

import QtQuick

// Stand-in for services/WallpaperService.qml with one image for every monitor.
QtObject {
    property url image: ""

    function imageFor(_monitorName: string): url {
        return image;
    }
    function refresh(): void {
    }
}
