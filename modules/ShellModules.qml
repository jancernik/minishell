pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services
// These make the types in the modules' folders known. A file there is read once something
// uses it.
import qs.modules.lock // qmllint disable unused-imports
import qs.modules.web // qmllint disable unused-imports
import qs.modules.workspacePreview // qmllint disable unused-imports
import "ModuleList.js" as ModuleList

// Starts the modules that are turned on. One that is off costs nothing: none of its files
// are compiled.
Scope {
    Variants {
        model: ModuleList.modules

        Scope {
            id: slot

            required property var modelData
            readonly property bool enabled: Config.boolValue(slot.modelData.settings + ".enabled", false)
            // It was on in the settings, not only in the file read at the start.
            property bool confirmed: false

            onEnabledChanged: {
                if (slot.enabled)
                    slot.confirmed = true;
            }
            Component.onCompleted: slot.confirmed = slot.enabled

            LazyLoader {
                active: slot.confirmed || Modules.enabledAtStart.includes(slot.modelData.name)
                source: Qt.resolvedUrl(slot.modelData.source)
            }

            // What a module has loaded stays until the shell ends.
            SavedRestart {
                wanted: slot.confirmed && !slot.enabled
            }
        }
    }
}
