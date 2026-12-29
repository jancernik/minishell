pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../ui/components" as UI

Item {
    id: root

    width: 300
    height: 400

    UI.UiSectionList {
        id: list

        width: 300

        delegate: TextInput {
            id: field

            required property string key
            property real reveal: 1

            width: list.width
            height: 30
            text: field.key
        }
    }

    TestCase {
        name: "UiSectionList"
        when: windowShown

        function show(keys: var): void {
            list.entries = keys.map(key => ({
                        key: key
                    }));
        }

        function rows(): var {
            const items = list.contentItem.children.filter(item => item.key !== undefined && item.reveal === 1);
            return items.sort((a, b) => a.y - b.y).map(item => item.key);
        }

        function init(): void {
            show([]);
            tryCompare(list, "count", 0);
            wait(350);
        }

        function test_changesInARowEndWithTheRightRows() {
            show(["vpn", "other"]);
            tryCompare(list, "count", 2);
            wait(350);
            show(["title", "home", "vpn", "other", "saved"]);
            show(["title", "home", "office", "vpn", "other", "saved"]);
            tryVerify(() => rows().join() === "title,home,office,vpn,other,saved", 2000, rows().join());
        }

        function test_newRowsLeaveTheFocusWhereItIs() {
            show(["field"]);
            tryCompare(list, "count", 1);
            const field = list.itemAtIndex(0);
            field.forceActiveFocus();
            verify(field.activeFocus);
            show(["newer", "field"]);
            tryCompare(list, "count", 2);
            wait(350);
            verify(field.activeFocus);
        }
    }
}
