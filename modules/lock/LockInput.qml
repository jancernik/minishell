import QtQuick

// Takes the keys and the pointer of one monitor's lock screen, and shows nothing. A real
// text field is needed for accents that take two keys.
Item {
    id: root

    required property LockState lock

    TextInput {
        id: input

        anchors.fill: parent
        opacity: 0
        enabled: !root.lock.open
        focus: true
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        maximumLength: 512
        onTextEdited: root.lock.type(text)
        onAccepted: root.lock.enter()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.lock.cancel();
                event.accepted = true;
            } else if (event.key === Qt.Key_U && event.modifiers === Qt.ControlModifier) {
                root.lock.type("");
                event.accepted = true;
            } else if (event.matches(StandardKey.Paste)) {
                // The number of dots would tell about what was copied.
                event.accepted = true;
            } else if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) {
                root.lock.touch();
            }
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_CapsLock)
                root.lock.readCapsLock();
        }
    }

    // Covers the field, which would paste the selected text on a middle click.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onPositionChanged: root.lock.touch()
        onPressed: root.lock.touch()
    }

    Binding {
        target: input
        property: "text"
        value: root.lock.text
    }
}
