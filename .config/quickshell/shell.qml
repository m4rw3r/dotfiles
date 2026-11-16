//@ pragma UseQApplication
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.features.battery as BatteryFeature
import qs.features.controlcenter as ControlCenterFeature
import qs.features.launcher as LauncherFeature
import qs.features.notifications as NotificationsFeature
import qs.features.session as SessionFeature
import qs.features.tray as TrayFeature
import qs.features.volume as VolumeFeature
import qs.features.windowosd as WindowOsdFeature
import qs.theme

ShellRoot {
  id: root

  property string activeOverlay: ""
  property bool controlCenterKeepAlive: false
  readonly property bool shadeOpen: activeOverlay === "controlCenter"
  readonly property ControlCenterFeature.ControlCenterHost controlCenterHost:
    controlCenterLoader.item as ControlCenterFeature.ControlCenterHost
  readonly property real notificationTopInset: {
    let offset = 0;
    if (sessionActions.bannerVisible)
      offset = Math.max(offset, sessionActionSurface.contentHeight + Theme.gapSm);
    if (trayState.mode !== TrayFeature.TrayStateController.Mode.Hidden)
      offset = Math.max(offset, traySurface.contentHeight + Theme.gapSm);
    return offset;
  }

  function openControlCenter(): void {
    controlCenterKeepAlive = true;
    const host = controlCenterHost;
    activeOverlay = "controlCenter";
    launcher.closeLauncher();
    if (host)
      host.requestFocus();
  }

  function closeControlCenter(): void {
    const host = controlCenterHost;
    if (host)
      host.prepareForClose();
    if (activeOverlay === "controlCenter")
      activeOverlay = "";
    if (!trayState.userPinned)
      trayState.collapseToPeekOrHidden();
    if (host)
      host.requestReleaseWhenReady();
    else
      controlCenterKeepAlive = false;
  }

  function runControlCenterSessionAction(action: string): void {
    closeControlCenter();
    Qt.callLater(function () { sessionActions.run(action); });
  }

  function runControlCenterNotificationDefaultAction(uid: int, generation: int): void {
    closeControlCenter();
    Qt.callLater(function () { notifications.activateAndForgetEntry(uid, generation); });
  }

  function beginLauncherOverlay(): void {
    if (shadeOpen)
      closeControlCenter();
    activeOverlay = "launcher";
  }

  function clearLauncherOverlay(): void {
    if (activeOverlay === "launcher")
      activeOverlay = "";
  }

  SessionFeature.SessionActionController { id: sessionActions }
  NotificationsFeature.NotificationCenter { id: notifications }
  TrayFeature.TrayStateController { id: trayState }
  ControlCenterFeature.ControlCenterState { id: controlCenterState }

  BatteryFeature.BatteryWarnings {
    notificationCenter: notifications
  }

  VolumeFeature.VolumeOverlayController {
    id: volumeOverlayController
    overlayBlocked: root.activeOverlay !== ""
  }

  WindowOsdFeature.NiriOverviewController {
    id: niriOverviewController
  }

  WindowOsdFeature.WindowOverlayController {
    id: windowOverlayController
    overlayBlocked: root.activeOverlay !== "" || niriOverviewController.overviewOpen
  }

  LauncherFeature.Launcher {
    id: launcher
    onLauncherOpening: root.beginLauncherOverlay()
    onLauncherOpenChanged: {
      if (!launcherOpen)
        root.clearLauncherOverlay();
    }
    onLauncherClosed: root.clearLauncherOverlay()
  }

  SessionFeature.SessionActionSurface {
    id: sessionActionSurface
    controller: sessionActions
  }

  TrayFeature.TrayStandaloneSurface {
    id: traySurface
    stateController: trayState
    blocked: root.activeOverlay !== ""
  }

  NotificationsFeature.NotificationToastSurface {
    notificationCenter: notifications
    blocked: root.activeOverlay !== ""
    topInset: root.notificationTopInset
  }

  VolumeFeature.VolumeOverlaySurface {
    id: volumeSurface
    controller: volumeOverlayController
  }

  WindowOsdFeature.WindowOverlaySurface {
    controller: windowOverlayController
  }

  WindowOsdFeature.OverviewOverlaySurface {
    controller: niriOverviewController
  }

  IpcHandler {
    target: "ui"
    function toggleControlCenter() {
      if (root.shadeOpen) root.closeControlCenter(); else root.openControlCenter();
    }
    function showControlCenter() { root.openControlCenter(); }
    function hideControlCenter() { root.closeControlCenter(); }
    function controlCenterLoaded(): bool { return controlCenterLoader.item !== null; }
    function controlCenterPendingOperations(): int {
      const host = root.controlCenterHost;
      return host ? host.pendingOperationCount : 0;
    }
  }

  IpcHandler {
    target: "volume"
    readonly property bool surfaceMapped: volumeSurface.mapped
    readonly property bool ready: volumeOverlayController.trackedReady
    function flash() { volumeOverlayController.flash(); }
  }

  IpcHandler {
    target: "tray"
    function toggle() { trayState.toggle(); }
    function open() { trayState.open(); }
    function peek() { trayState.forcePeek(); }
    function close() { trayState.close(); }
  }

  IpcHandler {
    target: "theme"
    function current() { return Theme.current; }
    function list() { return Theme.themeNames; }
    function set(name: string): void { Theme.setTheme(String(name)); }
    function toggle() { return Theme.toggleTheme(); }
  }

  LazyLoader {
    id: controlCenterLoader
    active: root.controlCenterKeepAlive

    ControlCenterFeature.ControlCenterHost {
      panelOpen: root.shadeOpen
      audioSink: volumeOverlayController.trackedSink
      notificationCenter: notifications
      sessionActions: sessionActions
      trayState: trayState
      residentState: controlCenterState
      onCloseRequested: root.closeControlCenter()
      onSessionActionRequested: action => root.runControlCenterSessionAction(action)
      onNotificationDefaultActionRequested: (uid, generation) => root.runControlCenterNotificationDefaultAction(uid, generation)
      onReleaseRequested: root.controlCenterKeepAlive = false
    }
  }
}
