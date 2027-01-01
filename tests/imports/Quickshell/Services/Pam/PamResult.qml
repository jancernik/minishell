pragma Singleton

import QtQuick

// Stand-in for the results of Quickshell's PamContext.
QtObject {
    enum Enum {
        Success,
        Failed,
        Error,
        MaxTries
    }
}
