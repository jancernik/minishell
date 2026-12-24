pragma ComponentBehavior: Bound

import QtQuick

// Masks bar content wherever a higher liquid shape paints over it.
LiquidCanvas {
    property var source

    fragmentShader: Qt.resolvedUrl("../shaders/bar-mask.frag.qsb")
}
