pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "../../liquid" as Liquid
import "../components" as Components
import "../components/IconGlyphs.js" as IconGlyphs

// A passive, per-monitor OSD. Snapshot panes keep outgoing content intact
// while the shared liquid frame switches to the latest request.
Liquid.LiquidDrawerGroup {
    id: root

    readonly property var _levelSlots: [level0, level1, level2]
    readonly property var _messageSlots: [message0, message1, message2]
    property string _currentType: ""
    // Key of the readout on screen, empty while hidden.
    readonly property string currentKey: presented ? (_activePane?.request?.key ?? "") : ""
    readonly property bool _switching: _currentType === "devices" && _activePane?.origin !== undefined
    readonly property int _switchDuration: 160
    property var _held: null
    property bool _heldLocked: false
    property bool _showingHeld: false
    property bool _presentingHeld: false
    property int _heldRemainingMs: 0
    property double _heldStartedAt: 0

    presentationId: "shell-osd"
    edge: Liquid.LiquidDrawer.Edge.Bottom
    alignment: Qt.AlignHCenter
    contentTransition: Liquid.LiquidDrawerGroup.ContentTransition.Fade
    boundsMargin: 16
    // The device switcher follows a held key, so it keeps up with quick presses.
    duration: _switching ? Math.min(_switchDuration, Theme.liquidMotionDuration) : Theme.liquidMotionDuration
    emergeFrom: _switching ? _activePane.origin : NaN
    emergeWidth: _switching ? _activePane.originWidth : 72
    acceptsInput: false

    function textOf(value: var): string {
        return typeof value === "string" ? value.trim() : "";
    }

    function iconOf(value: var): string {
        if (value === "")
            return "";
        const name = root.textOf(value);
        return IconGlyphs.glyph(name) ? name : "device";
    }

    function accessibleMessage(request: var): string {
        const prefix = request.cycleGroup === "audio-output" ? "Output: " : request.cycleGroup === "audio-input" ? "Input: " : "";
        return prefix && !request.text.startsWith(prefix) ? prefix + request.text : request.text;
    }

    function holdFor(value: var, fallback: int): int {
        return Number.isFinite(value) ? Math.round(Math.max(500, Math.min(10000, value))) : fallback;
    }

    // A pane to reuse: a hidden one, or else the one that has faded the most.
    function idleSlot(slots: var): var {
        const level = pane => pane.visible ? pane.opacity : -1;
        const free = slots.filter(pane => pane !== root._activePane);
        return free.reduce((best, pane) => level(pane) < level(best) ? pane : best);
    }

    function startHeldTimer(): void {
        if (root._held === null || root._heldLocked || !root._showingHeld)
            return;
        heldTimer.interval = Math.max(1, root._heldRemainingMs);
        root._heldStartedAt = Date.now();
        heldTimer.restart();
    }

    function pauseHeldTimer(): void {
        if (!heldTimer.running)
            return;
        root._heldRemainingMs = Math.max(1, root._heldRemainingMs - Math.max(0, Date.now() - root._heldStartedAt));
        heldTimer.stop();
    }

    function presentHeld(kind: string, payload: var): bool {
        root._presentingHeld = true;
        try {
            return kind === "level" ? root.showLevel(payload) : root.showMessage(payload);
        } finally {
            root._presentingHeld = false;
        }
    }

    function holdRequest(kind: string, payload: var): bool {
        if (!root.presentHeld(kind, payload))
            return false;
        dismissTimer.stop();
        heldTimer.stop();
        root._held = {
            kind,
            payload
        };
        root._heldLocked = true;
        root._showingHeld = true;
        root._heldRemainingMs = root.holdFor(payload.holdMs, kind === "level" ? 1800 : 3000);
        return true;
    }

    function holdLevel(payload: var): bool {
        return root.holdRequest("level", payload);
    }

    function holdMessage(payload: var): bool {
        return root.holdRequest("message", payload);
    }

    function restoreHeld(): void {
        const held = root._held;
        if (held === null)
            return;
        if (!root.presentHeld(held.kind, held.payload)) {
            root._held = null;
            root.hide();
            return;
        }
        root._showingHeld = true;
        root.startHeldTimer();
    }

    // Takes the readout off screen. A held one waiting behind it returns.
    function withdraw(): void {
        dismissTimer.stop();
        if (root._held !== null && !root._showingHeld)
            root.restoreHeld();
        else
            root.hide();
    }

    function unlockHeld(key: string): bool {
        if (root._held?.payload?.key !== key || !root._heldLocked)
            return false;
        root._heldLocked = false;
        root.startHeldTimer();
        return true;
    }

    function dismissHeld(key: string): bool {
        if (root._held?.payload?.key !== key)
            return false;
        root._held = null;
        root._heldLocked = false;
        root._heldRemainingMs = 0;
        heldTimer.stop();
        if (root._showingHeld) {
            root._showingHeld = false;
            root.hide();
        }
        return true;
    }

    function present(pane: var, type: string, holdMs: int, transition = root.contentTransition): bool {
        if (!pane || !root.showPane(pane.paneId, NaN, transition))
            return false;
        root._currentType = type;
        if (root._presentingHeld)
            return true;
        root.pauseHeldTimer();
        root._showingHeld = false;
        dismissTimer.interval = holdMs;
        dismissTimer.restart();
        return true;
    }

    // Shows the devices of one direction of sound until SoundPicker is done.
    function showDevices(kind: string, from: string, picked: string): bool {
        const pane = kind === "output" ? outputs : kind === "input" ? inputs : null;
        if (pane === null)
            return false;
        root._currentType = "devices";
        pane.show(from, picked);
        if (!root.present(pane, "devices", 0))
            return false;
        dismissTimer.stop();
        return true;
    }

    function showLevel(payload: var): bool {
        const key = root.textOf(payload?.key);
        const label = root.textOf(payload?.label);
        if (!key || !label || !Number.isFinite(payload?.value))
            return false;

        const value = Math.max(0, Math.min(100, payload.value));
        const request = {
            key,
            label,
            iconName: root.iconOf(payload.iconName),
            value,
            valueText: root.textOf(payload.valueText) || String(Math.round(value)),
            audioSource: typeof payload.audioSource === "boolean" ? payload.audioSource : null,
            muted: payload.muted === true,
            storedValue: Number.isFinite(payload.storedValue) ? Math.max(0, Math.min(100, payload.storedValue)) : value
        };
        const active = root._activePane;
        const sameSource = root._currentType === "level" && active?.request?.key === key;
        const pane = sameSource && active.request.label === label ? active : root.idleSlot(root._levelSlots);
        if (!pane)
            return false;
        pane.request = request;
        return root.present(pane, "level", root.holdFor(payload.holdMs, 1800));
    }

    function showMessage(payload: var): bool {
        const key = root.textOf(payload?.key);
        const text = root.textOf(payload?.text);
        if (!key || !text)
            return false;

        const cycleGroup = root.textOf(payload.cycleGroup);
        let direction = Theme.osdScrollDirection;
        if (payload.scrollDirection !== undefined)
            direction = root.textOf(payload.scrollDirection);
        if (direction !== "top-to-bottom" && direction !== "bottom-to-top")
            return false;
        const request = {
            key,
            text,
            iconName: root.iconOf(payload.iconName),
            cycleGroup
        };
        const active = root._activePane;
        const sameMessage = root._currentType === "message" && active?.request?.text === text;
        const sameIcon = active?.request?.iconName === request.iconName;
        const sameIdentity = active?.request?.key === key && active?.request?.cycleGroup === cycleGroup;
        const identical = sameMessage && sameIcon && sameIdentity;
        const Phase = Liquid.LiquidContainer.Phase;
        const activePhase = root.phase === Phase.Open || root.phase === Phase.Switching;
        const visibleMessage = root.open && activePhase;
        const matchingGroup = cycleGroup !== "" && active?.request?.cycleGroup === cycleGroup;
        const cycling = !sameMessage && root._currentType === "message" && visibleMessage && matchingGroup && sameIcon;
        if (cycling) {
            active.cycleMessage(request, direction);
            return root.present(active, "message", root.holdFor(payload.holdMs, 3000));
        }
        const pane = identical ? active : root.idleSlot(root._messageSlots);
        if (!pane)
            return false;
        pane.setMessage(request);
        return root.present(pane, "message", root.holdFor(payload.holdMs, 3000));
    }

    onOpenChanged: {
        if (!open) {
            dismissTimer.stop();
            heldTimer.stop();
            root._held = null;
            root._heldLocked = false;
            root._showingHeld = false;
        }
    }

    Connections {
        target: SoundPicker
        function onActiveChanged(): void {
            if (SoundPicker.active || !root.open || root._currentType !== "devices")
                return;
            root._activePane.aimAtMark();
            root.withdraw();
        }
    }

    Timer {
        id: dismissTimer
        objectName: "osd-dismiss-timer"
        repeat: false
        onTriggered: root.withdraw()
    }

    Timer {
        id: heldTimer
        objectName: "osd-held-timer"
        repeat: false
        onTriggered: {
            root._held = null;
            root._heldLocked = false;
            root._showingHeld = false;
            root.hide();
        }
    }

    component LevelPane: Liquid.LiquidDrawerPane {
        id: pane

        property var request: ({
                key: "",
                label: "",
                iconName: "device",
                value: 0,
                valueText: "",
                audioSource: null,
                muted: false,
                storedValue: 0
            })
        readonly property bool hasIcon: request.audioSource !== null || request.iconName !== ""

        paneWidth: 264
        paneHeight: 54
        Accessible.role: Accessible.ProgressBar
        Accessible.name: request.label
        Accessible.description: request.muted ? request.valueText + ", muted" : request.valueText

        Components.UiIcon {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.request.audioSource === null && pane.request.iconName !== "" && pane.request.iconName !== "brightness"
            name: pane.request.iconName
            iconSize: 20
        }
        Components.BrightnessLevelIcon {
            objectName: "osd-level-brightness-icon"
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.request.audioSource === null && pane.request.iconName === "brightness"
            percent: pane.request.value
            iconSize: 20
        }
        Components.AudioLevelIcon {
            objectName: "osd-level-audio-icon"
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.request.audioSource !== null
            isSource: pane.request.audioSource === true
            muted: pane.request.muted
            percent: pane.request.storedValue
            iconSize: 20
        }
        Components.UiProgress {
            objectName: "osd-level-progress"
            x: pane.hasIcon ? 54 : 20
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, valueLabel.x - x - 6)
            slim: true
            // Eases only while shown, so a pane reused for another readout
            // does not sweep from its old level.
            animated: pane.visible && root.interactive
            value: pane.request.value
            label: pane.request.label
            Accessible.ignored: true
        }
        Components.UiText {
            id: valueLabel
            objectName: "osd-level-value"
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            variant: "value"
            font.pixelSize: 13
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            text: pane.request.valueText
        }
    }

    component MessagePane: Liquid.LiquidDrawerPane {
        id: pane

        property var request: ({
                key: "",
                text: "",
                iconName: "device",
                cycleGroup: ""
            })
        readonly property bool hasIcon: request.iconName !== ""

        function setMessage(next: var): void {
            pane.request = next;
            message.replace(next.text);
        }

        function cycleMessage(next: var, direction: string): void {
            message.cycle(next.text, direction);
            pane.request = next;
        }

        paneWidth: Math.min(Math.max(1, root.sceneWidth - 32), Math.min(520, message.textWidth + (hasIcon ? 64 : 32)))
        paneHeight: 56
        Accessible.role: Accessible.AlertMessage
        Accessible.name: root.accessibleMessage(request)

        Components.UiIcon {
            objectName: "osd-message-icon"
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.hasIcon
            name: pane.request.iconName
            iconSize: 20
        }
        OsdMessageText {
            id: message
            objectName: "osd-message-switcher"
            x: pane.hasIcon ? 42 : 16
            targetWidth: Math.max(0, pane.width - (pane.hasIcon ? 60 : 32))
            duration: Config.applyingValues ? 0 : Math.min(root.duration, UiMetrics.layoutDuration)
        }
    }

    DeviceSwitcher {
        id: outputs
        paneId: "outputs"
        kind: "output"
        drawer: root
    }
    DeviceSwitcher {
        id: inputs
        paneId: "inputs"
        kind: "input"
        drawer: root
    }
    LevelPane {
        id: level0
        paneId: "level-0"
    }
    LevelPane {
        id: level1
        paneId: "level-1"
    }
    LevelPane {
        id: level2
        paneId: "level-2"
    }
    MessagePane {
        id: message0
        paneId: "message-0"
    }
    MessagePane {
        id: message1
        paneId: "message-1"
    }
    MessagePane {
        id: message2
        paneId: "message-2"
    }
}
