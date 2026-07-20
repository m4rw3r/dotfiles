pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.ui.primitives as Ui

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property bool open
  signal dismissRequested()

  visible: open
  anchors { left: true; right: true; top: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region { width: root.width; height: root.height }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "quickshell-control-center-backdrop"

  Ui.UiScrim {
    anchors.fill: parent
    MouseArea {
      anchors.fill: parent
      onClicked: root.dismissRequested()
    }
  }
}
// qmllint enable uncreatable-type
