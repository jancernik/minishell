pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.services
import qs.theme
import qs.ui.components

// The power menu: a modal drawer at the bottom center of a monitor with
// Suspend, Log out, Restart and Shut down. All but Suspend ask for a second
// click. Open it with `LiquidRegistry.show("power", monitorName)`.
LiquidModalSurface {
    id: root

    LiquidDrawer {
        id: drawer

        property string confirming: ""

        // Closes the menu, then runs the action.
        function leave(action: var): void {
            LiquidRegistry.hide(drawer.presentationId, LiquidRegistry.monitorName(root));
            action();
        }

        // The first click arms a choice and the second runs it.
        function choose(name: string, action: var): void {
            if (drawer.confirming === name)
                drawer.leave(action);
            else
                drawer.confirming = name;
        }

        onPresentedChanged: drawer.confirming = ""

        presentationId: "power"
        edge: LiquidDrawer.Edge.Bottom
        alignment: Qt.AlignHCenter
        inset: 0
        contentWidth: page.implicitWidth
        contentHeight: page.implicitHeight

        Timer {
            interval: 4000
            running: drawer.confirming !== ""
            onTriggered: drawer.confirming = ""
        }

        UiDrawerPage {
            id: page
            anchors.fill: parent
            implicitWidth: choices.implicitWidth + padding * 2

            header: UiSectionTitle {
                width: parent.width
                heading: true
                title: "Power"
            }

            Row {
                id: choices
                spacing: UiMetrics.gap

                UiPowerChoice {
                    text: "Suspend"
                    iconName: "suspend"
                    onClicked: drawer.leave(SessionService.suspend)
                }
                UiPowerChoice {
                    text: drawer.confirming === "logout" ? "Log out now" : "Log out"
                    iconName: "logout"
                    destructive: drawer.confirming === "logout"
                    onClicked: drawer.choose("logout", SessionService.logOut)
                }
                UiPowerChoice {
                    text: drawer.confirming === "restart" ? "Restart now" : "Restart"
                    iconName: "restart"
                    destructive: drawer.confirming === "restart"
                    onClicked: drawer.choose("restart", SessionService.restart)
                }
                UiPowerChoice {
                    text: drawer.confirming === "poweroff" ? "Shut down now" : "Shut down"
                    iconName: "power"
                    destructive: drawer.confirming === "poweroff"
                    onClicked: drawer.choose("poweroff", SessionService.powerOff)
                }
            }
        }
    }
}
