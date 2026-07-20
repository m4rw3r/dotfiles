pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Bluetooth
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.theme
import qs.ui.controls as Controls
import qs.ui.primitives as Ui
import "../../../core/models/DelegateModelPolicy.js" as DelegateModelPolicy

Components.ControlCenterPopover {
  id: popover

  required property Controllers.ControlCenterBluetoothController controller
  readonly property bool delegateModelsActive: visible && controller.enabled
  readonly property var connectedDevices: DelegateModelPolicy.bluetoothDevices(delegateModelsActive, controller.devices, true)
  readonly property var availableDevices: DelegateModelPolicy.bluetoothDevices(delegateModelsActive, controller.devices, false)

  sectionSpacing: Theme.gapSm
  iconName: "bluetooth"
  title: controller.tileTitle()
  subtitle: controller.tileSubtitle()
  hasStatus: controller.adapterAvailable
  statusActive: controller.adapterAvailable && controller.enabled && !controller.blocked
  statusBusy: controller.busy
  statusToggleEnabled: controller.adapterAvailable && !controller.busy && (!controller.blocked || controller.unblockAvailable)
  onStatusClicked: controller.toggleEnabled()

  Column {
    width: parent.width
    spacing: Theme.gapSm

    Column {
      width: parent.width
      spacing: Theme.gapXs
      visible: !popover.controller.adapterAvailable || popover.controller.blockedMessage() !== "" || popover.controller.lastError !== ""

      Ui.UiText {
        visible: !popover.controller.adapterAvailable
        text: "No Bluetooth adapter found."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Accent
      }
      Ui.UiText {
        visible: popover.controller.blockedMessage() !== ""
        text: popover.controller.blockedMessage()
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Accent
        wrapMode: Text.WordWrap
      }
      Ui.UiText {
        visible: popover.controller.lastError !== ""
        text: popover.controller.lastError
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Accent
        wrapMode: Text.WordWrap
      }
    }

    Column {
      width: parent.width
      spacing: 4
      visible: popover.controller.enabled && popover.controller.connectedCount > 0
      Ui.UiText { text: "Connected Devices"; size: Ui.UiText.Size.ExtraSmall; tone: Ui.UiText.Tone.Muted; font.weight: Font.DemiBold }
      Repeater {
        model: popover.connectedDevices
        delegate: Controls.PopoverMenuAction {
          required property var modelData
          readonly property var device: modelData
          readonly property bool busyState: !!device && (device.pairing || device.state === BluetoothDeviceState.Connecting)
          width: parent.width
          title: popover.controller.deviceTitle(device)
          subtitle: popover.controller.connectedSubtitle(device)
          actionText: busyState ? "Working" : "Disconnect"
          active: true
          enabled: !busyState
          onClicked: popover.controller.disconnectDevice(device)
        }
      }
    }

    Column {
      id: availableSection
      width: parent.width
      spacing: 4
      visible: popover.controller.enabled && popover.controller.availableCount > 0
      Ui.UiText { text: "Available Devices"; size: Ui.UiText.Size.ExtraSmall; tone: Ui.UiText.Tone.Muted; font.weight: Font.DemiBold }
      ListView {
        width: parent.width
        height: Math.min(contentHeight, Theme.controlMd * 6 + 4 * 5)
        clip: true
        model: popover.availableDevices
        currentIndex: -1
        spacing: 4
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Controls.PopoverMenuAction {
          required property var modelData
          readonly property var device: modelData
          readonly property bool busyState: !!device && (device.pairing || device.state === BluetoothDeviceState.Connecting)
          width: ListView.view.width
          height: implicitHeight
          title: popover.controller.deviceTitle(device)
          subtitle: popover.controller.availableSubtitle(device)
          actionText: busyState ? "Working" : (device && (device.paired || device.bonded) ? "Connect" : "Pair")
          enabled: !busyState
          onClicked: {
            if (device.paired || device.bonded)
              popover.controller.connectDevice(device);
            else
              popover.controller.pairDevice(device);
          }
        }
      }
    }

    Column {
      width: parent.width
      spacing: 4
      Controls.Divider {}
      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.controller.primaryActionText()
        enabled: popover.controller.adapterAvailable && !popover.controller.busy
          && (!popover.controller.blocked || popover.controller.unblockAvailable)
        onClicked: popover.controller.toggleEnabled()
      }
      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.controller.discovering ? "Stop Scan" : "Scan"
        enabled: popover.controller.adapterAvailable && popover.controller.enabled && !popover.controller.busy
        onClicked: popover.controller.toggleDiscovery()
      }
    }
  }
}
