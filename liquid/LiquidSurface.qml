pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import "LiquidSlots.js" as LiquidSlots

// The per-monitor scene for liquid shapes and edge presentations. It paints
// and stacks them and sets the input mask.
// Quickshell's type information exports PanelWindow only as an interface. The
// display backend registers the creatable type at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: root

    readonly property bool isLiquidSurface: true
    property bool isModalSurface: false
    property bool modalActive: false
    property bool fullScreenInput: false
    property string surfaceNamespace: "minishell-chrome"
    property int surfaceLayer: WlrLayer.Top
    property int keyboardFocusMode: {
        const wants = presentation => presentation.wantsKeyboardFocus && presentation.presented && presentation.open;
        const wanting = root.presentations.filter(wants);
        if (wanting.length === 0)
            return WlrKeyboardFocus.None;
        const grabbing = wanting.some(presentation => presentation.grabsKeyboard);
        return grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand;
    }

    required property var modelData
    // The monitor this surface was created for, empty once that screen is
    // gone. Until the windows of a removed screen are destroyed, Qt moves
    // them onto another screen, so `screen` can name a monitor that has
    // surfaces of its own.
    readonly property string monitorName: root.modelData?.name ?? ""

    // The lower edge of a bar painted in this field, which top drawers hang
    // from. 0 is the screen edge.
    property real contactY: 0

    property int stackSequence: 0
    property string _capacityWarningSignature: ""
    property string _inputWarningSignature: ""
    property string _duplicateWarningSignature: ""

    readonly property var shapes: LiquidSlots.collect(root.contentItem.children)
    readonly property var presentations: root.shapes.filter(shape => shape.isLiquidContainer === true)
    property int maxShapes: 8
    property int maxInputRegions: 8
    readonly property var shapeSlots: LiquidSlots.select(root.shapes, root.maxShapes, root.maxInputRegions)
    readonly property var fieldShapes: root.shapeSlots.painted
    readonly property var inputShapes: root.shapeSlots.input
    readonly property var duplicatePresentationIds: {
        const seen = new Set();
        const duplicates = new Set();
        for (const presentation of root.presentations) {
            const name = presentation.presentationId;
            if (!name)
                continue;
            if (seen.has(name))
                duplicates.add(name);
            seen.add(name);
        }
        return [...duplicates];
    }

    function attachShapes(): void {
        for (const shape of root.shapes) {
            if (shape.isLiquidContainer === true)
                shape.liquidSurface = root;
        }
    }

    function shapeSignature(shapes: var): string {
        return shapes.map(shape => shape.presentationId || shape.objectName || "<shape>").join("|");
    }

    function warnForCapacity(): void {
        const omittedPaint = root.shapeSlots.omittedPaint;
        const paintSignature = root.shapeSignature(omittedPaint);
        if (paintSignature !== root._capacityWarningSignature) {
            root._capacityWarningSignature = paintSignature;
            if (omittedPaint.length > 0)
                console.warn("LiquidSurface shader capacity " + root.maxShapes + " exceeded; unpainted shapes: " + paintSignature);
        }

        const omittedInput = root.shapeSlots.omittedInput;
        const inputSignature = root.shapeSignature(omittedInput);
        if (inputSignature !== root._inputWarningSignature) {
            root._inputWarningSignature = inputSignature;
            if (omittedInput.length > 0)
                console.warn("LiquidSurface input capacity " + root.maxInputRegions + " exceeded; inactive regions: " + inputSignature);
        }
    }

    function warnForDuplicatePresentations(): void {
        const signature = root.duplicatePresentationIds.join("|");
        if (signature === root._duplicateWarningSignature)
            return;
        root._duplicateWarningSignature = signature;
        if (signature)
            console.warn("LiquidSurface has duplicate presentation IDs: " + signature + "; the first declaration is used.");
    }

    function activatePresentation(presentation: var): void {
        if (!presentation.autoRaise)
            return;
        let highestOrder = root.stackSequence;
        for (const candidate of root.presentations)
            highestOrder = Math.max(highestOrder, candidate.stackOrder);
        root.stackSequence = highestOrder + 1;
        presentation.stackOrder = root.stackSequence;
    }

    function presentationById(presentationId: string): var {
        if (!presentationId)
            return null;
        return root.presentations.find(presentation => presentation.presentationId === presentationId) ?? null;
    }

    function inputRect(index: int): rect {
        if (root.fullScreenInput && index === 0)
            return Qt.rect(0, 0, root.width, root.height);
        if (root.fullScreenInput || index >= root.inputShapes.length)
            return Qt.rect(0, 0, 0, 0);

        const shape = root.inputShapes[index].inputRect;
        const left = Math.max(0, Math.min(root.width, shape.x));
        const top = Math.max(0, Math.min(root.height, shape.y));
        const right = Math.max(left, Math.min(root.width, shape.x + shape.width));
        const bottom = Math.max(top, Math.min(root.height, shape.y + shape.height));
        return Qt.rect(left, top, right - left, bottom - top);
    }

    onShapesChanged: root.attachShapes()
    onShapeSlotsChanged: capacityWarningTimer.restart()
    onDuplicatePresentationIdsChanged: root.warnForDuplicatePresentations()

    screen: modelData
    color: "transparent"
    exclusiveZone: 0

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    WlrLayershell.namespace: root.surfaceNamespace
    WlrLayershell.layer: root.surfaceLayer
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: root.keyboardFocusMode

    component InputRegion: Region {
        required property int slot
        readonly property rect area: root.inputRect(slot)

        x: area.x
        y: area.y
        width: area.width
        height: area.height
    }

    mask: Region {
        InputRegion {
            slot: 0
        }

        InputRegion {
            slot: 1
        }

        InputRegion {
            slot: 2
        }

        InputRegion {
            slot: 3
        }

        InputRegion {
            slot: 4
        }

        InputRegion {
            slot: 5
        }

        InputRegion {
            slot: 6
        }

        InputRegion {
            slot: 7
        }
    }

    LiquidCanvas {
        z: -1000
        anchors.fill: parent
        maxShapes: root.maxShapes
        shapes: root.fieldShapes
        visible: root.fieldShapes.length > 0
        color: Theme.liquidColor
        screenRadii: Qt.vector4d(ScreenShape.radius, ScreenShape.radius, ScreenShape.radius, ScreenShape.radius)
        screenBleed: ScreenShape.fieldBleed
    }

    Timer {
        id: capacityWarningTimer

        interval: 0
        repeat: false
        onTriggered: root.warnForCapacity()
    }

    Component.onCompleted: {
        root.attachShapes();
        root.warnForDuplicatePresentations();
        LiquidRegistry.registerSurface(root);
    }
    Component.onDestruction: LiquidRegistry.unregisterSurface(root)
}
