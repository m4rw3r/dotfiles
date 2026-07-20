import QtQuick
import qs.ui.primitives as Ui
import qs.theme

Ui.UiSurface {
  id: root

  property string text: ""
  property string iconName: ""

  implicitWidth: chipRow.implicitWidth + Theme.gapLg
  implicitHeight: Theme.controlSm
  tone: Ui.UiSurface.Tone.Field
  outlined: false
  radius: Theme.radiusMd

  border.width: Theme.stroke
  border.color: Theme.borderSubtle

  Row {
    id: chipRow

    anchors.centerIn: parent
    spacing: root.iconName === "" ? 0 : Theme.gapXs

    Ui.UiIcon {
      visible: root.iconName !== ""
      anchors.verticalCenter: parent.verticalCenter
      name: root.iconName
      strokeColor: Theme.text
    }

    Ui.UiText {
      anchors.verticalCenter: parent.verticalCenter
      text: root.text
      size: Ui.UiText.Size.Small
      tone: Ui.UiText.Tone.Primary
      font.weight: Font.DemiBold
    }
  }
}
