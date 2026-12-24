pragma ComponentBehavior: Bound

import QtQuick

// Gaussian blur of a still frame, rendered at half resolution in two passes.
// The radius can animate from zero without mixing in the sharp frame.
Item {
    id: root

    property Item source: null
    // Logical pixels.
    property real radius: 0

    readonly property int _textureWidth: Math.max(1, Math.ceil(root.width / 2))
    readonly property int _textureHeight: Math.max(1, Math.ceil(root.height / 2))
    readonly property size _textureSize: Qt.size(root._textureWidth, root._textureHeight)
    readonly property real _texelRadius: root.radius / 2

    ShaderEffectSource {
        id: halfFrame

        anchors.fill: parent
        sourceItem: root.source
        textureSize: root._textureSize
        smooth: true
        visible: false
    }

    ShaderEffect {
        id: horizontalPass

        property var source: halfFrame
        property vector2d direction: Qt.vector2d(1 / root._textureSize.width, 0)
        property real radius: root._texelRadius

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/backdrop-blur.frag.qsb")
    }

    ShaderEffectSource {
        id: horizontalFrame

        anchors.fill: parent
        sourceItem: horizontalPass
        hideSource: true
        textureSize: root._textureSize
        smooth: true
        visible: false
    }

    ShaderEffect {
        property var source: horizontalFrame
        property vector2d direction: Qt.vector2d(0, 1 / root._textureSize.height)
        property real radius: root._texelRadius

        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../shaders/backdrop-blur.frag.qsb")
    }
}
