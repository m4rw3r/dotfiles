import QtQuick
import qs.theme
import qs.ui.primitives as Ui

Ui.UiSurface {
  id: root

  default property alias content: listColumn.data

  width: parent ? parent.width : implicitWidth
  implicitWidth: 1
  implicitHeight: listColumn.implicitHeight + Theme.gapMd
  tone: Ui.UiSurface.Tone.PanelOverlay
  outlined: false
  radius: Theme.radiusMd

  border.width: Theme.stroke
  border.color: Theme.borderSubtle

  Column {
    id: listColumn

    width: parent.width - Theme.insetLg
    anchors.left: parent.left
    anchors.leftMargin: Theme.insetSm
    anchors.top: parent.top
    anchors.topMargin: Theme.gapXs
    spacing: Theme.nudge
  }
}
