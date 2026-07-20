pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

// qmllint disable uncreatable-type
PanelWindow {
  id: root

  required property NotificationCenter notificationCenter
  required property bool blocked
  required property real topInset
  readonly property bool mapped: visible
  readonly property real contentHeight: stack.implicitHeight

  visible: notificationCenter.toastUids.length > 0 && !blocked
  anchors {
    top: true
    right: true
  }
  implicitWidth: stack.implicitWidth + Theme.overlayMargin * 2
  implicitHeight: stack.implicitHeight + Theme.overlayMargin * 2 + topInset
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region { item: stack }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  NotificationToastStack {
    id: stack

    notificationCenter: root.notificationCenter
    suspended: !root.visible
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: Theme.overlayMargin + root.topInset
    anchors.rightMargin: Theme.overlayMargin
  }
}
// qmllint enable uncreatable-type
