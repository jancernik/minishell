import QtQuick

// Stand-in for Quickshell's ScreencopyView, which has a picture as soon as it has a source.
Item {
    property var captureSource: null
    property bool live: false
    property size sourceSize: Qt.size(100, 100)
    readonly property bool hasContent: captureSource !== null

    function captureFrame(): void {
    }
}
