pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "theme"
import "ui/primitives"

Scope {
  id: root

  required property bool panelOpen
  required property var audioSink
  required property var notificationCenter
  required property var sessionActions
  required property var trayState
  required property var persistentState

  readonly property int pendingOperationCount: controlCenter.pendingOperationCount
  readonly property bool readyToUnload: !panelOpen
    && controlCenter.readyToUnload
    && pendingOperationCount === 0
    && !companionTray.nativeMenuOpen
    && !companionTray.nativeMenuClosePending
    && !controlCenterWindow.visible
    && !controlCenterBackdropWindow.visible
  property bool releaseCheckScheduled: false

  signal closeRequested
  signal sessionActionRequested(string action)
  signal releaseRequested

  function dismissBackdrop() {
    if (controlCenter.popupDismissInProgress)
      return;
    if (controlCenter.overlayDismissActive)
      controlCenter.dismissOverlaySection();
    else
      closeRequested();
  }

  function prepareForClose() {
    controlCenter.prepareForClose();
    companionTray.closeNativeMenu();
  }

  function requestFocus() {
    controlCenter.forceActiveFocus();
  }

  function requestReleaseWhenReady() {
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

  // qmllint disable uncreatable-type
  PanelWindow {
    id: controlCenterBackdropWindow

    visible: root.panelOpen
    anchors {
      left: true
      right: true
      top: true
      bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    mask: Region {
      width: controlCenterBackdropWindow.width
      height: controlCenterBackdropWindow.height
    }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-control-center-backdrop"

    onVisibleChanged: root.requestReleaseWhenReady()

    UiScrim {
      anchors.fill: parent

      MouseArea {
        anchors.fill: parent
        onClicked: root.dismissBackdrop()
      }
    }
  }

  PanelWindow {
    id: controlCenterWindow

    visible: root.panelOpen
    anchors {
      left: true
      right: true
      top: true
      bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    mask: Region {
      width: controlCenterWindow.width
      height: controlCenterWindow.height
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "quickshell-control-center"

    onVisibleChanged: {
      if (visible)
        root.requestFocus();
      root.requestReleaseWhenReady();
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismissBackdrop()
    }

    TrayRail {
      id: companionTray

      visible: root.trayState.mode !== "hidden"
      mode: root.trayState.mode
      forcedVisible: root.trayState.peekForced
      stateController: root.trayState
      controlCenterOpen: true
      delegateModelActive: root.panelOpen && root.trayState.mode !== "hidden"
      panelWindow: controlCenterWindow
      anchors.top: controlCenter.top
      anchors.right: controlCenter.left
      anchors.rightMargin: Theme.gapSm

      onNativeMenuOpenChanged: root.requestReleaseWhenReady()
      onNativeMenuClosePendingChanged: root.requestReleaseWhenReady()
      onDismissRequested: root.trayState.close()
      onExpandRequested: root.trayState.openFromPeek()
    }

    ControlCenter {
      id: controlCenter

      audioSink: root.audioSink
      panelOpen: root.panelOpen
      popupHost: popupLayer
      notificationCenter: root.notificationCenter
      sessionActions: root.sessionActions
      persistentState: root.persistentState
      trayVisible: root.trayState.mode !== "hidden"
      trayExpanded: root.trayState.mode === "expanded"
      trayNeedsAttention: root.trayState.hasAttention
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.overlayMargin
      anchors.rightMargin: Theme.overlayMargin

      onPendingOperationCountChanged: root.requestReleaseWhenReady()
      onReadyToUnloadChanged: root.requestReleaseWhenReady()
      onTrayToggleRequested: root.trayState.toggleFromControlCenter()
      onCloseRequested: root.closeRequested()
      onSessionActionRequested: action => root.sessionActionRequested(action)
    }

    Item {
      id: popupLayer

      anchors.fill: parent
      z: 1
    }
  }
  // qmllint enable uncreatable-type
}
