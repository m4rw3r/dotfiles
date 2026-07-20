pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "ui/primitives"

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  signal closeRequested()

  visible: true
  anchors { left: true; right: true; top: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region {
    width: root.width
    height: root.height
  }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

  Component.onCompleted: gallery.forceActiveFocus()

  UiScrim {
    anchors.fill: parent

    MouseArea {
      anchors.fill: parent
      onClicked: root.closeRequested()
    }
  }

  WidgetGallery {
    id: gallery

    anchors.centerIn: parent
    onCloseRequested: root.closeRequested()
  }
}
// qmllint enable uncreatable-type
