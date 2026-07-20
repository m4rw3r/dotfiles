pragma ComponentBehavior: Bound

import QtQuick
import "../ui/controls" as Controls
import "../ui/patterns" as Patterns

Patterns.HeroSheetPopover {
  id: popover

  required property var controller
  readonly property var sessionActions: controller.sessionActions

  visible: controller.powerMenuOpen
  iconName: sessionActions.actionIcon(controller.powerHeroAction())
  title: sessionActions.actionTitle(controller.powerHeroAction())
  subtitle: controller.powerHeroHint()

  Column {
    width: parent.width
    spacing: 4

    Column {
      width: parent.width
      spacing: 2

      Repeater {
        model: popover.visible ? popover.sessionActions.powerMenuEntries : []

        delegate: Item {
          required property var modelData
          readonly property var entry: modelData

          width: parent.width
          height: entry.kind === "divider" ? divider.height : action.implicitHeight

          Controls.Divider {
            id: divider
            visible: parent.entry.kind === "divider"
          }

          Controls.PopoverMenuAction {
            id: action

            visible: parent.entry.kind === "action"
            width: parent.width
            title: parent.entry.title || ""
            actionText: parent.entry.requiresConfirmation && popover.controller.pendingPowerAction === parent.entry.action ? "Confirm" : ""
            active: parent.entry.requiresConfirmation && popover.controller.pendingPowerAction === parent.entry.action
            enabled: !popover.controller.sessionActionBusy
            onClicked: {
              if (parent.entry.requiresConfirmation)
                popover.controller.triggerPowerAction(parent.entry.action);
              else
                popover.controller.runSessionAction(parent.entry.action);
            }
          }
        }
      }
    }
  }
}
