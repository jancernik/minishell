pragma ComponentBehavior: Bound

import QtQuick

// Masks bar content wherever a higher liquid shape paints over it.
LiquidCanvas {
    property var source
    property vector2d sceneSize: Qt.vector2d(width, height)

    fragmentShader: Qt.resolvedUrl("../shaders/bar-mask.frag.qsb")
}
