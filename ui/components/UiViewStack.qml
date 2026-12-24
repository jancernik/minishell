pragma ComponentBehavior: Bound

import QtQuick

// Shows one of its UiStackPage children at a time, such as the views behind a
// segmented control. Changing `currentIndex` crossfades the pages; changing
// it again mid-fade reverses from the current opacities. The height follows
// the current page at once, so a drawer around the stack can morph to it.
Item {
    id: root

    property int currentIndex: 0
    default property alias pages: host.data
    readonly property Item currentPage: host.children[currentIndex] ?? null

    implicitWidth: currentPage?.implicitWidth ?? 0
    implicitHeight: currentPage?.implicitHeight ?? 0

    Item {
        id: host
        width: root.width
        height: root.height
    }
}
