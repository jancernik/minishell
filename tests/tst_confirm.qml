import QtQuick
import QtTest
import "../ui/components" as UI

TestCase {
    id: root
    name: "UiConfirm"

    Component {
        id: confirmComponent

        UI.UiConfirm {}
    }

    function create(properties: var): var {
        return createTemporaryObject(confirmComponent, root, properties ?? {});
    }

    function test_secondClickConfirmsOnlyTheSameAction() {
        const confirm = create();
        verify(!confirm.ask("restart"));
        compare(confirm.pending, "restart");
        wait(confirm.doubleClickGuard + 50);
        verify(!confirm.ask("poweroff"));
        compare(confirm.pending, "poweroff");
        wait(confirm.doubleClickGuard + 50);
        verify(confirm.ask("poweroff"));
        confirm.clear();
        compare(confirm.pending, "");
    }

    function test_aDoubleClickDoesNotConfirm() {
        const confirm = create();
        verify(!confirm.ask("restart"));
        verify(!confirm.ask("restart"));
        compare(confirm.pending, "restart");
    }

    function test_theQuestionWaitsWhileHeld() {
        const confirm = create({
            timeout: 100,
            held: true
        });
        confirm.ask("restart");
        wait(200);
        compare(confirm.pending, "restart");
        confirm.held = false;
        tryCompare(confirm, "pending", "", 1000);
    }
}
