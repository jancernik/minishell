pragma ComponentBehavior: Bound

import QtQuick
import "../components" as Components

Item {
    id: root

    property string text: ""
    property real targetWidth: 0
    property int duration: 0
    readonly property real textWidth: measurement.implicitWidth
    readonly property bool scrolling: scrollAnimation.running
    property var _activeSlot: first
    property var _outgoingSlot: null
    property real _outgoingWidth: 0
    property bool _interrupting: false
    readonly property var _slots: [first, second, third]

    width: Math.max(targetWidth, _outgoingWidth)
    height: parent.height
    clip: true

    function resetSlot(slot: var): void {
        if (!slot)
            return;
        slot.y = 0;
        slot.visible = false;
        slot.contentWidth = Qt.binding(() => root.targetWidth);
    }

    function stopMotion(): void {
        root._interrupting = true;
        scrollAnimation.stop();
        root._interrupting = false;
    }

    function settle(): void {
        root.stopMotion();
        root.resetSlot(root._outgoingSlot);
        root._outgoingSlot = null;
        root._outgoingWidth = 0;
        root._activeSlot.y = 0;
        root._activeSlot.visible = true;
    }

    function replace(next: string): void {
        root.settle();
        root.text = next;
        root._activeSlot.copy = next;
        root._activeSlot.contentWidth = Qt.binding(() => root.targetWidth);
    }

    function cycle(next: string, direction: string): void {
        if (!root.visible || root.duration <= 0) {
            root.replace(next);
            return;
        }
        root.stopMotion();
        const previousOutgoing = root._outgoingSlot;
        const outgoing = root._activeSlot;
        const incoming = root._slots.find(slot => slot !== outgoing && slot !== previousOutgoing) ?? previousOutgoing;
        root.resetSlot(previousOutgoing);
        root._outgoingSlot = outgoing;
        root._outgoingWidth = root.targetWidth;
        outgoing.contentWidth = root.targetWidth;
        root._activeSlot = incoming;
        root.text = next;
        incoming.copy = next;
        incoming.contentWidth = Qt.binding(() => root.targetWidth);
        incoming.y = direction === "bottom-to-top" ? root.height : -root.height;
        incoming.visible = true;
        outgoing.visible = true;
        root._sign = direction === "bottom-to-top" ? -1 : 1;
        scrollAnimation.start();
    }

    onVisibleChanged: {
        if (!visible)
            root.settle();
    }
    onDurationChanged: {
        if (duration <= 0 && root.scrolling)
            root.settle();
    }

    property int _sign: 1

    Components.UiText {
        id: measurement
        visible: false
        variant: "body"
        font.pixelSize: 14
        font.weight: Font.Bold
        text: root.text
    }

    component TextSlot: Item {
        id: slot
        property string copy: ""
        property real contentWidth: root.targetWidth
        width: root.width
        height: root.height
        visible: false

        Components.UiText {
            objectName: "osd-message-text"
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, slot.contentWidth)
            variant: "body"
            font.pixelSize: 14
            font.weight: Font.Bold
            text: slot.copy
            elide: Text.ElideRight
        }
    }

    TextSlot {
        id: first
        visible: true
    }
    TextSlot {
        id: second
    }
    TextSlot {
        id: third
    }

    ParallelAnimation {
        id: scrollAnimation
        onFinished: {
            if (!root._interrupting)
                root.settle();
        }
        NumberAnimation {
            target: root._outgoingSlot
            property: "y"
            to: root._sign * root.height
            duration: root.duration
            easing.type: Easing.InOutCubic
        }
        NumberAnimation {
            target: root._activeSlot
            property: "y"
            to: 0
            duration: root.duration
            easing.type: Easing.InOutCubic
        }
    }
}
