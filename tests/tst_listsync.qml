import QtQuick
import QtTest
import "../ui/components/ListSync.js" as ListSync

TestCase {
    name: "ListSync"

    ListModel {
        id: model
    }

    // Counts the model's change signals by kind.
    QtObject {
        id: changes

        property int inserted: 0
        property int removed: 0
        property int moved: 0
    }

    Connections {
        target: model
        function onRowsInserted(): void {
            changes.inserted += 1;
        }
        function onRowsRemoved(): void {
            changes.removed += 1;
        }
        function onRowsMoved(): void {
            changes.moved += 1;
        }
    }

    function keys() {
        const result = [];
        for (let index = 0; index < model.count; ++index)
            result.push(model.get(index).key);
        return result;
    }

    function entries(list) {
        return list.map(key => ({
                    key: key,
                    section: "a"
                }));
    }

    function resetCounts() {
        changes.inserted = 0;
        changes.removed = 0;
        changes.moved = 0;
    }

    function init() {
        model.clear();
        resetCounts();
    }

    function test_fillsEmptyModel() {
        ListSync.sync(model, entries(["a", "b", "c"]));
        compare(keys(), ["a", "b", "c"]);
        compare(changes.inserted, 3);
    }

    function test_movesInsteadOfRebuilding() {
        ListSync.sync(model, entries(["a", "b", "c", "d"]));
        resetCounts();
        ListSync.sync(model, entries(["d", "a", "b", "c"]));
        compare(keys(), ["d", "a", "b", "c"]);
        compare(changes.moved, 1);
        compare(changes.inserted, 0);
        compare(changes.removed, 0);
    }

    function test_movesOnlyTheRowThatMovedDown() {
        ListSync.sync(model, entries(["a", "b", "c", "d"]));
        resetCounts();
        compare(ListSync.sync(model, entries(["b", "c", "d", "a"])), ["a"]);
        compare(keys(), ["b", "c", "d", "a"]);
        compare(changes.moved, 1);
    }

    function test_reachesAnyOrder() {
        const start = "abcdef".split("");
        const targets = ["fedcba", "cafbed", "badcfe", "xeayc"].map(order => order.split(""));
        for (const target of targets) {
            ListSync.sync(model, entries(start));
            ListSync.sync(model, entries(target));
            compare(keys(), target);
        }
    }

    function test_removesAndInserts() {
        ListSync.sync(model, entries(["a", "b", "c"]));
        resetCounts();
        ListSync.sync(model, entries(["a", "x", "c"]));
        compare(keys(), ["a", "x", "c"]);
        compare(changes.removed, 1);
        compare(changes.inserted, 1);
        compare(changes.moved, 0);
    }

    function test_updatesFieldsInPlace() {
        ListSync.sync(model, entries(["a", "b"]));
        resetCounts();
        ListSync.sync(model, [
            {
                key: "a",
                section: "a"
            },
            {
                key: "b",
                section: "z"
            }
        ]);
        compare(model.get(1).section, "z");
        compare(changes.inserted + changes.removed + changes.moved, 0);
    }

    function test_emptiesModel() {
        ListSync.sync(model, entries(["a", "b"]));
        ListSync.sync(model, []);
        compare(model.count, 0);
    }
}
