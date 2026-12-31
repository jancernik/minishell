pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import qs.services
// Makes the types in a module's folder known. A file there is read once something uses it.
import qs.modules.web // qmllint disable unused-imports
import "ModuleList.js" as ModuleList

// Starts the modules that are turned on. One that is off costs nothing: none of its files
// are compiled.
Scope {
    Variants {
        model: ModuleList.modules

        Scope {
            id: slot

            required property var modelData
            readonly property bool enabled: Config.boolValue(slot.modelData.name + ".enabled", false)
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
