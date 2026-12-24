pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.theme

LiquidDrawerGroup {
    id: root

    // Left edge of the drawer: centered for the widest pane.
    property real anchorX: Math.max(0, Math.round(((parent?.width ?? 0) - 408) / 2))

    component Readout: Row {
        id: readout

        required property var modelData
        required property string label
        required property string value

        height: 18
        spacing: 12

        Text {
            width: 102
            text: readout.label
            color: Theme.foreground
            opacity: 0.48
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Text {
            text: readout.value
            color: Theme.foreground
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }

    component PaneBody: Item {
        id: body

        required property string section
        required property string heading
        required property string description
        property var facts: []

        Column {
            anchors {
                fill: parent
                margins: 22
            }
            spacing: 12

            Text {
                text: body.section
                color: Theme.attention
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.1
            }

            Text {
                text: body.heading
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: 18
                font.weight: Font.Bold
            }

            Text {
                width: parent.width
                text: body.description
                color: Theme.foreground
                opacity: 0.68
                wrapMode: Text.Wrap
                font.family: Theme.fontFamily
                font.pixelSize: 11
                lineHeight: 1.25
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.foreground
                opacity: 0.12
            }

            Repeater {
                model: body.facts

                delegate: Readout {
                    label: modelData.label
                    value: modelData.value
                }
            }
        }
    }

    presentationId: "debug-liquid-linked-drawer"
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignLeft
    offset: anchorX
    topContactY: Theme.barSolid ? Theme.barHeight : 0
    inset: topContactY

    LiquidDrawerPane {
        paneId: "overview"
        paneWidth: 284
        paneHeight: 234

        PaneBody {
            anchors.fill: parent
            section: "01 / SURFACE"
            heading: "One liquid field"
            description: "These views share a single drawer. Hover the other panel buttons to change its shape without closing it."
            facts: [
                {
                    label: "Views",
                    value: "3 linked panes"
                },
                {
                    label: "Surface",
                    value: "1 painted shape"
                }
            ]
        }
    }

    LiquidDrawerPane {
        paneId: "geometry"
        paneWidth: 408
        paneHeight: 284

        PaneBody {
            anchors.fill: parent
            section: "02 / GEOMETRY"
            heading: "A frame that adapts"
            description: "The visible boundary retargets both axes while the outgoing view keeps its own layout."
            facts: [
                {
                    label: "Width",
                    value: Math.round(root.contentRect.width) + " px"
                },
                {
                    label: "Height",
                    value: Math.round(root.contentRect.height) + " px"
                },
                {
                    label: "Attachment",
                    value: Theme.barSolid ? "bar edge" : "screen edge"
                },
                {
                    label: "Position",
                    value: "fixed anchor"
                }
            ]
        }
    }

    LiquidDrawerPane {
        paneId: "motion"
        paneWidth: 336
        paneHeight: 268

        PaneBody {
            anchors.fill: parent
            section: "03 / MOTION"
            heading: "Follow the cursor"
            description: "Content enters from the side of the next button. Move back to see the direction reverse."
            facts: [
                {
                    label: "Direction",
                    value: "button order"
                },
                {
                    label: "Frame",
                    value: Theme.liquidMotionDuration + " ms"
                },
                {
                    label: "Close",
                    value: "× or the active button"
                }
            ]
        }
    }
}
