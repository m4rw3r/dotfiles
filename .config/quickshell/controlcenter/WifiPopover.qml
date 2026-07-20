pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "../theme"
import "../ui/primitives"
import "../ui/controls" as Controls
import "../ui/patterns" as Patterns
import "../DelegateModelPolicy.js" as DelegateModelPolicy

Patterns.HeroSheetPopover {
  id: popover

  required property var controller
  required property var wifiService
  readonly property bool delegateModelsActive: visible && wifiService.enabled

  visible: controller.expandedSection === "wifi"
  iconName: "wifi"
  title: controller.wifiTileTitle()
  subtitle: controller.wifiHeroHint()
  hasStatus: wifiService.ready
  statusActive: wifiService.ready && wifiService.enabled && wifiService.hardwareEnabled
  statusBusy: wifiService.busy || wifiService.scanning
  statusToggleEnabled: wifiService.ready && !wifiService.busy && wifiService.hardwareEnabled
  onStatusClicked: controller.toggleWifiEnabled()

  Column {
    width: parent.width
    spacing: Theme.gapSm

    Column {
      width: parent.width
      spacing: Theme.gapXs

      UiText {
        visible: popover.controller.wifiLoading && popover.controller.initialLoadDeadlineElapsed
        text: "Loading Wi-Fi..."
        size: "xs"
        tone: "subtle"
      }

      UiText {
        visible: !popover.wifiService.hardwareEnabled
        text: "Wi-Fi hardware is blocked."
        size: "xs"
        tone: "accent"
        wrapMode: Text.WordWrap
      }

      UiText {
        visible: popover.wifiService.lastError !== ""
        text: popover.wifiService.lastError
        size: "xs"
        tone: "accent"
        wrapMode: Text.WordWrap
      }
    }

    Column {
      id: wifiNetworksSection

      width: parent.width
      spacing: Theme.nudge
      visible: popover.wifiService.ready && popover.wifiService.enabled && popover.wifiService.networks.length > 0

      readonly property int visibleRowCount: 6
      readonly property real viewportMaxHeight: Theme.controlMd * visibleRowCount + Theme.nudge * (visibleRowCount - 1)

      ListView {
        id: wifiNetworkViewport

        width: parent.width
        height: Math.min(contentHeight, wifiNetworksSection.viewportMaxHeight)
        clip: true
        model: DelegateModelPolicy.valuesWhenActive(popover.delegateModelsActive, popover.wifiService.networks)
        currentIndex: -1
        spacing: Theme.nudge
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
          policy: ScrollBar.AsNeeded
        }

        delegate: Controls.PopoverMenuAction {
          id: wifiRow

          required property var modelData
          readonly property var network: modelData

          width: ListView.view.width
          height: implicitHeight
          title: network ? network.ssid : ""
          subtitle: network ? popover.controller.wifiNetworkSubtitle(network) : ""
          actionText: network && !network.active ? "Connect" : ""
          trailingIconName: network && network.active ? "check" : ""
          trailingIconColor: Theme.text
          active: !!(network && network.active)
          enabled: !!network && !popover.wifiService.busy
          onClicked: popover.controller.beginWifiConnect(network)
        }
      }
    }

    UiSurface {
      visible: popover.controller.wifiPasswordTarget !== ""
      width: parent.width
      implicitHeight: passwordColumn.implicitHeight + Theme.insetLg
      tone: "panelOverlay"
      outlined: false
      radius: Theme.radiusLg
      border.width: Theme.stroke
      border.color: Theme.borderSubtle

      Column {
        id: passwordColumn

        width: parent.width - Theme.insetLg
        anchors.left: parent.left
        anchors.leftMargin: Theme.insetSm
        anchors.top: parent.top
        anchors.topMargin: Theme.insetSm
        spacing: Theme.gapXs

        UiText {
          text: `Password required for ${popover.controller.wifiPasswordTarget}`
          size: "xs"
          font.weight: Font.DemiBold
          wrapMode: Text.WordWrap
        }

        TextField {
          id: wifiPasswordField

          width: parent.width
          height: Theme.controlMd
          echoMode: TextInput.Password
          color: Theme.text
          placeholderText: "Network password"
          placeholderTextColor: Theme.textSubtle
          selectionColor: Theme.selection
          selectedTextColor: Theme.textOnAccent
          font.family: Theme.fontFamily
          font.pixelSize: Theme.textSm
          onTextChanged: popover.controller.wifiPassword = text
          onVisibleChanged: {
            if (visible) {
              text = popover.controller.wifiPassword;
              forceActiveFocus();
            }
          }
          Binding on text {
            when: !wifiPasswordField.activeFocus
            value: popover.controller.wifiPassword
          }
          background: Rectangle {
            radius: Theme.radiusMd
            color: Theme.fieldAlt
            border.width: Theme.stroke
            border.color: Theme.divider
          }
        }

        Row {
          spacing: Theme.gapXs

          Controls.Button {
            text: "Connect"
            active: true
            enabled: popover.controller.wifiPassword !== "" && !popover.wifiService.busy
            onClicked: popover.controller.submitWifiPassword()
          }

          Controls.Button {
            text: "Cancel"
            onClicked: {
              popover.controller.wifiPasswordTarget = "";
              popover.controller.wifiPasswordNetwork = null;
              popover.controller.wifiPassword = "";
            }
          }
        }
      }
    }

    UiText {
      visible: popover.wifiService.ready && popover.wifiService.enabled && popover.wifiService.networks.length === 0 && !popover.wifiService.busy && !popover.wifiService.scanning
      text: "No networks available."
      size: "xs"
      tone: "subtle"
    }

    Column {
      width: parent.width
      spacing: 4

      Controls.Divider {
        horizontalInset: Theme.controlSm / 2
      }

      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.wifiService.enabled ? "Turn Off" : "Turn On"
        enabled: popover.wifiService.ready && !popover.wifiService.busy
        onClicked: popover.wifiService.setEnabledState(!popover.wifiService.enabled)
      }

      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.wifiService.busy || popover.wifiService.scanning ? "Refreshing" : "Rescan"
        enabled: popover.wifiService.ready && popover.wifiService.enabled && !popover.wifiService.busy
        onClicked: popover.wifiService.scan()
      }
    }
  }
}
