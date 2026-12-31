pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.liquid
import qs.services

// The web panels on one edge of one monitor, centered along it. WebPanels decides
// which one is open, and a switch between two of them changes the same panel.
LiquidDrawerGroup {
    id: root

    required property string modelData
    required property string monitorName
    // Where the bar ends, or 0 while it is out of view.
    required property real barEdge
    readonly property var panels: WebPanels.panels.filter(panel => panel.edge === root.modelData)
    readonly property string wanted: {
        const name = WebPanels.monitor === root.monitorName ? WebPanels.current : "";
        return root.panels.some(panel => panel.name === name) ? name : "";
    }

    function sync(): void {
        if (root.wanted === "") {
            root.hide();
            return;
        }
        if (!root.paneFor(root.wanted) || !root.showPane(root.wanted))
            return;
        // The grab only takes focus. It would withhold the pointer from other surfaces.
        root.grabsKeyboard = true;
        focusRelax.restart();
        root.paneFor(root.wanted).takeFocus();
    }

    presentationId: "shell-web-" + root.modelData
    edge: ["top", "right", "bottom", "left"].indexOf(root.modelData)
    alignment: {
        const sides = [Qt.AlignHCenter | Qt.AlignTop, Qt.AlignRight, Qt.AlignHCenter | Qt.AlignBottom, Qt.AlignLeft];
        return sides[root.edge];
    }
    contactY: root.barEdge
    offset: {
        if (root.edge === LiquidDrawer.Edge.Top || root.edge === LiquidDrawer.Edge.Bottom)
            return 0;
        const room = root.sceneHeight - root.contactY - root.resolvedContentHeight;
        return root.contactY + Math.max(0, Math.round(room / 2));
    }
    contentTransition: LiquidDrawerGroup.ContentTransition.Fade
    wantsKeyboardFocus: true
    onWantedChanged: root.sync()
    // Something else closed it.
    onOpenChanged: {
        if (!root.open && root.wanted !== "")
            WebPanels.hide();
    }
    Component.onCompleted: root.sync()

    Timer {
        id: focusRelax
        interval: 100
        onTriggered: root.grabsKeyboard = false
    }

    Repeater {
        model: ScriptModel {
            values: root.panels.map(panel => panel.name)
        }
        // A panel that is moved to this edge while it is open has no pane at first.
        onItemAdded: Qt.callLater(root.sync)

        WebPane {
            drawer: root
            reservedEdge: root.liquidSurface?.contactY ?? 0
        }
    }
}
