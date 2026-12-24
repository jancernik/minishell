pragma Singleton

import QtQuick

QtObject {
    property bool ready: false
    property var defaultAudioSink: null
    property var defaultAudioSource: null
    property var preferredDefaultAudioSink: null
    property var preferredDefaultAudioSource: null
    property QtObject nodes: QtObject {
        property var values: []
    }
}
