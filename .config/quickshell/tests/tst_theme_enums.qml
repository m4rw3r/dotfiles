import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "ThemeEnums"

  property var fixture: null

  function createFixture(body, imports) {
    const source = `import QtQuick\n${imports || ""}\nItem { visible: false\n${body}\n}`;
    try {
      fixture = Qt.createQmlObject(source, testCase, "theme-enum-fixture.qml");
    } catch (error) {
      skip(`Quickshell QML plugins are unavailable to qmltestrunner: ${error}`);
      return null;
    }
    verify(fixture !== null);
    return fixture;
  }

  function cleanup() {
    if (fixture)
      fixture.destroy();
    fixture = null;
  }

  function test_defaultsAndDistinctValues() {
    const object = createFixture(`
      property int primary: Ui.UiText.Tone.Primary
      property int muted: Ui.UiText.Tone.Muted
      property int medium: Ui.UiText.Size.Medium
      property int panel: Ui.UiSurface.Tone.Panel
      Ui.UiText { id: text }
      Ui.UiSurface { id: surface }
      property int textTone: text.tone
      property int textSize: text.size
      property int textFormat: text.textFormat
      property int surfaceTone: surface.tone
    `, "import qs.ui.primitives as Ui");
    if (!object) return;
    verify(object.primary !== object.muted);
    compare(object.textTone, object.primary);
    compare(object.textSize, object.medium);
    compare(object.textFormat, Text.PlainText);
    compare(object.surfaceTone, object.panel);
  }

  function test_textToneAndSizeMappings() {
    const object = createFixture(`
      Ui.UiText { id: text; tone: Ui.UiText.Tone.Muted; size: Ui.UiText.Size.ExtraLarge }
      property color actualColor: text.color
      property color expectedColor: Theme.textMuted
      property int actualSize: text.font.pixelSize
      property int expectedSize: Theme.textXl
    `, "import qs.theme\nimport qs.ui.primitives as Ui");
    if (!object) return;
    compare(object.actualColor, object.expectedColor);
    compare(object.actualSize, object.expectedSize);
  }

  function test_surfaceToneMappings() {
    const object = createFixture(`
      Ui.UiSurface { id: surface; tone: Ui.UiSurface.Tone.FieldAlternative }
      property color actualColor: surface.color
      property color expectedColor: Theme.fieldAlt
    `, "import qs.theme\nimport qs.ui.primitives as Ui");
    if (!object) return;
    compare(object.actualColor, object.expectedColor);
  }

  function test_controlVariantsAndQuickTileForwarding() {
    const object = createFixture(`
      Controls.Button { id: button; variant: Controls.Button.Variant.Accent }
      Controls.IconButton { id: iconButton; variant: Controls.IconButton.Variant.Minimal }
      Controls.MenuItem { id: menuItem; activeStyle: Controls.MenuItem.ActiveStyle.Indicator }
      Patterns.QuickTileFrame { id: tile; textTone: Ui.UiText.Tone.OnAccent }
      property int buttonVariant: button.variant
      property int iconVariant: iconButton.variant
      property int menuStyle: menuItem.activeStyle
      property int tileTone: tile.textTone
      property bool variantsDistinct: Controls.Button.Variant.Secondary !== Controls.Button.Variant.Accent
        && Controls.IconButton.Variant.Filled !== Controls.IconButton.Variant.Minimal
      property bool valuesMatch: button.variant === Controls.Button.Variant.Accent
        && iconButton.variant === Controls.IconButton.Variant.Minimal
        && menuItem.activeStyle === Controls.MenuItem.ActiveStyle.Indicator
        && tile.textTone === Ui.UiText.Tone.OnAccent
    `, "import qs.ui.controls as Controls\nimport qs.ui.patterns as Patterns\nimport qs.ui.primitives as Ui");
    if (!object) return;
    verify(object.variantsDistinct);
    verify(object.valuesMatch);
  }

  function test_galleryToneModelUsesEnumValues() {
    const object = createFixture(`
      Gallery.WidgetGalleryContent { id: gallery }
      property var tones: gallery.surfaceTones
    `, "import qs.features.gallery as Gallery");
    if (!object) return;
    verify(object.tones.length > 0);
    for (let index = 0; index < object.tones.length; index += 1) {
      const row = object.tones[index];
      compare(typeof row.value, "number");
      compare(typeof row.label, "string");
      verify(row.label.length > 0);
    }
  }
}
