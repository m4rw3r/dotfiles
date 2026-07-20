import QtQuick
import qs.ui.primitives as Ui
import qs.theme

Ui.UiSurface {
  id: root

  default property alias content: popoverColumn.data
  property int horizontalPadding: Theme.insetSm
  property int verticalPadding: Theme.insetSm

  width: implicitWidth
  height: implicitHeight
  implicitWidth: Theme.popoverWidthSm
  implicitHeight: popoverColumn.implicitHeight + verticalPadding * 2
  tone: Ui.UiSurface.Tone.Submenu
  outlined: false
  radius: Theme.radiusMd
  z: 8
  clip: true

  border.width: Theme.stroke
  border.color: Theme.borderSubtle

  Column {
    id: popoverColumn

    width: parent.width - root.horizontalPadding * 2
    x: root.horizontalPadding
    y: root.verticalPadding
    spacing: Theme.nudge
  }
}
