pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.ui.primitives as Ui

Ui.UiSurface {
  id: section

  property string title: ""
  property string description: ""
  default property alias content: body.data

  width: parent ? parent.width : implicitWidth
  implicitWidth: 1
  implicitHeight: container.implicitHeight + Theme.insetLg
  tone: Ui.UiSurface.Tone.PanelOverlay
  outlined: false
  radius: Theme.radiusLg

  border.width: Theme.stroke
  border.color: Theme.border

  Column {
    id: container

    width: parent.width - Theme.insetLg
    anchors.left: parent.left
    anchors.leftMargin: Theme.insetSm
    anchors.top: parent.top
    anchors.topMargin: Theme.insetSm
    spacing: Theme.gapMd

    Column {
      width: parent.width
      spacing: Theme.nudge

      Ui.UiText {
        text: section.title
        size: Ui.UiText.Size.Small
        font.weight: Font.DemiBold
      }

      Ui.UiText {
        width: parent.width
        visible: text !== ""
        text: section.description
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Muted
        wrapMode: Text.WordWrap
      }
    }

    Column {
      id: body

      width: parent.width
      spacing: Theme.gapSm
    }
  }
}
