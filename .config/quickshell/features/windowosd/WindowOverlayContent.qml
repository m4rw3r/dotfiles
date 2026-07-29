pragma ComponentBehavior: Bound

import QtQuick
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

  Ui.UiSurface {
    id: card

    implicitWidth: cardContent.implicitWidth + Theme.insetSm * 2
    implicitHeight: cardContent.implicitHeight + Theme.gapXs * 2
    color: Qt.rgba(Theme.panelOverlay.r, Theme.panelOverlay.g, Theme.panelOverlay.b, 0.9)
    radius: Theme.radiusMd
    border.width: Theme.stroke
    border.color: Theme.borderSubtle

    Row {
      id: cardContent

      anchors.centerIn: parent
      spacing: Theme.gapSm

      Ui.ResolvedIconImage {
        width: Theme.controlSm
        height: Theme.controlSm
        icon: root.appId
        desktopEntry: root.appId
        appName: root.appId
        fallback: "application-x-executable"
      }

      Ui.UiText {
        width: Math.min(implicitWidth, 440)
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        size: Ui.UiText.Size.Medium
        font.weight: Font.DemiBold
        maximumLineCount: 1
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
      }
    }
  }
}
