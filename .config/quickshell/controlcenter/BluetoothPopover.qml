pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Bluetooth
import "../theme"
import "../ui/primitives"
import "../ui/controls" as Controls
import "../ui/patterns" as Patterns
import "../DelegateModelPolicy.js" as DelegateModelPolicy

Patterns.HeroSheetPopover {
  id: popover

  required property var controller
  required property var bluetoothService
  readonly property bool delegateModelsActive: visible && bluetoothService.enabled
  readonly property var connectedDevices: DelegateModelPolicy.bluetoothDevices(delegateModelsActive, bluetoothService.devices, true)
  readonly property var availableDevices: DelegateModelPolicy.bluetoothDevices(delegateModelsActive, bluetoothService.devices, false)

  visible: controller.expandedSection === "bluetooth"
  sectionSpacing: Theme.gapSm
  iconName: "bluetooth"
  title: controller.bluetoothTileTitle()
  subtitle: controller.bluetoothTileSubtitle()
  hasStatus: !!bluetoothService.adapter
  statusActive: !!(bluetoothService.adapter && bluetoothService.enabled && !bluetoothService.blocked)
  statusBusy: bluetoothService.busy
  statusToggleEnabled: !!bluetoothService.adapter && !bluetoothService.busy && (!bluetoothService.blocked || bluetoothService.unblockAvailable)
  onStatusClicked: controller.toggleBluetoothEnabled()

  Column {
    width: parent.width
    spacing: Theme.gapSm

    Column {
      width: parent.width
      spacing: Theme.gapXs
      visible: !popover.bluetoothService.adapter || popover.controller.bluetoothBlockedMessage() !== "" || popover.bluetoothService.lastError !== ""

      UiText {
        visible: !popover.bluetoothService.adapter
        text: "No Bluetooth adapter found."
        size: "xs"
        tone: "accent"
      }

      UiText {
        visible: popover.controller.bluetoothBlockedMessage() !== ""
        text: popover.controller.bluetoothBlockedMessage()
        size: "xs"
        tone: "accent"
        wrapMode: Text.WordWrap
      }

      UiText {
        visible: popover.bluetoothService.lastError !== ""
        text: popover.bluetoothService.lastError
        size: "xs"
        tone: "accent"
        wrapMode: Text.WordWrap
      }
    }

    Column {
      width: parent.width
      spacing: 4
      visible: popover.bluetoothService.enabled && popover.bluetoothService.connectedCount > 0

      UiText {
        text: "Connected Devices"
        size: "xs"
        tone: "muted"
        font.weight: Font.DemiBold
      }

      Column {
        width: parent.width
        spacing: 4

        Repeater {
          model: popover.connectedDevices

          delegate: Controls.PopoverMenuAction {
            id: connectedDeviceRow

            required property var modelData
            readonly property var device: modelData
            readonly property bool busyState: !!(device && (device.pairing || device.state === BluetoothDeviceState.Connecting))

            width: parent.width
            title: popover.controller.bluetoothDeviceTitle(device)
            subtitle: popover.controller.bluetoothConnectedSubtitle(device)
            actionText: busyState ? "Working" : "Disconnect"
            active: true
            enabled: !busyState
            onClicked: {
              if (busyState)
                return;
              device.disconnect();
            }
          }
        }
      }
    }

    Column {
      id: availableDevicesSection

      width: parent.width
      spacing: 4
      visible: popover.bluetoothService.enabled && popover.bluetoothService.availableCount > 0

      UiText {
        text: "Available Devices"
        size: "xs"
        tone: "muted"
        font.weight: Font.DemiBold
      }

      ListView {
        id: bluetoothScanViewport

        width: parent.width
        height: Math.min(contentHeight, popover.controller.bluetoothScanViewportMaxHeight)
        clip: true
        model: popover.availableDevices
        currentIndex: -1
        spacing: 4
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
          policy: ScrollBar.AsNeeded
        }

        delegate: Controls.PopoverMenuAction {
          id: otherDeviceRow

          required property var modelData
          readonly property var device: modelData
          readonly property bool busyState: !!(device && (device.pairing || device.state === BluetoothDeviceState.Connecting))

          width: ListView.view.width
          height: implicitHeight
          title: popover.controller.bluetoothDeviceTitle(device)
          subtitle: popover.controller.bluetoothAvailableSubtitle(device)
          actionText: busyState ? "Working" : (device && (device.paired || device.bonded) ? "Connect" : "Pair")
          enabled: !busyState
          onClicked: {
            if (busyState)
              return;
            if (device.paired || device.bonded)
              device.connect();
            else
              device.pair();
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
        title: popover.controller.bluetoothPrimaryActionText()
        enabled: !!popover.bluetoothService.adapter && !popover.bluetoothService.busy && (!popover.bluetoothService.blocked || popover.bluetoothService.unblockAvailable)
        onClicked: popover.controller.toggleBluetoothEnabled()
      }

      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.bluetoothService.discovering ? "Stop Scan" : "Scan"
        enabled: !!popover.bluetoothService.adapter && popover.bluetoothService.enabled && !popover.bluetoothService.busy
        onClicked: {
          popover.bluetoothService.setDiscoveryEnabled(!popover.bluetoothService.discovering);
        }
      }
    }
  }
}
