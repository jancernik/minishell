pragma Singleton

import QtQuick

// Stand-in for services/FontCatalog.qml with one installed font that has every glyph.
QtObject {
    property int revision: 0
    property var families: ["NotoSans Nerd Font Propo"]
    property string error: ""
    property bool ready: true
    function installed(family) {
        return families.indexOf(family) !== -1;
    }
    function ensureCoverage(family) {
    }
    function supports(family, glyph) {
        return installed(family) && glyph !== "";
    }
}
