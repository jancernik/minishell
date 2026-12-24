pragma ComponentBehavior: Bound

import QtQuick
import qs.debug
import qs.liquid
import qs.theme
import "../liquid/LiquidGeometry.js" as LiquidGeometry

// Lab presentations and probes placed in one monitor's chrome surface.
LiquidShapeGroup {
    id: root

    required property var modelData

    function cardPosition(itemWidth: real, itemHeight: real): point {
        const size = Qt.size(itemWidth, itemHeight);
        const scene = Qt.size(width, height);
        return LiquidGeometry.screenPosition(DebugState.cardPosition, size, scene, Theme.barHeight, 12);
    }

    parent: modelData.contentItem

    LiquidDrawerDemo {}

    UiGalleryDrawer {}

    LiquidLinkedDrawerDemo {}

    LiquidLabCard {
        objectName: "debug-liquid-field-probe"
        visible: DebugState.cardVisible
        x: root.cardPosition(width, height).x
        y: root.cardPosition(width, height).y
        z: 20
    }

    Repeater {
        model: DebugState.stressVisible ? DebugState.stressCount : 0

        delegate: LiquidShape {
            id: stressShape

            required property int index

            objectName: "debug-liquid-stress-" + (index + 1)
            x: 24 + (index % 5) * 116
            y: root.height - 72 - Math.floor(index / 5) * 66
            z: 10 + index
            width: 104
            height: 52
            radius: 14
            acceptsInput: false
            deformScale: 0

            Text {
                anchors.centerIn: parent
                text: "S" + (stressShape.index + 1)
                color: Theme.foreground
                opacity: 0.42
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
            }
        }
    }
}
