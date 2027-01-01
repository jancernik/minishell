import QtQuick
import Quickshell
import Quickshell.Services.Pam

// Checks a password with the system's own login rules. Those may ask further questions,
// such as for a code, and `prompt` then holds the question.
Scope {
    id: root

    readonly property bool checking: pam.active && root.prompt === ""
    property string prompt: ""
    // What the login rules said, such as that the account is blocked for some minutes.
    property string message: ""
    property bool refused: false
    // The check itself failed, so it says nothing about the password.
    property bool broken: false
    // Entered and not handed over yet.
    property var _answer: null
    // Entered while an earlier password was still being checked.
    property var _next: null

    signal accepted

    function submit(text: string): void {
        if (root.checking) {
            root._next = text;
            return;
        }
        root._clear();
        if (pam.active) {
            pam.respond(text);
            return;
        }
        root._answer = text;
        if (!pam.start())
            root._finish(PamResult.Error);
    }

    // Takes back what the last check said.
    function forget(): void {
        if (!pam.active)
            root._clear();
    }

    // Ends a check that waits for an answer nobody wants to give.
    function cancel(): void {
        if (root.prompt === "")
            return;
        pam.abort();
        root._clear();
    }

    function _clear(): void {
        root.prompt = "";
        root.message = "";
        root.refused = false;
        root.broken = false;
    }

    function _finish(result: int): void {
        root._answer = null;
        root.prompt = "";
        if (result === PamResult.Success) {
            root._next = null;
            root.accepted();
            return;
        }
        root.broken = result === PamResult.Error;
        root.refused = !root.broken;
        if (root._next === null)
            return;
        const next = root._next;
        root._next = null;
        root.submit(next);
    }

    PamContext {
        id: pam

        config: "system-auth"
        onPamMessage: {
            if (!pam.responseRequired) {
                root.message = pam.message;
            } else if (root._answer !== null) {
                const answer = root._answer;
                root._answer = null;
                pam.respond(answer);
            } else {
                // What was entered meanwhile was meant as a password and answers no question.
                root._next = null;
                root.prompt = pam.message || "?";
            }
        }
        onCompleted: result => root._finish(result)
    }

    // Login rules that never answer, and questions left alone, would keep every later
    // password waiting.
    Timer {
        interval: root.checking ? 30000 : 120000
        running: pam.active
        onTriggered: {
            root._next = null;
            pam.abort();
            root._finish(PamResult.Error);
        }
    }
}
