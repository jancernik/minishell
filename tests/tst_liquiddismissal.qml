pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../liquid" as Liquid

TestCase {
    id: testCase

    name: "LiquidDismissal"
    when: windowShown

    Window {
        id: stage
        width: 800
        height: 600
        visible: true

        Item {
            id: scene
            anchors.fill: parent
        }
    }

    Component {
        id: drawerComponent

        Liquid.LiquidDrawerGroup {
            id: group

            property alias dismissal: closing
            property alias field: field
            property alias pane: pane

            duration: 0
            edge: Liquid.LiquidDrawer.Edge.Top
            alignment: Qt.AlignLeft

            Liquid.LiquidDismissal {
                id: closing
                drawer: group
                onDismissed: group.hide()
            }

            Liquid.LiquidDrawerPane {
                id: pane
                paneId: "main"
                paneWidth: 300
                paneHeight: 300

                TextInput {
                    id: field
                    width: 100
                    height: 20
                }
            }
        }
    }

    // A drawer with the pointer at (100, y).
    function openAt(y: real): var {
        mouseMove(scene, 700, 550);
        const group = createTemporaryObject(drawerComponent, scene);
        verify(group.showPane("main", 100));
        tryCompare(group, "phase", Liquid.LiquidContainer.Phase.Open, 1500);
        mouseMove(scene, 100, y);
        tryCompare(group, "pointerInside", true, 500);
        return group;
    }

    function test_closesOnceThePointerMovesAway() {
        const group = openAt(200);
        mouseMove(scene, 700, 550);
        tryCompare(group, "pointerInside", false, 500);
        verify(!group.dismissal.pointerStranded);
        tryCompare(group, "open", false, 1000);
    }

    function test_staysWhenItShrinksAwayFromTheRestingPointer() {
        const group = openAt(250);
        group.pane.paneHeight = 100;
        tryCompare(group, "pointerInside", false, 1000);
        verify(group.dismissal.pointerStranded);
        verify(group.dismissal.capturesOutside);
        verify(!group.dismissal.clickCloses);
        wait(600);
        verify(group.open);

        group.dismissal.pointerMoved(Qt.point(101, 251));
        verify(group.dismissal.pointerStranded);
        group.dismissal.pointerMoved(Qt.point(110, 250));
        verify(!group.dismissal.pointerStranded);
        tryCompare(group, "open", false, 1000);
    }

    function test_staysOpenFromTheKeyboardUntilThePointerHasVisited() {
        mouseMove(scene, 700, 550);
        const group = createTemporaryObject(drawerComponent, scene);
        group.showPane("main", 100);
        group.dismissal.openedFromKeyboard();
        verify(group.dismissal.clickCloses);
        wait(600);
        verify(group.open);
        mouseMove(scene, 100, 200);
        tryCompare(group.dismissal, "keyboardOpened", false, 500);
        mouseMove(scene, 700, 550);
        tryCompare(group, "open", false, 1000);
    }

    function test_staysOpenWhileATextFieldIsUsed() {
        const group = openAt(200);
        stage.requestActivate();
        tryCompare(stage, "active", true, 1000);
        group.field.forceActiveFocus();
        tryCompare(group, "typing", true, 500);
        mouseMove(scene, 700, 550);
        tryCompare(group, "pointerInside", false, 500);
        verify(group.dismissal.capturesOutside);
        wait(600);
        verify(group.open);
    }
}
