pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

Item {
  id: root

  required property bool active
  property real hiddenOffsetY: 0
  property int fadeDurationMs: Theme.motionFast
  property int slideDurationMs: Theme.motionBase
  readonly property bool presentationVisible: active
    || opacity > 0.001
    || Math.abs(offsetY - hiddenOffsetY) > 0.01
  readonly property bool settled: active
    && opacity >= 0.999
    && Math.abs(offsetY) <= 0.01
  property bool componentReady: false
  property bool presented: false
  property real offsetY: presented ? 0 : hiddenOffsetY

  enabled: active
  opacity: presented ? 1 : 0
  transform: Translate { y: root.offsetY }

  Behavior on opacity {
    NumberAnimation {
      duration: root.fadeDurationMs
      easing.type: Easing.OutCubic
    }
  }

  Behavior on offsetY {
    NumberAnimation {
      duration: root.slideDurationMs
      easing.type: Easing.OutCubic
    }
  }

  Component.onCompleted: {
    componentReady = true;
    if (active)
      Qt.callLater(function () { root.presented = root.active; });
  }
  onActiveChanged: {
    if (componentReady)
      presented = active;
  }
}
