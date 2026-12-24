pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.theme
import "LevelGraph.js" as LevelGraph

// A level over time, such as battery charge: a line over a translucent area,
// shaded `bands` (for example, while plugged in), a dashed midline and
// optional `labels` spread under the plot. Points are { t, v }; bands are
// { from, to } in the same time unit. `timeFrom` and `timeTo` default to the
// data's range. The plot fades in once there are two points.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property var points: []
    property var bands: []
    property real timeFrom: NaN
    property real timeTo: NaN
    property real minimum: 0
    property real maximum: 100
    property var labels: []
    property real plotHeight: 92
    property string accessibleName: ""
    readonly property real lineWidth: 2
    readonly property var range: LevelGraph.timeRange(points, timeFrom, timeTo)
    readonly property var levels: ({
            minimum: minimum,
            maximum: maximum
        })
    readonly property var plotBox: ({
            width: plot.width,
            height: plot.height,
            inset: lineWidth / 2
        })
    readonly property var coords: LevelGraph.coordinates(points, range, levels, plotBox)
    readonly property bool hasLine: coords.length > 1

    implicitWidth: 300
    implicitHeight: plotHeight + (labels.length > 0 ? labelRow.height + 6 : 0)
    Accessible.role: Accessible.Graphic
    Accessible.name: accessibleName

    Item {
        id: plot
        width: root.width
        height: root.plotHeight

        Repeater {
            model: LevelGraph.bandSpans(root.bands, root.range, plot.width)

            delegate: Rectangle {
                required property var modelData
                objectName: "graph-band"
                x: modelData.x
                width: modelData.width
                height: plot.height
                radius: 3
                color: Qt.alpha(root.tokens.foreground, 0.07)
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Qt.alpha(root.tokens.foreground, 0.12)
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [2, 4]
                fillColor: "transparent"

                PathSvg {
                    path: "M 0 " + plot.height / 2 + " L " + plot.width + " " + plot.height / 2
                }
            }
        }

        Shape {
            id: graph
            objectName: "graph-line"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.hasLine ? 1 : 0

            Behavior on opacity {
                enabled: UiMetrics.animate

                UiNumberMotion {}
            }

            ShapePath {
                strokeColor: "transparent"
                fillColor: Qt.alpha(root.tokens.foreground, 0.1)

                PathSvg {
                    path: LevelGraph.areaPath(root.coords, plot.height)
                }
            }
            ShapePath {
                strokeColor: root.tokens.foreground
                strokeWidth: root.lineWidth
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap

                PathSvg {
                    path: LevelGraph.linePath(root.coords)
                }
            }
        }

        Rectangle {
            objectName: "graph-end"
            readonly property var last: root.coords[root.coords.length - 1] ?? null
            x: (last?.x ?? 0) - width / 2
            y: (last?.y ?? 0) - height / 2
            width: 7
            height: 7
            radius: width / 2
            color: root.tokens.foreground
            opacity: graph.opacity
            visible: root.hasLine
        }
    }

    Item {
        id: labelRow
        y: plot.height + 6
        width: root.width
        height: 16
        visible: root.labels.length > 0

        Repeater {
            model: root.labels

            delegate: UiText {
                required property string modelData
                required property int index
                readonly property real position: root.labels.length > 1 ? index / (root.labels.length - 1) : 0
                x: position * (labelRow.width - width)
                tokens: root.tokens
                font.pixelSize: 11
                color: root.tokens.quiet
                text: modelData
            }
        }
    }
}
