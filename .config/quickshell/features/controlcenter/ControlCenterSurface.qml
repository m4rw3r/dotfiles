pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.features.notifications as NotificationsFeature
import qs.features.session as SessionFeature
import qs.features.tray as TrayFeature
import qs.theme

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property bool open
  required property PwNode audioSink
  required property NotificationsFeature.NotificationCenter notificationCenter
  required property SessionFeature.SessionActionController sessionActions
  required property TrayFeature.TrayStateController trayState
  required property ControlCenterState residentState
  readonly property ControlCenter controlCenter: facade
  readonly property bool nativeMenuOpen: companionTray.nativeMenuOpen
  readonly property bool nativeMenuClosePending: companionTray.nativeMenuClosePending
  readonly property real hiddenOffsetY: -Theme.gapLg * 2

  signal dismissRequested()
  signal sessionActionRequested(string action)
  signal notificationDefaultActionRequested(int uid, int generation)

  visible: presentation.presentationVisible
  anchors { left: true; right: true; top: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region {
    width: root.open ? root.width : 0
    height: root.open ? root.height : 0
  }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  WlrLayershell.namespace: "quickshell-control-center"

  function closeNativeMenu(): void { companionTray.closeNativeMenu(); }
  function requestFocus(): void { facade.forceActiveFocus(); }

  MouseArea {
    anchors.fill: parent
    enabled: root.open
    onClicked: root.dismissRequested()
  }

  ControlCenterPresentation {
    id: presentation

    active: root.open
    hiddenOffsetY: root.hiddenOffsetY
    anchors.fill: parent

    TrayFeature.TrayCompanion {
      id: companionTray
      stateController: root.trayState
      window: root
      panelOpen: root.open
      presentationSettled: presentation.settled
      anchors.top: facade.top
      anchors.right: facade.left
      anchors.rightMargin: Theme.gapSm
    }

    ControlCenter {
      id: facade
      audioSink: root.audioSink
      panelOpen: root.open
      popupHost: popupLayer
      notificationCenter: root.notificationCenter
      sessionActions: root.sessionActions
      residentState: root.residentState
      trayExpanded: root.trayState.mode === TrayFeature.TrayStateController.Mode.Expanded
      trayNeedsAttention: root.trayState.hasAttention
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.overlayMargin
      anchors.rightMargin: Theme.overlayMargin
      onTrayToggleRequested: root.trayState.toggleFromControlCenter()
      onCloseRequested: root.dismissRequested()
      onSessionActionRequested: action => root.sessionActionRequested(action)
      onNotificationDefaultActionRequested: (uid, generation) => root.notificationDefaultActionRequested(uid, generation)
    }

    Item {
      id: popupLayer
      anchors.fill: parent
      z: 1
    }
  }
}
// qmllint enable uncreatable-type
