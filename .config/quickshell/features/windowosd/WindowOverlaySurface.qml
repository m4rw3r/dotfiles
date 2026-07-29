pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

Variants {
  id: variants

  required property WindowOverlayController controller
  model: Quickshell.screens

  // qmllint disable uncreatable-type
  PanelWindow {
    id: window

    required property ShellScreen modelData

    screen: modelData
    visible: modelData === variants.controller.targetScreen && content.presentationVisible
    anchors {
      left: true
      right: true
      bottom: true
    }
    implicitHeight: content.implicitHeight + Theme.gapLg
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    color: "transparent"
    mask: Region {
      width: 0
      height: 0
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-window-osd"

    WindowOverlayContent {
      id: content

      title: variants.controller.title
      appId: variants.controller.appId
      active: variants.controller.active
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Theme.gapLg
    }
  }
  // qmllint enable uncreatable-type
}
