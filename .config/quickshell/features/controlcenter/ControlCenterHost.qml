pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.features.notifications as NotificationsFeature
import qs.features.session as SessionFeature
import qs.features.tray as TrayFeature

Scope {
  id: root

  required property bool panelOpen
  required property PwNode audioSink
  required property NotificationsFeature.NotificationCenter notificationCenter
  required property SessionFeature.SessionActionController sessionActions
  required property TrayFeature.TrayStateController trayState
  required property ControlCenterState residentState

  readonly property int pendingOperationCount: surface.controlCenter.pendingOperationCount
  readonly property bool readyToUnload: !panelOpen
    && surface.controlCenter.readyToUnload
    && pendingOperationCount === 0
    && !surface.nativeMenuOpen
    && !surface.nativeMenuClosePending
    && !surface.visible
    && !backdrop.visible
  property bool releaseCheckScheduled: false

  signal closeRequested()
  signal sessionActionRequested(string action)
  signal notificationDefaultActionRequested(int uid, int generation)
  signal releaseRequested()

  function dismissBackdrop(): void {
    const controlCenter = surface.controlCenter;
    if (controlCenter.popupDismissInProgress)
      return;
    if (controlCenter.overlayDismissActive)
      controlCenter.dismissOverlaySection();
    else
      closeRequested();
  }

  function prepareForClose(): void {
    surface.controlCenter.prepareForClose();
    surface.closeNativeMenu();
  }

  function requestFocus(): void {
    surface.requestFocus();
  }

  function requestReleaseWhenReady(): void {
    if (!readyToUnload || releaseCheckScheduled)
      return;
    releaseCheckScheduled = true;
    Qt.callLater(function () {
      if (!root.readyToUnload) {
        root.releaseCheckScheduled = false;
        return;
      }
      Qt.callLater(function () {
        root.releaseCheckScheduled = false;
        if (root.readyToUnload)
          root.releaseRequested();
      });
    });
  }

  onPanelOpenChanged: {
    if (!panelOpen)
      requestReleaseWhenReady();
  }
  onReadyToUnloadChanged: requestReleaseWhenReady()

  ControlCenterBackdropSurface {
    id: backdrop
    open: root.panelOpen
    onVisibleChanged: root.requestReleaseWhenReady()
    onDismissRequested: root.dismissBackdrop()
  }

  ControlCenterSurface {
    id: surface
    open: root.panelOpen
    audioSink: root.audioSink
    notificationCenter: root.notificationCenter
    sessionActions: root.sessionActions
    trayState: root.trayState
    residentState: root.residentState
    onVisibleChanged: {
      if (visible)
        root.requestFocus();
      root.requestReleaseWhenReady();
    }
    onDismissRequested: root.dismissBackdrop()
    onSessionActionRequested: action => root.sessionActionRequested(action)
    onNotificationDefaultActionRequested: (uid, generation) => root.notificationDefaultActionRequested(uid, generation)
  }

  Connections {
    target: surface.controlCenter
    function onPendingOperationCountChanged() { root.requestReleaseWhenReady(); }
    function onReadyToUnloadChanged() { root.requestReleaseWhenReady(); }
  }

  Connections {
    target: surface
    function onNativeMenuOpenChanged() { root.requestReleaseWhenReady(); }
    function onNativeMenuClosePendingChanged() { root.requestReleaseWhenReady(); }
  }
}
