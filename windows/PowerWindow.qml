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

        // Closes the menu, then runs the action.
        function leave(action: var): void {
            LiquidRegistry.hide(drawer.presentationId, LiquidRegistry.monitorName(root));
            action();
        }

        // The first click arms a choice and the second runs it.
        function choose(name: string, action: var): void {
            if (confirm.ask(name))
                drawer.leave(action);
        }

        onPresentedChanged: confirm.clear()

        presentationId: "power"
        edge: LiquidDrawer.Edge.Bottom
        alignment: Qt.AlignHCenter
        contentWidth: page.implicitWidth
        contentHeight: page.implicitHeight

        UiConfirm {
            id: confirm
            held: choices.children.some(choice => choice.destructive && (choice.hovered || choice.visualFocus))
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
                    text: confirm.pending === "logout" ? "Log out now" : "Log out"
                    iconName: "logout"
                    destructive: confirm.pending === "logout"
                    onClicked: drawer.choose("logout", SessionService.logOut)
                }
                UiPowerChoice {
                    text: confirm.pending === "restart" ? "Restart now" : "Restart"
                    iconName: "restart"
                    destructive: confirm.pending === "restart"
                    onClicked: drawer.choose("restart", SessionService.restart)
                }
                UiPowerChoice {
                    text: confirm.pending === "poweroff" ? "Shut down now" : "Shut down"
                    iconName: "power"
                    destructive: confirm.pending === "poweroff"
                    onClicked: drawer.choose("poweroff", SessionService.powerOff)
                }
            }
        }
    }
}
