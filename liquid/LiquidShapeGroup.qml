import QtQuick

// Holds shapes that are created outside a surface's own file. Parent it to the
// surface's content item; it fills the scene, so child coordinates stay scene
// coordinates.
Item {
    readonly property bool isLiquidShapeGroup: true

    anchors.fill: parent
}
