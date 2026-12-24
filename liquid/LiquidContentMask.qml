import QtQuick

// A layer effect that cuts panel content to the panel's frame, given in the
// layered item's coordinates.
ShaderEffect {
    property var source
    property rect frameRect
    property vector4d radii

    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector4d frame: {
        const rect = frameRect;
        return Qt.vector4d(rect.x + rect.width / 2, rect.y + rect.height / 2, rect.width / 2, rect.height / 2);
    }

    fragmentShader: Qt.resolvedUrl("../shaders/panel-content.frag.qsb")
}
