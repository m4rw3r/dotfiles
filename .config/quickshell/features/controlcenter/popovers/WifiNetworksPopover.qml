pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.theme
import qs.ui.controls as Controls
import qs.ui.primitives as Ui
import "../../../core/models/DelegateModelPolicy.js" as DelegateModelPolicy

Components.ControlCenterPopover {
  id: popover

  required property Controllers.ControlCenterWifiController controller
  readonly property bool delegateModelsActive: visible && controller.enabled

  iconName: "wifi"
  title: controller.tileTitle()
  subtitle: controller.heroHint()
  hasStatus: controller.ready
  statusActive: controller.ready && controller.enabled && controller.hardwareEnabled
  statusBusy: controller.busy || controller.scanning
  statusToggleEnabled: controller.ready && !controller.busy && controller.hardwareEnabled
  onStatusClicked: controller.toggleEnabled()

  Column {
    width: parent.width
    spacing: Theme.gapSm

    Column {
      width: parent.width
      spacing: Theme.gapXs

      Ui.UiText {
        visible: !popover.controller.ready && popover.controller.initialLoadDeadlineElapsed
        text: "Loading Wi-Fi..."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Subtle
      }
      Ui.UiText {
        visible: !popover.controller.hardwareEnabled
        text: "Wi-Fi hardware is blocked."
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
      id: networksSection
      width: parent.width
      spacing: Theme.nudge
      visible: popover.controller.ready && popover.controller.enabled && popover.controller.networks.length > 0
      readonly property int visibleRowCount: 6
      readonly property real viewportMaxHeight: Theme.controlMd * visibleRowCount + Theme.nudge * (visibleRowCount - 1)

      ListView {
        width: parent.width
        height: Math.min(contentHeight, networksSection.viewportMaxHeight)
        clip: true
        model: DelegateModelPolicy.valuesWhenActive(popover.delegateModelsActive, popover.controller.networks)
        currentIndex: -1
        spacing: Theme.nudge
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        delegate: Controls.PopoverMenuAction {
          required property var modelData
          readonly property var network: modelData
          width: ListView.view.width
          height: implicitHeight
          title: network ? network.ssid : ""
          subtitle: network ? popover.controller.networkSubtitle(network) : ""
          actionText: network && !network.active ? "Connect" : ""
          trailingIconName: network && network.active ? "check" : ""
          trailingIconColor: Theme.text
          active: !!(network && network.active)
          enabled: !!network && !popover.controller.busy
          onClicked: popover.controller.beginConnect(network)
        }
      }
    }

    Ui.UiSurface {
      visible: popover.controller.passwordTarget !== ""
      width: parent.width
      implicitHeight: passwordColumn.implicitHeight + Theme.insetLg
      tone: Ui.UiSurface.Tone.PanelOverlay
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

        Ui.UiText {
          text: `Password required for ${popover.controller.passwordTarget}`
          size: Ui.UiText.Size.ExtraSmall
          font.weight: Font.DemiBold
          wrapMode: Text.WordWrap
        }

        TextField {
          id: passwordField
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
          onTextChanged: popover.controller.password = text
          onVisibleChanged: {
            if (visible) {
              text = popover.controller.password;
              forceActiveFocus();
            }
          }
          Binding on text {
            when: !passwordField.activeFocus
            value: popover.controller.password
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
            enabled: popover.controller.password !== "" && !popover.controller.busy
            onClicked: popover.controller.submitPassword()
          }
          Controls.Button {
            text: "Cancel"
            onClicked: popover.controller.cancelPassword()
          }
        }
      }
    }

    Ui.UiText {
      visible: popover.controller.ready && popover.controller.enabled
        && popover.controller.networks.length === 0 && !popover.controller.busy && !popover.controller.scanning
      text: "No networks available."
      size: Ui.UiText.Size.ExtraSmall
      tone: Ui.UiText.Tone.Subtle
    }

    Column {
      width: parent.width
      spacing: 4
      Controls.Divider { horizontalInset: Theme.controlSm / 2 }
      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.controller.enabled ? "Turn Off" : "Turn On"
        enabled: popover.controller.ready && !popover.controller.busy
        onClicked: popover.controller.toggleEnabled()
      }
      Controls.PopoverMenuAction {
        width: parent.width
        title: popover.controller.busy || popover.controller.scanning ? "Refreshing" : "Rescan"
        enabled: popover.controller.ready && popover.controller.enabled && !popover.controller.busy
        onClicked: popover.controller.scan()
      }
    }
  }
}
