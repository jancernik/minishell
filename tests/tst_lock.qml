import QtQuick
import QtTest
import Quickshell.Services.Pam
import "../modules/lock"
import "../modules/lock/LockLogic.js" as LockLogic

TestCase {
    id: suite
    name: "Lock"
    when: windowShown
    visible: true
    width: 400
    height: 300

    property LockState lock: null
    property var password: null
    property var face: null

    Component {
        id: lockStates

        LockState {
            faceEnabled: true
        }
    }

    Component {
        id: lockInputs

        LockInput {
            anchors.fill: parent
        }
    }

    SignalSpy {
        id: opened
        signalName: "opened"
    }

    // The check that uses `config`, somewhere below `item`.
    function check(item: var, config: string): var {
        for (const child of item.data) {
            if (child instanceof PamContext && child.config === config)
                return child;
            const found = child instanceof Item ? suite.check(child, config) : null;
            if (found)
                return found;
        }
        return null;
    }

    // As if the last input was long enough ago.
    function comeBack(): void {
        for (const child of suite.lock.data) {
            if (child instanceof FaceCheck)
                child._lastInput = 0;
        }
        suite.lock.touch();
    }

    function init(): void {
        suite.lock = createTemporaryObject(lockStates, suite);
        suite.password = suite.check(suite.lock, "system-auth");
        suite.face = suite.check(suite.lock, "face");
        opened.target = suite.lock;
        opened.clear();
    }

    function test_right_password_opens_once(): void {
        suite.lock.type("secret");
        suite.lock.enter();
        compare(suite.lock.text, "");
        verify(suite.lock.checking);
        suite.password.ask("Password: ", true);
        compare(suite.password.answers, ["secret"]);
        compare(opened.count, 0);
        suite.password.finish(PamResult.Success);
        compare(opened.count, 1);
        verify(suite.lock.open);
    }

    function test_anything_but_success_keeps_it_closed_data(): var {
        return [
            {
                tag: "refused",
                result: PamResult.Failed,
                notice: "Wrong password"
            },
            {
                tag: "no attempts left",
                result: PamResult.MaxTries,
                notice: "Wrong password"
            },
            {
                tag: "broken",
                result: PamResult.Error,
                notice: "The password could not be checked"
            }
        ];
    }

    function test_anything_but_success_keeps_it_closed(data: var): void {
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.finish(data.result);
        compare(opened.count, 0);
        verify(!suite.lock.open);
        compare(suite.lock.notice, data.notice);
        suite.lock.type("s");
        compare(suite.lock.notice, "");
    }

    function test_rules_that_cannot_start_say_so(): void {
        suite.password.usable = false;
        suite.lock.type("secret");
        suite.lock.enter();
        verify(!suite.lock.checking);
        compare(suite.lock.notice, "The password could not be checked");
        compare(opened.count, 0);
    }

    function test_password_entered_during_a_check_comes_next(): void {
        suite.lock.type("wrong");
        suite.lock.enter();
        suite.password.ask("Password: ", true);
        suite.lock.type("right");
        suite.lock.enter();
        compare(suite.password.starts, 1);
        suite.password.finish(PamResult.Failed);
        compare(suite.password.starts, 2);
        suite.password.ask("Password: ", true);
        compare(suite.password.answers, ["wrong", "right"]);
        suite.password.finish(PamResult.Failed);
        compare(suite.password.starts, 2);
    }

    function test_further_question_waits_for_an_answer(): void {
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.ask("Password: ", true);
        suite.password.ask("Code: ", true);
        compare(suite.lock.notice, "Code: ");
        verify(!suite.lock.checking);
        suite.lock.type("123");
        suite.lock.enter();
        compare(suite.password.answers, ["secret", "123"]);
        verify(suite.lock.checking);
    }

    function test_password_entered_before_a_question_answers_nothing(): void {
        suite.lock.type("first");
        suite.lock.enter();
        suite.password.ask("Password: ", true);
        suite.lock.type("second");
        suite.lock.enter();
        suite.password.ask("Code: ", true);
        suite.password.finish(PamResult.Failed);
        compare(suite.password.starts, 1);
        compare(suite.password.answers, ["first"]);
    }

    function test_question_takes_an_empty_answer(): void {
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.ask("Password: ", true);
        suite.password.ask("Touch the key, then Enter", true);
        suite.lock.enter();
        compare(suite.password.answers, ["secret", ""]);
        compare(suite.face.starts, 0);
    }

    function test_question_can_be_left(): void {
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.ask("Password: ", true);
        suite.password.ask("Code: ", true);
        suite.lock.type("12");
        suite.lock.cancel();
        compare(suite.lock.text, "");
        compare(suite.lock.notice, "Code: ");
        suite.lock.cancel();
        compare(suite.lock.notice, "");
        suite.lock.type("secret");
        suite.lock.enter();
        compare(suite.password.starts, 2);
    }

    function test_words_of_the_rules_are_shown(): void {
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.ask("The account is locked", false);
        suite.password.finish(PamResult.Failed);
        compare(suite.lock.notice, "The account is locked");
    }

    function test_no_face_check_right_after_locking(): void {
        suite.lock.touch();
        compare(suite.face.starts, 0);
        suite.comeBack();
        compare(suite.face.starts, 1);
    }

    function test_enter_without_a_password_asks_for_a_face(): void {
        suite.lock.enter();
        compare(suite.face.starts, 1);
        compare(suite.password.starts, 0);
    }

    function test_no_face_check_while_it_is_off(): void {
        suite.lock.faceEnabled = false;
        suite.comeBack();
        suite.lock.enter();
        compare(suite.face.starts, 0);
    }

    function test_face_opens(): void {
        suite.comeBack();
        suite.face.finish(PamResult.Success);
        compare(opened.count, 1);
    }

    function test_face_never_opens_while_a_password_is_typed(): void {
        suite.comeBack();
        suite.lock.type("sec");
        suite.face.finish(PamResult.Success);
        suite.lock.type("secr");
        wait(50);
        suite.lock.type("");
        compare(opened.count, 0);
    }

    function test_face_that_was_right_counts_for_a_moment(): void {
        verify(LockLogic.stillRecognized(1000, 1000 + LockLogic.recognizedFor - 1));
        verify(!LockLogic.stillRecognized(1000, 1000 + LockLogic.recognizedFor));
        verify(!LockLogic.stillRecognized(1000, 999));
        verify(!LockLogic.stillRecognized(0, 1));
    }

    function test_turning_the_face_check_off_ends_it(): void {
        suite.comeBack();
        verify(suite.lock.looking);
        suite.lock.faceEnabled = false;
        verify(!suite.lock.looking);
        suite.lock.faceEnabled = true;
        suite.comeBack();
        suite.lock.type("sec");
        suite.face.finish(PamResult.Success);
        suite.lock.faceEnabled = false;
        suite.lock.enter();
        compare(opened.count, 0);
        compare(suite.password.starts, 1);
    }

    function test_enter_opens_after_a_face(): void {
        suite.comeBack();
        suite.lock.type("sec");
        suite.face.finish(PamResult.Success);
        suite.lock.enter();
        compare(opened.count, 1);
        compare(suite.password.starts, 0);
    }

    function test_password_works_while_the_camera_looks(): void {
        suite.comeBack();
        verify(suite.lock.looking);
        suite.lock.type("secret");
        suite.lock.enter();
        suite.password.finish(PamResult.Success);
        compare(opened.count, 1);
        verify(!suite.lock.looking);
    }

    function test_unknown_faces_leave_only_the_password(): void {
        for (let attempt = 0; attempt < LockLogic.faceAttempts; attempt++) {
            suite.comeBack();
            suite.face.finish(PamResult.Failed);
        }
        verify(suite.lock.faceExhausted);
        suite.comeBack();
        suite.lock.enter();
        compare(suite.face.starts, LockLogic.faceAttempts);
    }

    function test_missing_camera_uses_up_no_attempt(): void {
        for (let attempt = 0; attempt <= LockLogic.faceAttempts; attempt++) {
            suite.comeBack();
            suite.face.finish(PamResult.Error);
        }
        verify(!suite.lock.faceExhausted);
    }

    function test_face_check_that_asks_is_ended(): void {
        suite.comeBack();
        suite.face.ask("Password: ", true);
        verify(!suite.lock.looking);
        compare(suite.face.answers, []);
    }

    function test_monitors_share_what_is_typed(): void {
        const first = createTemporaryObject(lockInputs, suite, {
            lock: suite.lock
        });
        const second = createTemporaryObject(lockInputs, suite, {
            lock: suite.lock
        });
        const field = item => item.children.find(child => child instanceof TextInput);
        field(first).forceActiveFocus();
        keyClick(Qt.Key_A);
        keyClick(Qt.Key_B);
        compare(suite.lock.text, "ab");
        field(second).forceActiveFocus();
        keyClick(Qt.Key_C);
        compare(suite.lock.text, "abc");
        keyClick(Qt.Key_Escape);
        compare(suite.lock.text, "");
        field(first).forceActiveFocus();
        keyClick(Qt.Key_D);
        keyClick(Qt.Key_Return);
        suite.password.ask("Password: ", true);
        compare(suite.password.answers, ["d"]);
        compare(field(second).text, "");
    }

    function test_nothing_is_pasted(): void {
        const input = createTemporaryObject(lockInputs, suite, {
            lock: suite.lock
        });
        const field = input.children.find(child => child instanceof TextInput);
        field.forceActiveFocus();
        source.text = "copied";
        source.selectAll();
        source.copy();
        verify(field.canPaste);
        keyClick(Qt.Key_V, Qt.ControlModifier);
        keyClick(Qt.Key_Insert, Qt.ShiftModifier);
        compare(suite.lock.text, "");
    }

    TextEdit {
        id: source

        visible: false
    }

    function test_caps_lock(): void {
        verify(LockLogic.capsLock('{"keyboards": [{"capsLock": false}, {"capsLock": true}]}'));
        verify(!LockLogic.capsLock('{"keyboards": [{"capsLock": false}]}'));
        verify(!LockLogic.capsLock("nothing"));
    }
}
