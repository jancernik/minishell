import QtQuick

// Test stand-in for Quickshell's PamContext. Tests ask with ask() and end a check with
// finish().
QtObject {
    id: root

    property string config: ""
    property string configDirectory: ""
    property bool active: false
    property string message: ""
    property bool responseRequired: false
    // Whether the next start works.
    property bool usable: true
    property int starts: 0
    property var answers: []

    signal completed(int result)
    signal pamMessage

    function start(): bool {
        if (!root.usable || root.active)
            return false;
        root.starts++;
        root.active = true;
        return true;
    }

    function abort(): void {
        root.active = false;
        root.responseRequired = false;
    }

    function respond(text: string): void {
        root.responseRequired = false;
        root.answers = root.answers.concat([text]);
    }

    function ask(text: string, needsAnswer: bool): void {
        root.message = text;
        root.responseRequired = needsAnswer;
        root.pamMessage();
    }

    function finish(result: int): void {
        root.abort();
        root.completed(result);
    }
}
