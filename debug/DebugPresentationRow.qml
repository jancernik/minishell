pragma ComponentBehavior: Bound

import QtQuick
import qs.debug
import qs.services
import qs.ui.components

// Opens and closes one presentation on the panel's monitor.
UiControlRow {
    id: root

    required property string presentationId
    readonly property var target: LiquidRegistry.presentation(root.presentationId, DebugState.monitor)

    UiSwitch {
        id: toggle
        text: root.title
        enabled: root.target !== null
        onToggled: LiquidRegistry.toggle(root.presentationId, DebugState.monitor)
    }

    Binding {
        target: toggle
        property: "checked"
        value: root.target?.open ?? false
    }
}
