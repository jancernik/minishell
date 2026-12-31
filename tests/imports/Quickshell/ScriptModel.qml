import QtQml.Models

// Stand-in for Quickshell's ScriptModel, which makes a new row for every value.
ListModel {
    id: root

    property var values: []
    property string objectProp: ""

    dynamicRoles: true
    onValuesChanged: {
        root.clear();
        for (const value of root.values)
            root.append({
                modelData: value
            });
    }
}
