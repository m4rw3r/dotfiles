pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property TrayStateController stateController
  required property bool blocked
  readonly property bool mapped: visible
  readonly property real contentHeight: rail.implicitHeight

  visible: stateController.mode !== TrayStateController.Mode.Hidden && !blocked
  anchors {
    top: true
    right: true
  }
  implicitWidth: rail.implicitWidth + Theme.overlayMargin * 2
  implicitHeight: rail.implicitHeight + Theme.overlayMargin * 2
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: stateController.mode === TrayStateController.Mode.Expanded
    ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  onVisibleChanged: {
    if (visible && stateController.mode === TrayStateController.Mode.Expanded)
      rail.forceActiveFocus();
  }

  TrayNativeMenu {
    id: nativeMenu
    window: root
  }

  TrayRail {
    id: rail

    mode: root.stateController.mode
    items: root.stateController.items
    nativeMenu: nativeMenu
    companion: false
    forcedVisible: root.stateController.peekForced
    delegateModelActive: root.visible
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Theme.overlayMargin
    anchors.rightMargin: Theme.overlayMargin
    onDismissRequested: root.stateController.close()
    onExpandRequested: root.stateController.openFromPeek()
  }
}
// qmllint enable uncreatable-type
