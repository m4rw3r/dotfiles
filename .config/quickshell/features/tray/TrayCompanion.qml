pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Item {
  id: root

  required property TrayStateController stateController
  required property QsWindow window
  required property bool panelOpen
  required property bool presentationSettled
  readonly property bool nativeMenuOpen: nativeMenu.open
  readonly property bool nativeMenuClosePending: nativeMenu.closePending

  visible: stateController.mode !== TrayStateController.Mode.Hidden
  implicitWidth: rail.implicitWidth
  implicitHeight: rail.implicitHeight
  width: implicitWidth
  height: implicitHeight

  function closeNativeMenu(): void {
    nativeMenu.close();
  }

  TrayNativeMenu {
    id: nativeMenu
    window: root.window
    activationEnabled: root.panelOpen && root.presentationSettled && !rail.introRunning
  }

  TrayRail {
    id: rail

    mode: root.stateController.mode
    items: root.stateController.items
    nativeMenu: nativeMenu
    companion: true
    forcedVisible: root.stateController.peekForced
    delegateModelActive: root.panelOpen && root.stateController.mode !== TrayStateController.Mode.Hidden
    onDismissRequested: root.stateController.close()
    onExpandRequested: root.stateController.openFromPeek()
  }
}
