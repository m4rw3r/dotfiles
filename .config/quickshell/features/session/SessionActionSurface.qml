pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property SessionActionController controller
  readonly property bool mapped: visible
  readonly property real contentHeight: banner.implicitHeight

  visible: controller.bannerVisible
  anchors {
    top: true
    right: true
  }
  implicitWidth: banner.implicitWidth + Theme.gapLg + Theme.nudge
  implicitHeight: banner.implicitHeight + Theme.gapLg + Theme.nudge
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: controller.errorVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  SessionActionBanner {
    id: banner

    controller: root.controller
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Theme.overlayMargin
    anchors.rightMargin: Theme.overlayMargin
  }
}
// qmllint enable uncreatable-type
