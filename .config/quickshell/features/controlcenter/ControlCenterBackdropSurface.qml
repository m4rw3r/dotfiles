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

  visible: presentation.presentationVisible
  anchors { left: true; right: true; top: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region {
    width: root.open ? root.width : 0
    height: root.open ? root.height : 0
  }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "quickshell-control-center-backdrop"

  ControlCenterPresentation {
    id: presentation
    active: root.open
    anchors.fill: parent

    Ui.UiScrim {
      anchors.fill: parent
      MouseArea {
        anchors.fill: parent
        onClicked: root.dismissRequested()
      }
    }
  }
}
// qmllint enable uncreatable-type
