pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.features.controlcenter.popovers as Popovers
import qs.theme
import qs.ui.controls as Controls
import qs.ui.patterns as Patterns
import qs.ui.primitives as Ui

Item {
  id: root

  required property Item popupHost
  required property Controllers.ControlCenterSectionController sections
  required property Controllers.ControlCenterAudioController audio
  required property Controllers.ControlCenterBrightnessController brightness
  required property Controllers.ControlCenterLightingController lighting
  required property Controllers.ControlCenterWifiController wifi
  required property Controllers.ControlCenterBluetoothController bluetooth
  required property Controllers.ControlCenterProfileController profile
  required property Controllers.ControlCenterKeyboardController keyboard
  required property Controllers.ControlCenterPowerController power
  required property Controllers.ControlCenterNotificationsController notifications
  required property bool initialLoadDeadlineElapsed
  required property bool trayExpanded
  required property bool trayNeedsAttention

  signal trayToggleRequested()

  readonly property var battery: UPower.displayDevice
  readonly property bool batteryAvailable: battery && battery.isPresent && battery.isLaptopBattery
  readonly property int powerSection: Controllers.ControlCenterSectionController.Section.Power
  readonly property int outputsSection: Controllers.ControlCenterSectionController.Section.AudioOutputs
  readonly property int wifiSection: Controllers.ControlCenterSectionController.Section.Wifi
  readonly property int bluetoothSection: Controllers.ControlCenterSectionController.Section.Bluetooth
  readonly property int profileSection: Controllers.ControlCenterSectionController.Section.Profile
  readonly property int lightingSection: Controllers.ControlCenterSectionController.Section.Lighting
  readonly property int notificationsSection: Controllers.ControlCenterSectionController.Section.Notifications

  implicitWidth: 344
  implicitHeight: panel.implicitHeight

  function batterySummary(): string {
    if (!batteryAvailable)
      return "N/A";
    const raw = Number(battery.percentage || 0);
    return `${Math.round(raw <= 1.5 ? raw * 100 : raw)}%`;
  }

  function batteryIconName(): string {
    if (!batteryAvailable)
      return "battery";
    return battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.PendingCharge
      ? "battery-charging" : "battery";
  }

  Ui.UiSurface {
    id: panel

    width: root.implicitWidth
    implicitHeight: content.implicitHeight + Theme.insetMd * 2
    tone: Ui.UiSurface.Tone.PanelOverlay
    outlined: false
    radius: Theme.radiusLg
    border.width: Theme.stroke
    border.color: Theme.borderStrong

    MouseArea { anchors.fill: parent }

    Column {
      id: content

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Theme.insetMd
      anchors.rightMargin: Theme.insetMd
      anchors.top: parent.top
      anchors.topMargin: Theme.insetMd
      spacing: Theme.gapSm

      Row {
        width: parent.width
        height: Theme.controlSm
        spacing: Theme.gapXs

        Controls.StatusChip {
          id: batteryChip
          visible: root.batteryAvailable
          anchors.verticalCenter: parent.verticalCenter
          iconName: root.batteryIconName()
          text: root.batterySummary()
        }

        Item {
          width: Math.max(0, parent.width - (batteryChip.visible ? batteryChip.implicitWidth : 0)
            - keyboardButton.implicitWidth - trayButton.implicitWidth - powerButton.implicitWidth
            - Theme.gapXs * (3 + (batteryChip.visible ? 1 : 0)))
          height: parent.height
        }

        Controls.IconButton {
          id: keyboardButton
          anchors.verticalCenter: parent.verticalCenter
          iconSize: Theme.iconGlyphSm
          circular: true
          iconName: "keyboard"
          active: root.keyboard.onScreenKeyboardBusy || root.keyboard.keyboardRecoveryBusy
          enabled: !root.keyboard.onScreenKeyboardBusy && !root.keyboard.keyboardRecoveryBusy
          pressAndHoldInterval: 700
          onClicked: root.keyboard.toggleOnScreenKeyboard()
          onPressAndHold: root.keyboard.recoverKeyboard()
        }

        Controls.IconButton {
          id: trayButton
          anchors.verticalCenter: parent.verticalCenter
          iconSize: Theme.iconGlyphSm
          circular: true
          iconName: root.trayExpanded ? "panel-right-open" : "panel-right"
          active: root.trayExpanded
          onClicked: root.trayToggleRequested()

          Rectangle {
            visible: root.trayNeedsAttention
            width: 10; height: 10; radius: 5
            color: Theme.accentStrong
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 3
            anchors.rightMargin: 3
            border.width: 1
            border.color: Theme.panelOverlay
          }
        }

        Controls.IconButton {
          id: powerButton
          anchors.verticalCenter: parent.verticalCenter
          iconSize: Theme.iconGlyphSm
          circular: true
          iconName: "power"
          active: root.sections.currentSection === root.powerSection
          enabled: !root.power.busy
          onClicked: root.sections.toggle(root.powerSection)
        }
      }

      Item {
        id: powerSpacer
        width: parent.width
        height: root.sections.currentSection === root.powerSection ? powerPopover.implicitHeight : 0
      }

      Ui.UiText {
        width: parent.width
        visible: root.keyboard.onScreenKeyboardMessage !== ""
        text: root.keyboard.onScreenKeyboardMessage
        size: Ui.UiText.Size.ExtraSmall
        tone: root.keyboard.onScreenKeyboardFailed ? Ui.UiText.Tone.Accent : Ui.UiText.Tone.Subtle
        wrapMode: Text.WordWrap
      }

      Ui.UiText {
        width: parent.width
        visible: root.keyboard.keyboardRecoveryMessage !== ""
        text: root.keyboard.keyboardRecoveryMessage
        size: Ui.UiText.Size.ExtraSmall
        tone: root.keyboard.keyboardRecoveryFailed ? Ui.UiText.Tone.Accent : Ui.UiText.Tone.Subtle
        wrapMode: Text.WordWrap
      }

      Components.HeroClock { width: parent.width }

      Row {
        width: parent.width
        height: Theme.controlSm

        Controls.Slider {
          width: parent.width
          anchors.verticalCenter: parent.verticalCenter
          showIcon: false
          trailingSlotWidth: Theme.controlAccessorySlot - Theme.nudge
          leadingAccessory: [
            Controls.IconButton {
              anchors.centerIn: parent
              width: implicitWidth
              variant: Controls.IconButton.Variant.Minimal
              iconName: root.audio.muted ? "speaker-muted" : "speaker"
              active: root.audio.muted
              enabled: root.audio.ready
              onClicked: root.audio.toggleMute()
            }
          ]
          trailingAccessory: [
            Controls.IconButton {
              anchors.centerIn: parent
              width: implicitWidth
              variant: Controls.IconButton.Variant.Minimal
              iconSize: Theme.iconGlyphSm
              iconName: root.sections.currentSection === root.outputsSection ? "chevron-down" : "chevron-right"
              active: root.sections.currentSection === root.outputsSection
              enabled: root.audio.backendReady
              onClicked: root.sections.toggle(root.outputsSection)
            }
          ]
          value: root.audio.pendingVolume
          enabled: root.audio.ready
          onValueMoved: value => root.audio.stageVolume(value)
          onValueCommitted: value => root.audio.commitVolume(value)
        }
      }

      Ui.UiText {
        visible: root.audio.loading && root.initialLoadDeadlineElapsed
        text: "Loading audio..."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Subtle
      }
      Ui.UiText {
        visible: !root.audio.loading && !root.audio.ready
        text: root.audio.sink ? "Audio unavailable." : "No audio output available."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Accent
        wrapMode: Text.WordWrap
      }

      Item {
        id: outputsSpacer
        width: parent.width
        height: root.sections.currentSection === root.outputsSection ? outputsPopover.implicitHeight : 0
      }

      Row {
        width: parent.width
        height: Theme.controlSm

        Controls.Slider {
          width: parent.width
          anchors.verticalCenter: parent.verticalCenter
          showIcon: false
          trailingSlotWidth: Theme.controlAccessorySlot - Theme.nudge
          leadingAccessory: [
            Controls.IconButton {
              anchors.centerIn: parent
              interactive: false
              variant: Controls.IconButton.Variant.Minimal
              iconName: "sun"
            }
          ]
          from: 0
          to: 100
          value: root.brightness.pendingPercent
          enabled: root.brightness.available
          onValueMoved: value => root.brightness.stagePercent(value)
          onValueCommitted: value => root.brightness.commitPercent(value)
        }
      }

      Ui.UiText {
        visible: root.brightness.loading && root.initialLoadDeadlineElapsed
        text: "Loading brightness..."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Subtle
      }
      Ui.UiText {
        visible: root.brightness.settled && root.brightness.lastError === "" && !root.brightness.available
        text: "No brightness device detected."
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Subtle
      }
      Ui.UiText {
        visible: root.brightness.lastError !== "" && !root.brightness.loading
        text: root.brightness.lastError
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Accent
        wrapMode: Text.WordWrap
      }

      Column {
        width: parent.width
        spacing: 8

        Item {
          id: quickTileSection
          width: parent.width
          height: root.sections.currentSection === root.wifiSection ? wifiPopover.implicitHeight
            : (root.sections.currentSection === root.bluetoothSection ? bluetoothPopover.implicitHeight : quickTileRow.implicitHeight)

          Row {
            id: quickTileRow
            visible: root.sections.currentSection !== root.wifiSection && root.sections.currentSection !== root.bluetoothSection
            width: parent.width
            spacing: 8

            Patterns.QuickToggleMenuTile {
              width: Math.floor((parent.width - parent.spacing) / 2)
              iconName: "wifi"
              title: root.wifi.tileTitle()
              active: root.wifi.ready && root.wifi.enabled
              menuOpen: root.sections.currentSection === root.wifiSection
              enabled: root.wifi.ready
              onPrimaryClicked: root.wifi.toggleEnabled()
              onSecondaryClicked: root.sections.toggle(root.wifiSection)
            }

            Patterns.QuickToggleMenuTile {
              width: Math.floor((parent.width - parent.spacing) / 2)
              iconName: "bluetooth"
              title: root.bluetooth.tileTitle()
              active: root.bluetooth.enabled
              menuOpen: root.sections.currentSection === root.bluetoothSection
              onPrimaryClicked: root.bluetooth.toggleEnabled()
              onSecondaryClicked: root.sections.toggle(root.bluetoothSection)
            }
          }
        }

        Column {
          width: parent.width
          spacing: Theme.gapXs

          Row {
            id: selectorRow
            width: parent.width
            spacing: 8

            Patterns.QuickSelectorTile {
              id: profileTile
              width: root.lighting.commandAvailable ? Math.floor((parent.width - parent.spacing) / 2) : parent.width
              iconName: "gauge"
              title: root.profile.shortLabel
              useActiveStyling: false
              open: root.sections.currentSection === root.profileSection
              onClicked: root.sections.toggle(root.profileSection)
            }

            Patterns.QuickSelectorTile {
              id: lightingTile
              visible: root.lighting.commandAvailable
              width: Math.floor((parent.width - parent.spacing) / 2)
              iconName: "sun"
              title: root.lighting.commandAvailable && !root.lighting.available ? "Unavailable" : root.lighting.levelLabel
              active: root.lighting.available && root.lighting.levelIndex > 0
              enabled: root.lighting.commandAvailable
              useActiveStyling: true
              open: root.sections.currentSection === root.lightingSection
              onClicked: root.sections.toggle(root.lightingSection)
            }
          }

          Ui.UiText {
            visible: root.profile.error !== ""
            width: parent.width
            text: root.profile.error
            size: Ui.UiText.Size.ExtraSmall
            tone: Ui.UiText.Tone.Accent
            wrapMode: Text.WordWrap
          }
        }
      }

      Item {
        id: notificationSection
        width: parent.width
        height: root.sections.currentSection === root.notificationsSection
          ? notificationPopover.implicitHeight : notificationSummary.implicitHeight

        Components.NotificationSummaryTile {
          id: notificationSummary
          visible: root.sections.currentSection !== root.notificationsSection
          width: parent.width
          controller: root.notifications
          onClicked: root.sections.toggleNotifications()
        }
      }
    }

    Ui.UiScrim {
      anchors.fill: parent
      radius: panel.radius
      visible: root.sections.overlayDismissActive
      z: 3
      MouseArea {
        anchors.fill: parent
        onPressed: root.sections.dismissOverlay()
      }
    }
  }

  Components.ControlCenterSectionPopup {
    id: powerPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.powerSection
    section: root.powerSection
    anchorItem: powerSpacer
    popupWidth: content.width
    popupHeight: powerPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Popovers.SessionActionsPopover {
      id: powerPopover
      controller: root.power
      width: powerPopup.popupWidth
    }
  }

  Components.ControlCenterSectionPopup {
    id: outputsPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.outputsSection
    section: root.outputsSection
    anchorItem: outputsSpacer
    popupWidth: content.width
    popupHeight: outputsPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Popovers.AudioOutputsPopover {
      id: outputsPopover
      controller: root.audio
      width: outputsPopup.popupWidth
    }
  }

  Components.ControlCenterSectionPopup {
    id: wifiPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.wifiSection
    section: root.wifiSection
    anchorItem: quickTileSection
    popupWidth: content.width
    popupHeight: wifiPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Popovers.WifiNetworksPopover {
      id: wifiPopover
      controller: root.wifi
      width: wifiPopup.popupWidth
    }
  }

  Components.ControlCenterSectionPopup {
    id: bluetoothPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.bluetoothSection
    section: root.bluetoothSection
    anchorItem: quickTileSection
    popupWidth: content.width
    popupHeight: bluetoothPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Popovers.BluetoothDevicesPopover {
      id: bluetoothPopover
      controller: root.bluetooth
      width: bluetoothPopup.popupWidth
    }
  }

  Components.ControlCenterSectionPopup {
    id: profilePopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.profileSection
    section: root.profileSection
    anchorItem: profileTile
    anchorOffsetY: Math.round((profileTile.height - popupHeight) / 2)
    popupWidth: profilePopover.implicitWidth
    popupHeight: profilePopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Controls.PopoverSurface {
      id: profilePopover
      width: profilePopup.popupWidth

      Repeater {
        model: profilePopup.open ? root.profile.options : []
        delegate: Controls.MenuItem {
          required property var modelData
          readonly property var option: modelData
          width: parent.width
          iconName: "gauge"
          title: option.title
          trailingIconName: option.selected ? "check" : ""
          active: option.selected
          activeStyle: Controls.MenuItem.ActiveStyle.Indicator
          compact: true
          dividerVisible: option.dividerVisible
          enabled: option.enabled && !root.profile.busy
          onClicked: {
            root.sections.closeCurrent();
            root.profile.selectProfile(option.profile);
          }
        }
      }
    }
  }

  Components.ControlCenterSectionPopup {
    id: lightingPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.lightingSection && root.lighting.commandAvailable
    section: root.lightingSection
    anchorItem: lightingTile
    anchorOffsetY: Math.round((lightingTile.height - popupHeight) / 2)
    popupWidth: lightingTile.width
    popupHeight: lightingPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Controls.PopoverSurface {
      id: lightingPopover
      width: lightingPopup.popupWidth
      visible: root.lighting.commandAvailable

      Repeater {
        model: lightingPopup.open ? root.lighting.options : []
        delegate: Controls.MenuItem {
          required property var modelData
          readonly property var option: modelData
          width: parent.width
          iconName: "sun"
          title: option.title
          trailingIconName: root.lighting.levelIndex === option.index ? "check" : ""
          active: root.lighting.levelIndex === option.index
          activeStyle: Controls.MenuItem.ActiveStyle.Indicator
          compact: true
          dividerVisible: option.dividerVisible
          onClicked: {
            root.sections.closeCurrent();
            root.lighting.setLevel(option.index);
          }
        }
      }
    }
  }

  Components.ControlCenterSectionPopup {
    id: notificationsPopup
    hostItem: root.popupHost
    open: root.sections.currentSection === root.notificationsSection
    section: root.notificationsSection
    anchorItem: notificationSection
    popupWidth: content.width
    popupHeight: notificationPopover.implicitHeight
    onDismissed: section => root.sections.popupDismissed(section)

    Popovers.NotificationHistoryPopover {
      id: notificationPopover
      controller: root.notifications
      width: notificationsPopup.popupWidth
    }
  }
}
