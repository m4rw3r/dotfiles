import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "WindowOverlay"

  property var overlay: null
  required property Component subjectComponent

  function createOverlay(): var {
    overlay = subjectComponent.createObject(testCase, {
      title: "Focused window",
      appId: "example.app",
      fadeDurationMs: 40,
      slideDurationMs: 400
    });
    verify(overlay !== null);
    return overlay;
  }

  function createDefaultOverlay(): var {
    return subjectComponent.createObject(testCase);
  }

  function cleanup(): void {
    if (overlay)
      overlay.destroy();
    overlay = null;
  }

  function test_presentationOutlivesFade(): void {
    const defaults = createDefaultOverlay();
    verify(defaults !== null);
    compare(defaults.fadeDurationMs, 120);
    compare(defaults.slideDurationMs, 170);
    defaults.destroy();

    const lifecycleOverlay = createOverlay();
    lifecycleOverlay.active = true;
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetY", 0, 700);

    lifecycleOverlay.active = false;
    wait(140);
    compare(lifecycleOverlay.opacity, 0);
    verify(lifecycleOverlay.presentationVisible);
    verify(Math.abs(lifecycleOverlay.offsetY - lifecycleOverlay.hiddenOffsetY) > 0.01);
    tryCompare(lifecycleOverlay, "presentationVisible", false, 800);
  }

  function test_reactivationKeepsPresentationMapped(): void {
    const lifecycleOverlay = createOverlay();
    lifecycleOverlay.active = true;
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetY", 0, 700);

    lifecycleOverlay.active = false;
    wait(140);
    verify(lifecycleOverlay.presentationVisible);
    compare(lifecycleOverlay.opacity, 0);

    lifecycleOverlay.active = true;
    verify(lifecycleOverlay.presentationVisible);
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetY", 0, 700);

    lifecycleOverlay.active = false;
    tryCompare(lifecycleOverlay, "presentationVisible", false, 800);
  }
}
