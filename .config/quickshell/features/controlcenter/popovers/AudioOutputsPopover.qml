pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.theme
import qs.ui.controls as Controls
import qs.ui.primitives as Ui

Components.ControlCenterPopover {
  id: popover

  required property Controllers.ControlCenterAudioController controller

  iconName: controller.ready && controller.muted ? "speaker-muted" : "speaker"
  title: controller.sink ? controller.outputLabel(controller.sink) : "Sound Output"
  subtitle: !controller.backendReady ? "" : (!controller.sink ? "No audio output" : (!controller.ready ? "Audio unavailable" : controller.percentText))
  hasStatus: controller.ready
  statusActive: controller.ready && !controller.muted
  statusToggleEnabled: controller.ready
  onStatusClicked: controller.toggleMute()

  Column {
    width: parent.width
    spacing: Theme.gapSm

    Ui.UiText {
      visible: !popover.controller.loading && !popover.controller.ready
      text: popover.controller.sink ? "Audio unavailable." : "No audio output available."
      size: Ui.UiText.Size.ExtraSmall
      tone: Ui.UiText.Tone.Accent
      wrapMode: Text.WordWrap
    }

    Column {
      width: parent.width
      spacing: 2

      Repeater {
        model: popover.visible ? popover.controller.outputNodes : []

        delegate: Controls.PopoverMenuAction {
          id: outputRow
          required property var modelData
          readonly property var outputNode: modelData
          width: parent.width
          title: popover.controller.outputLabel(outputNode)
          trailingIconName: popover.controller.sink === outputNode ? "check" : ""
          trailingIconColor: Theme.text
          active: popover.controller.sink === outputNode
          onClicked: popover.controller.selectOutput(outputNode)
        }
      }
    }
  }
}
