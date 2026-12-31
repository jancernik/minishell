import QtQuick
import QtQuick.Shapes
import qs.services
import qs.theme
import qs.ui.components

// Joins a window that hangs from the bar to the bar, like the shell's own panels.
// Hyprland moves the window and draws its border, and this adds the curves beside
// it and fills the window's upper corners.
Item {
    id: root

    required property string monitorName
    readonly property var current: {
        const here = HyprlandService.specialPanels.find(panel => panel.monitor === root.monitorName);
        return here ?? null;
    }
    // The last panel, which stays while its curves shrink.
    property var panel: null
    property real progress: root.current !== null ? 1 : 0

    onCurrentChanged: {
        if (current !== null)
            panel = current;
    }
    Component.onCompleted: panel = current

    visible: progress > 0 && panel !== null
    x: panel?.x ?? 0
    y: panel?.y ?? 0
    width: panel?.width ?? 0

    Behavior on progress {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }

    component Corner: Shape {
        id: shape

        required property real progress

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: path

            // The curve beside the panel, and the panel's own corner.
            readonly property real join: Theme.morphRadius * shape.progress
            readonly property real corner: Theme.surfaceRadius * shape.progress
            readonly property real lowest: Math.max(join, corner)

            fillColor: UiPalette.surface
            strokeWidth: -1
            startX: -join
            startY: -1

            PathLine {
                x: path.corner
                y: -1
            }
            PathLine {
                x: path.corner
                y: 1
            }
            // One pixel of overlap with the border hides the seam.
            PathArc {
                x: 1
                y: path.corner
                radiusX: Math.max(0, path.corner - 1)
                radiusY: Math.max(0, path.corner - 1)
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 1
                y: path.lowest
            }
            PathLine {
                x: 0
                y: path.lowest
            }
            PathLine {
                x: 0
                y: path.join
            }
            PathArc {
                x: -path.join
                y: 0
                radiusX: path.join
                radiusY: path.join
                direction: PathArc.Counterclockwise
            }
        }
    }

    Corner {
        progress: root.progress
    }

    Corner {
        progress: root.progress
        x: root.width
        transform: Scale {
            xScale: -1
        }
    }
}
