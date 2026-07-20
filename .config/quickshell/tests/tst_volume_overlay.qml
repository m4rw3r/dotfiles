import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "VolumeOverlay"

  property var overlay: null
  property var overlayComponent: null

  function init() {
    overlayComponent = Qt.createComponent(Qt.resolvedUrl("../features/volume/VolumeOverlayContent.qml"), Component.PreferSynchronous);
    if (overlayComponent.status !== Component.Ready)
      skip(`Quickshell QML plugins are unavailable to qmltestrunner: ${overlayComponent.errorString()}`);
  }

  function createOverlay() {
    overlay = overlayComponent.createObject(testCase, {
      fadeDurationMs: 40,
      slideDurationMs: 400
    });
    verify(overlay !== null);
    return overlay;
  }

  function cleanup() {
    if (overlay)
      overlay.destroy();
    overlay = null;
    overlayComponent = null;
  }

  function test_presentationOutlivesFade() {
    const defaults = overlayComponent.createObject(testCase);
    verify(defaults !== null);
    compare(defaults.fadeDurationMs, 120);
    compare(defaults.slideDurationMs, 170);
    defaults.destroy();

    const lifecycleOverlay = createOverlay();
    lifecycleOverlay.active = true;
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetX", 0, 700);

    lifecycleOverlay.active = false;
    wait(140);
    compare(lifecycleOverlay.opacity, 0);
    verify(lifecycleOverlay.presentationVisible);
    verify(Math.abs(lifecycleOverlay.offsetX - lifecycleOverlay.hiddenOffsetX) > 0.01);
    tryCompare(lifecycleOverlay, "presentationVisible", false, 800);
  }

  function test_reactivationKeepsPresentationMapped() {
    const lifecycleOverlay = createOverlay();
    lifecycleOverlay.active = true;
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetX", 0, 700);

    lifecycleOverlay.active = false;
    wait(140);
    verify(lifecycleOverlay.presentationVisible);
    compare(lifecycleOverlay.opacity, 0);

    lifecycleOverlay.active = true;
    verify(lifecycleOverlay.presentationVisible);
    tryCompare(lifecycleOverlay, "opacity", 1, 700);
    tryCompare(lifecycleOverlay, "offsetX", 0, 700);

    lifecycleOverlay.active = false;
    tryCompare(lifecycleOverlay, "presentationVisible", false, 800);
  }
}
