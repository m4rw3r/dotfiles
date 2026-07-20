pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.ui.controls as Controls

Components.ControlCenterPopover {
  id: popover

  required property Controllers.ControlCenterPowerController controller

  iconName: controller.heroIcon
  title: controller.heroTitle
  subtitle: controller.heroHint

  Column {
    width: parent.width
    spacing: 4

    Repeater {
      model: popover.visible ? popover.controller.menuEntries : []

      delegate: Item {
        required property var modelData
        readonly property var entry: modelData
        readonly property bool actionRequiresConfirmation: entry.kind === "action" && entry.requiresConfirmation === true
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
          actionText: parent.actionRequiresConfirmation && popover.controller.pendingAction === parent.entry.id ? "Confirm" : ""
          active: parent.actionRequiresConfirmation && popover.controller.pendingAction === parent.entry.id
          enabled: !popover.controller.busy
          onClicked: popover.controller.trigger(parent.entry.id)
        }
      }
    }
  }
}
