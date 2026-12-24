pragma ComponentBehavior: Bound

import Quickshell

Scope {
    id: root

    required property var modelData

    CornerWindow {
        screen: root.modelData
        top: true
    }

    CornerWindow {
        screen: root.modelData
        top: false
    }
}
