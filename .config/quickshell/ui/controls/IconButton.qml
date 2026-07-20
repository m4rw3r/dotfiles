import QtQuick
import qs.theme
import qs.ui.primitives as Ui

Ui.UiSurface {
  id: root

  enum Variant {
    Filled,
    Minimal
  }

  property string iconName: "chevron-right"
  property bool active: false
  property bool circular: false
  property bool interactive: true
  property int variant: IconButton.Variant.Filled
  property int iconSize: Theme.iconGlyphSm
  property int pressAndHoldInterval: 700
  property color iconColor: {
    if (!enabled)
      return Theme.textSubtle;
    if (variant === IconButton.Variant.Minimal)
      return active ? Theme.text : Theme.textMuted;
    return active ? Theme.textOnAccent : Theme.iconSecondary;
  }
  property bool holdTriggered: false
  signal clicked()
  signal pressAndHold()

  width: implicitWidth
  implicitWidth: variant === IconButton.Variant.Minimal ? Theme.iconGlyphMd : (circular ? Theme.controlSm : Theme.controlMd)
  implicitHeight: variant === IconButton.Variant.Minimal ? Theme.iconGlyphMd : (circular ? Theme.controlSm : Theme.controlMd)
  tone: Ui.UiSurface.Tone.Field
  outlined: false
  radius: variant === IconButton.Variant.Minimal ? 0 : (circular ? width / 2 : Theme.radiusMd)
  pressed: interactive && touchArea.pressed
  opacity: enabled ? 1 : 0.45
  color: {
    if (variant === IconButton.Variant.Minimal)
      return "transparent";
    if (active)
      return Theme.toggleOn;
    return touchArea.pressed ? Theme.fieldPressed : Theme.field;
  }
  border.width: variant === IconButton.Variant.Minimal ? 0 : Theme.stroke
  border.color: active ? Theme.borderStrong : Theme.borderSubtle

  Ui.UiIcon {
    anchors.centerIn: parent
    width: root.iconSize
    height: root.iconSize
    name: root.iconName
    strokeColor: root.iconColor
  }

  MouseArea {
    id: touchArea
    anchors.fill: parent
    enabled: root.enabled && root.interactive
    pressAndHoldInterval: root.pressAndHoldInterval
    onPressed: root.holdTriggered = false
    onPressAndHold: {
      root.holdTriggered = true;
      root.pressAndHold();
    }
    onClicked: {
      if (root.holdTriggered) {
        root.holdTriggered = false;
        return;
      }
      root.clicked();
    }
  }
}
