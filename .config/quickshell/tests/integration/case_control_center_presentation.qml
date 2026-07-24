import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "ControlCenterPresentation"

  property var presentation: null
  required property Component subjectComponent

  function createPresentation(properties) {
    presentation = subjectComponent.createObject(testCase, properties || {});
    verify(presentation !== null);
    return presentation;
  }

  function cleanup() {
    if (presentation)
      presentation.destroy();
    presentation = null;
  }

  function test_closeBeforeDeferredEntrance() {
    const lifecyclePresentation = createPresentation({
      active: true,
      hiddenOffsetY: -48,
      fadeDurationMs: 40,
      slideDurationMs: 80
    });

    lifecyclePresentation.active = false;
    compare(lifecyclePresentation.enabled, false);
    wait(20);
    compare(lifecyclePresentation.presented, false);
    compare(lifecyclePresentation.presentationVisible, false);
  }

  function test_exitAndReactivationLifecycle() {
    const lifecyclePresentation = createPresentation({
      active: false,
      hiddenOffsetY: -48,
      fadeDurationMs: 40,
      slideDurationMs: 400
    });

    lifecyclePresentation.active = true;
    tryCompare(lifecyclePresentation, "settled", true, 700);

    lifecyclePresentation.active = false;
    compare(lifecyclePresentation.enabled, false);
    wait(140);
    compare(lifecyclePresentation.opacity, 0);
    verify(lifecyclePresentation.presentationVisible);

    lifecyclePresentation.active = true;
    compare(lifecyclePresentation.enabled, true);
    verify(lifecyclePresentation.presentationVisible);
    tryCompare(lifecyclePresentation, "settled", true, 700);

    lifecyclePresentation.active = false;
    tryCompare(lifecyclePresentation, "presentationVisible", false, 800);
  }
}
