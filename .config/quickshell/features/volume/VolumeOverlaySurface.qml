pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property VolumeOverlayController controller
  readonly property bool mapped: visible

  visible: content.presentationVisible
  anchors {
    top: true
    bottom: true
    right: true
  }
  implicitWidth: content.implicitWidth + Theme.overlayMargin * 2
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

  VolumeOverlayContent {
    id: content

    value: root.controller.value
    muted: root.controller.muted
    active: root.controller.active
    anchors.right: parent.right
    anchors.rightMargin: Theme.overlayMargin
    anchors.verticalCenter: parent.verticalCenter
  }
}
// qmllint enable uncreatable-type
