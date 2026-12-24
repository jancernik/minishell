pragma ComponentBehavior: Bound

import QtQuick
import "../../services/AudioLogic.js" as AudioLogic

UiStateIcon {
    property bool isSource: false
    property bool muted: false
    property real percent: 0
    readonly property string iconName: AudioLogic.iconName(isSource, muted, percent)

    name: iconName
}
