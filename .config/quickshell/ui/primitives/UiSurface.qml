import QtQuick
import qs.theme

Rectangle {
  id: root

  enum Tone {
    Panel,
    PanelOverlay,
    Raised,
    Submenu,
    Field,
    FieldAlternative,
    ToggleOff,
    ToggleOn,
    Accent,
    Chip
  }

  property int tone: UiSurface.Tone.Panel
  property bool outlined: false
  property bool pressed: false

  radius: Theme.radiusMd
  border.width: outlined ? 1 : 0
  border.color: Theme.border

  color: {
    if (tone === UiSurface.Tone.PanelOverlay) return Theme.panelOverlay;
    if (tone === UiSurface.Tone.Raised) return Theme.panelRaised;
    if (tone === UiSurface.Tone.Submenu) return Theme.submenu;
    if (tone === UiSurface.Tone.Chip) return Theme.chip;
    if (tone === UiSurface.Tone.Field) return pressed ? Theme.fieldPressed : Theme.field;
    if (tone === UiSurface.Tone.FieldAlternative) return pressed ? Theme.fieldPressed : Theme.fieldAlt;
    if (tone === UiSurface.Tone.ToggleOff) return pressed ? Theme.fieldPressed : Theme.toggleOff;
    if (tone === UiSurface.Tone.ToggleOn) return pressed ? Theme.toggleOnStrong : Theme.toggleOn;
    if (tone === UiSurface.Tone.Accent) return pressed ? Theme.accentStrong : Theme.accent;
    return Theme.panel;
  }
}
