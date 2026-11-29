pragma Singleton

import QtQuick

// Stand-in for services/Config.qml with the one property the components read.
QtObject {
    property bool applyingValues: false
}
