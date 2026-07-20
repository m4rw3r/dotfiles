import QtQuick
import qs.theme

Text {
  id: root

  enum Tone {
    Primary,
    Muted,
    Subtle,
    Accent,
    OnAccent
  }

  enum Size {
    ExtraSmall,
    Small,
    Medium,
    Large,
    ExtraLarge
  }

  property int tone: UiText.Tone.Primary
  property int size: UiText.Size.Medium

  textFormat: Text.PlainText
  color: {
    if (tone === UiText.Tone.Muted) return Theme.textMuted;
    if (tone === UiText.Tone.Subtle) return Theme.textSubtle;
    if (tone === UiText.Tone.Accent) return Theme.accentStrong;
    if (tone === UiText.Tone.OnAccent) return Theme.textOnAccent;
    return Theme.text;
  }

  font.family: Theme.fontFamily
  font.pixelSize: {
    if (size === UiText.Size.ExtraSmall) return Theme.textXs;
    if (size === UiText.Size.Small) return Theme.textSm;
    if (size === UiText.Size.Large) return Theme.textLg;
    if (size === UiText.Size.ExtraLarge) return Theme.textXl;
    return Theme.textMd;
  }
}
