pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "WallpaperLogic.js" as WallpaperLogic

// The wallpaper of each monitor, as awww reports it. Empty without awww.
Singleton {
    id: root

    property var images: ({})

    function imageFor(monitorName: string): url {
        const path = root.images[monitorName] ?? "";
        return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function refresh(): void {
        probe.request();
    }

    ProbeProcess {
        id: probe

        command: ["sh", "-c", "command -v awww >/dev/null && awww query --json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let images = {};
                try {
                    images = WallpaperLogic.images(JSON.parse(text));
                } catch (error) {
                    images = {};
                }
                if (JSON.stringify(images) !== JSON.stringify(root.images))
                    root.images = images;
            }
        }
    }

    Component.onCompleted: root.refresh()
}
