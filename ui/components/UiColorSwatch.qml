pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// A color chip. Translucent colors show a checkerboard behind them.
Item {
    id: root

    property color color: "#000000"
    property real radius: UiMetrics.iconRadius

    implicitWidth: 26
    implicitHeight: 26
    Accessible.ignored: true

    onColorChanged: chip.requestPaint()
    onRadiusChanged: chip.requestPaint()

    Canvas {
        id: chip
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.beginPath();
            c.roundedRect(0, 0, width, height, root.radius, root.radius);
            c.clip();
            if (root.color.a < 1) {
                const cell = 4;
                for (let y = 0; y < height; y += cell) {
                    for (let x = 0; x < width; x += cell) {
                        c.fillStyle = (x / cell + y / cell) % 2 === 0 ? "#5a5a5a" : "#3a3a3a";
                        c.fillRect(x, y, cell, cell);
                    }
                }
            }
            c.fillStyle = Qt.rgba(root.color.r, root.color.g, root.color.b, root.color.a);
            c.fillRect(0, 0, width, height);
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
    }
}
