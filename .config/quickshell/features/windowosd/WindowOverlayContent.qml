pragma ComponentBehavior: Bound

import QtQuick
import qs.icons
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  property string title: ""
  property string appId: ""
  property bool active: false
  property int fadeDurationMs: Theme.motionFast
  property int slideDurationMs: Theme.motionBase
  readonly property real hiddenOffsetY: Theme.nudge
  readonly property bool presentationVisible: active
    || opacity > 0.001
    || Math.abs(offsetY - hiddenOffsetY) > 0.01
  property real offsetY: active ? 0 : hiddenOffsetY

  implicitWidth: card.implicitWidth
  implicitHeight: card.implicitHeight
  opacity: active ? 1 : 0
  visible: presentationVisible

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

  transform: Translate {
    y: root.offsetY
  }

  WindowIdentityCard {
    id: card

    title: root.title
    bgOpacity: 0.9
    verticalPadding: Theme.gapXs
    horizontalPadding: Theme.insetSm
    contentSpacing: Theme.gapSm
    // fontWeight: Font.DemiBold
    fontSize: Ui.UiText.Size.Medium
    iconSource: IconResolver.resolve(root.appId, {
      desktopEntry: root.appId,
      appName: root.appId,
      fallback: "application-x-executable"
    })
  }
}
