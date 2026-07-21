pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import qs.features.controlcenter.controllers as Controllers
import qs.features.controlcenter.services as Services
import qs.features.notifications as NotificationsFeature
import qs.features.session as SessionFeature

FocusScope {
  id: root

  required property PwNode audioSink
  required property NotificationsFeature.NotificationCenter notificationCenter
  required property SessionFeature.SessionActionController sessionActions
  required property ControlCenterState persistentState
  required property Item popupHost
  required property bool panelOpen
  required property bool trayExpanded
  required property bool trayNeedsAttention

  readonly property int pendingOperationCount: profile.pendingOperationCount
    + keyboard.pendingOperationCount
    + brightness.pendingOperationCount
    + lighting.pendingOperationCount
    + bluetooth.pendingOperationCount
  readonly property bool readyToUnload: pendingOperationCount === 0
    && profile.readyToUnload
    && keyboard.readyToUnload
    && brightness.readyToUnload
    && lighting.readyToUnload
    && wifi.readyToUnload
    && bluetooth.readyToUnload
    && audio.readyToUnload
    && power.readyToUnload
    && notifications.readyToUnload
    && !initialLoadDeadline.running
    && !panelRefreshTimer.running
  readonly property bool popupDismissInProgress: sections.popupDismissInProgress
  readonly property bool overlayDismissActive: sections.overlayDismissActive
  property bool componentReady: false
  property bool initialLoadDeadlineElapsed: false
  property int initialLoadDeadlineMs: 50

  signal closeRequested()
  signal trayToggleRequested()
  signal sessionActionRequested(string action)

  implicitWidth: panel.implicitWidth
  implicitHeight: panel.implicitHeight
  focus: panelOpen

  function beginOpen(): void {
    forceActiveFocus();
    initialLoadDeadline.stop();
    initialLoadDeadlineElapsed = false;
    initialLoadDeadline.restart();
    refreshPanelData();
    panelRefreshTimer.restart();
  }

  function refreshPanelData(): void {
    audio.refresh();
    brightness.refresh();
    lighting.refresh();
    wifiService.refresh();
  }

  function prepareForClose(): void {
    audio.prepareForClose();
    brightness.prepareForClose();
    initialLoadDeadline.stop();
    panelRefreshTimer.stop();
    notifications.prepareForClose();
    power.reset();
    wifi.prepareForClose();
    bluetooth.prepareForClose();
    keyboard.prepareForClose();
    sections.reset();
    initialLoadDeadlineElapsed = false;
  }

  function dismissOverlaySection(): void {
    sections.dismissOverlay();
  }

  Component.onCompleted: {
    componentReady = true;
    if (panelOpen)
      beginOpen();
  }

  onPanelOpenChanged: {
    if (!componentReady)
      return;
    if (panelOpen)
      beginOpen();
    else
      prepareForClose();
  }

  Shortcut {
    sequence: "Escape"
    context: Qt.WindowShortcut
    enabled: root.panelOpen
    onActivated: {
      if (root.overlayDismissActive)
        root.dismissOverlaySection();
      else
        root.closeRequested();
    }
  }

  Services.BrightnessService { id: brightnessService }
  Services.LightingService { id: lightingService }
  Services.WifiService { id: wifiService }
  Services.BluetoothService {
    id: bluetoothService
    adapterKey: "defaultAdapter"
  }

  Controllers.ControlCenterSectionController {
    id: sections

    onSectionTransitioned: (previousSection, nextSection) => {
      if (previousSection === Controllers.ControlCenterSectionController.Section.Wifi
          && nextSection !== Controllers.ControlCenterSectionController.Section.Wifi)
        wifi.cancelPassword();
      if (previousSection === Controllers.ControlCenterSectionController.Section.Bluetooth
          && nextSection !== Controllers.ControlCenterSectionController.Section.Bluetooth)
        bluetooth.prepareForClose();
      if (previousSection === Controllers.ControlCenterSectionController.Section.Power
          && nextSection !== Controllers.ControlCenterSectionController.Section.Power)
        power.reset();
      if (nextSection === Controllers.ControlCenterSectionController.Section.Wifi)
        wifi.showMenu();
    }
    onFocusRestoreRequested: {
      if (root.panelOpen)
        root.forceActiveFocus();
    }
  }

  Controllers.ControlCenterBatteryController { id: batteryController }

  Controllers.ControlCenterAudioController {
    id: audio
    sink: root.audioSink
  }

  Controllers.ControlCenterBrightnessController {
    id: brightness
    service: brightnessService
  }

  Controllers.ControlCenterLightingController {
    id: lighting
    service: lightingService
  }

  Controllers.ControlCenterWifiController {
    id: wifi
    service: wifiService
    initialLoadDeadlineElapsed: root.initialLoadDeadlineElapsed
  }

  Controllers.ControlCenterBluetoothController {
    id: bluetooth
    service: bluetoothService
  }

  Controllers.ControlCenterProfileController {
    id: profile
    // qmllint disable incompatible-type
    persistentState: root.persistentState
    // qmllint enable incompatible-type
  }

  Controllers.ControlCenterKeyboardController {
    id: keyboard
    // qmllint disable incompatible-type
    persistentState: root.persistentState
    // qmllint enable incompatible-type
    onHardwareRefreshRequested: {
      brightness.refresh();
      lighting.refresh();
    }
  }

  Controllers.ControlCenterPowerController {
    id: power
    sessionActions: root.sessionActions
    onActionRequested: action => root.sessionActionRequested(action)
  }

  Controllers.ControlCenterNotificationsController {
    id: notifications
    center: root.notificationCenter
    // qmllint disable incompatible-type
    persistentState: root.persistentState
    // qmllint enable incompatible-type
    open: sections.currentSection === Controllers.ControlCenterSectionController.Section.Notifications
  }

  ControlCenterPanel {
    id: panel
    popupHost: root.popupHost
    sections: sections
    battery: batteryController
    audio: audio
    brightness: brightness
    lighting: lighting
    wifi: wifi
    bluetooth: bluetooth
    profile: profile
    keyboard: keyboard
    power: power
    notifications: notifications
    initialLoadDeadlineElapsed: root.initialLoadDeadlineElapsed
    trayExpanded: root.trayExpanded
    trayNeedsAttention: root.trayNeedsAttention
    onTrayToggleRequested: root.trayToggleRequested()
  }

  Timer {
    id: initialLoadDeadline
    interval: root.initialLoadDeadlineMs
    repeat: false
    onTriggered: root.initialLoadDeadlineElapsed = true
  }

  Timer {
    id: panelRefreshTimer
    interval: 180
    repeat: false
    onTriggered: root.refreshPanelData()
  }
}
