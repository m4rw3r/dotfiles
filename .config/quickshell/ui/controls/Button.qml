import QtQuick
import qs.theme
import qs.ui.primitives as Ui

Ui.UiSurface {
  id: root

  enum Variant {
    Secondary,
    Accent
  }

  property string text: ""
  property bool active: false
  property bool compact: false
  property int variant: Button.Variant.Secondary
  signal clicked()

  width: implicitWidth
  implicitWidth: Math.max(compact ? Theme.controlSm * 2 + Theme.gapSm : Theme.controlMd * 2 + Theme.gapSm, label.implicitWidth + Theme.gapLg)
  implicitHeight: compact ? Theme.controlSm : Theme.controlMd
  tone: Ui.UiSurface.Tone.Field
  outlined: false
  radius: Theme.radiusMd
  pressed: touchArea.pressed
  opacity: enabled ? 1 : 0.45
  color: active || variant === Button.Variant.Accent
    ? (touchArea.pressed ? Theme.accentStrong : Theme.accent)
    : (touchArea.pressed ? Theme.fieldPressed : Theme.field)
  border.width: Theme.stroke
  border.color: active || variant === Button.Variant.Accent ? Theme.borderStrong : Theme.borderSubtle

  Ui.UiText {
    id: label
    anchors.centerIn: parent
    text: root.text
    size: Ui.UiText.Size.Small
    tone: root.active || root.variant === Button.Variant.Accent
      ? Ui.UiText.Tone.OnAccent : Ui.UiText.Tone.Primary
    font.weight: Font.DemiBold
  }

  MouseArea {
    id: touchArea
    anchors.fill: parent
    enabled: root.enabled
    onClicked: root.clicked()
  }
}
