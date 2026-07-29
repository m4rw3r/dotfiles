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
  readonly property real hiddenOffsetY: Theme.gapSm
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

    implicitWidth: cardContent.implicitWidth + Theme.insetMd * 2
    implicitHeight: cardContent.implicitHeight + Theme.insetSm * 2
    tone: Ui.UiSurface.Tone.PanelOverlay
    radius: Theme.radiusLg
    border.width: Theme.stroke
    border.color: Theme.borderStrong

    Row {
      id: cardContent

      anchors.centerIn: parent
      spacing: Theme.gapMd

      Ui.ResolvedIconImage {
        width: 48
        height: 48
        icon: root.appId
        desktopEntry: root.appId
        appName: root.appId
        fallback: "application-x-executable"
      }

      Ui.UiText {
        width: Math.min(implicitWidth, 560)
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        size: Ui.UiText.Size.Large
        font.weight: Font.DemiBold
        maximumLineCount: 1
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
      }
    }
  }
}
