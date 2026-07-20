//@ pragma UseQApplication
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "theme"

ShellRoot {
  id: root

  // One of "", "controlCenter", "launcher", or "gallery". This keeps overlay exclusivity centralized.
  property string activeOverlay: ""
  property bool controlCenterKeepAlive: false
  readonly property bool shadeOpen: activeOverlay === "controlCenter"
  readonly property bool galleryOpen: activeOverlay === "gallery"
  readonly property ControlCenterHost controlCenterHost: controlCenterLoader.item as ControlCenterHost

  function openControlCenter() {
    controlCenterKeepAlive = true;
    const host = controlCenterHost;
    activeOverlay = "controlCenter";
    launcher.closeLauncher();
    if (host)
      host.requestFocus();
  }

  function closeControlCenter() {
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

  function runControlCenterSessionAction(action) {
    closeControlCenter();
    Qt.callLater(function () {
      sessionActions.run(action);
    });
  }

  function dismissControlCenterBackdrop() {
    const host = controlCenterHost;
    if (host)
      host.dismissBackdrop();
    else
      closeControlCenter();
  }

  function openGallery() {
    if (shadeOpen)
      closeControlCenter();
    activeOverlay = "gallery";
    launcher.closeLauncher();
  }

  function closeGallery() {
    if (activeOverlay === "gallery")
      activeOverlay = "";
  }

  function toggleGallery() {
    if (galleryOpen)
      closeGallery();
    else
      openGallery();
  }

  function beginLauncherOverlay() {
    if (shadeOpen)
      closeControlCenter();
    activeOverlay = "launcher";
  }

  function clearLauncherOverlay() {
    if (activeOverlay === "launcher")
      activeOverlay = "";
  }

  SessionActionController {
    id: sessionActions
  }

  NotificationCenter {
    id: notifications
  }

  VolumeOverlayController {
    id: volumeOverlayController

    overlayBlocked: root.activeOverlay !== ""
  }

  TrayStateController {
    id: trayState
  }

  QtObject {
    id: controlCenterState

    property var expandedNotificationGroups: ({})
    property string powerProfileError: ""
    property string onScreenKeyboardMessage: ""
    property bool onScreenKeyboardFailed: false
    property string keyboardRecoveryMessage: ""
    property bool keyboardRecoveryFailed: false
  }

  IpcHandler {
    target: "ui"
    function toggleControlCenter() {
      if (root.shadeOpen)
        root.closeControlCenter();
      else
        root.openControlCenter();
    }
    function showControlCenter() {
      root.openControlCenter();
    }
    function hideControlCenter() {
      root.closeControlCenter();
    }
    function controlCenterLoaded(): bool {
      return controlCenterLoader.item !== null;
    }
    function controlCenterPendingOperations(): int {
      const host = root.controlCenterHost;
      return host ? host.pendingOperationCount : 0;
    }
  }

  IpcHandler {
    target: "volume"

    readonly property bool surfaceMapped: volumeOverlayWindow.visible
    readonly property bool ready: volumeOverlayController.trackedReady

    function flash() {
      volumeOverlayController.flash();
    }
  }

  IpcHandler {
    target: "tray"

    function toggle() {
      trayState.toggle();
    }

    function open() {
      trayState.open();
    }

    function peek() {
      trayState.forcePeek();
    }

    function close() {
      trayState.close();
    }
  }

  IpcHandler {
    target: "gallery"

    function toggle() {
      root.toggleGallery();
    }

    function open() {
      root.openGallery();
    }

    function close() {
      root.closeGallery();
    }
  }

  IpcHandler {
    target: "theme"

    function current() {
      return Theme.current;
    }

    function list() {
      return Theme.themeNames;
    }

    function set(name: string): void {
      Theme.setTheme(String(name));
    }

    function toggle() {
      return Theme.toggleTheme();
    }
  }

  Launcher {
    id: launcher

    onLauncherOpening: root.beginLauncherOverlay()
    onLauncherOpenChanged: {
      if (!launcherOpen)
        root.clearLauncherOverlay();
    }
    onLauncherClosed: root.clearLauncherOverlay()
  }

  // qmllint disable uncreatable-type
  PanelWindow {
    visible: sessionActions.bannerVisible
    anchors {
      top: true
      right: true
    }
    implicitWidth: sessionActionBanner.implicitWidth + Theme.gapLg + Theme.nudge
    implicitHeight: sessionActionBanner.implicitHeight + Theme.gapLg + Theme.nudge
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: sessionActions.errorVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    SessionActionBanner {
      id: sessionActionBanner

      controller: sessionActions
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.overlayMargin
      anchors.rightMargin: Theme.overlayMargin
    }
  }
  // qmllint enable uncreatable-type

  // qmllint disable uncreatable-type
  PanelWindow {
    id: toastWindow

    readonly property real anchorOffsetY: {
      let offset = 0;
      if (sessionActions.bannerVisible)
        offset = Math.max(offset, sessionActionBanner.implicitHeight + Theme.gapSm);
      if (trayState.mode !== "hidden")
        offset = Math.max(offset, standaloneTray.implicitHeight + Theme.gapSm);
      return offset;
    }

    visible: notifications.toastUids.length > 0 && root.activeOverlay === ""
    anchors {
      top: true
      right: true
    }
    implicitWidth: toastStack.implicitWidth + Theme.overlayMargin * 2
    implicitHeight: toastStack.implicitHeight + Theme.overlayMargin * 2 + anchorOffsetY
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    mask: Region {
      item: toastStack
    }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    NotificationToastStack {
      id: toastStack

      notificationCenter: notifications
      suspended: !toastWindow.visible
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.overlayMargin + toastWindow.anchorOffsetY
      anchors.rightMargin: Theme.overlayMargin
    }
  }
  // qmllint enable uncreatable-type

  // qmllint disable uncreatable-type
  PanelWindow {
    id: trayWindow

    visible: trayState.mode !== "hidden" && root.activeOverlay === ""
    anchors {
      top: true
      right: true
    }
    implicitWidth: standaloneTray.implicitWidth + Theme.overlayMargin * 2
    implicitHeight: standaloneTray.implicitHeight + Theme.overlayMargin * 2
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: trayState.mode === "expanded" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    onVisibleChanged: {
      if (visible && trayState.mode === "expanded")
        standaloneTray.forceActiveFocus();
    }

    TrayRail {
      id: standaloneTray

      mode: trayState.mode
      forcedVisible: trayState.peekForced
      stateController: trayState
      controlCenterOpen: false
      delegateModelActive: trayWindow.visible
      panelWindow: trayWindow
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.overlayMargin
      anchors.rightMargin: Theme.overlayMargin

      onDismissRequested: trayState.close()
      onExpandRequested: trayState.openFromPeek()
    }
  }
  // qmllint enable uncreatable-type

  // qmllint disable uncreatable-type
  PanelWindow {
    id: volumeOverlayWindow

    visible: volumeHud.presentationVisible
    anchors {
      top: true
      bottom: true
      right: true
    }
    implicitWidth: volumeHud.implicitWidth + Theme.overlayMargin * 2
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    mask: Region {
      width: 0
      height: 0
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-volume"

    VolumeOverlay {
      id: volumeHud

      value: volumeOverlayController.value
      muted: volumeOverlayController.muted
      active: volumeOverlayController.active
      anchors.right: parent.right
      anchors.rightMargin: Theme.overlayMargin
      anchors.verticalCenter: parent.verticalCenter
    }
  }
  // qmllint enable uncreatable-type

  LazyLoader {
    id: controlCenterLoader

    active: root.controlCenterKeepAlive

    ControlCenterHost {
      panelOpen: root.shadeOpen
      audioSink: volumeOverlayController.trackedSink
      notificationCenter: notifications
      sessionActions: sessionActions
      trayState: trayState
      persistentState: controlCenterState

      onCloseRequested: root.closeControlCenter()
      onSessionActionRequested: action => root.runControlCenterSessionAction(action)
      onReleaseRequested: root.controlCenterKeepAlive = false
    }
  }

  Loader {
    active: root.galleryOpen

    sourceComponent: Component {
      WidgetGalleryWindow {
        galleryOpen: root.galleryOpen
        onCloseRequested: root.closeGallery()
      }
    }
  }
}
