import QtQuick

// Horizontal two-color gradient with rounded corners. It is dithered, so
// close colors blend smoothly where a plain Gradient shows bands.
ShaderEffect {
    property color startColor: "transparent"
    property color endColor: startColor
    property real radius: 0
    readonly property vector2d size: Qt.vector2d(width, height)

    fragmentShader: Qt.resolvedUrl("../../shaders/gradient-fill.frag.qsb")
}
