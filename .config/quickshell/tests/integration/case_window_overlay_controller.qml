import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "WindowOverlayController"

  property var controller: null
  required property Component subjectComponent

  QtObject { id: firstScreen }
  QtObject { id: secondScreen }

  function toplevel(title: string, appId: string, screens: var): var {
    return { title, appId, screens };
  }

  function createController(initialToplevel: var, hideDelayMs: int): var {
    controller = subjectComponent.createObject(testCase, {
      focusedToplevel: initialToplevel,
      hideDelayMs
    });
    verify(controller !== null);
    return controller;
  }

  function cleanup(): void {
    if (controller)
      controller.destroy();
    controller = null;
  }

  function test_initialFocusIsSnapshottedWithoutReveal(): void {
    const initial = toplevel("Initial title", "initial.app", [firstScreen]);
    const subject = createController(initial, 50);

    verify(subject.initialized);
    compare(subject.title, "Initial title");
    compare(subject.appId, "initial.app");
    compare(subject.targetScreen, firstScreen);
    verify(!subject.active);
    wait(70);
    verify(!subject.active);
  }

  function test_laterFocusRevealsSnapshotOnFirstScreen(): void {
    const subject = createController(null, 60);
    subject.focusedToplevel = toplevel("Editor", "editor.app", [secondScreen, firstScreen]);

    compare(subject.title, "Editor");
    compare(subject.appId, "editor.app");
    compare(subject.targetScreen, secondScreen);
    verify(subject.active);
    tryCompare(subject, "active", false, 250);
  }

  function test_rapidFocusReplacementRestartsTimer(): void {
    const subject = createController(null, 120);
    subject.focusedToplevel = toplevel("First", "first.app", [firstScreen]);
    wait(70);
    subject.focusedToplevel = toplevel("Second", "second.app", [secondScreen]);
    wait(70);

    verify(subject.active);
    compare(subject.title, "Second");
    compare(subject.appId, "second.app");
    compare(subject.targetScreen, secondScreen);
    tryCompare(subject, "active", false, 250);
  }

  function test_blockerAndNullTransitionsDoNotRevealStaleState(): void {
    const subject = createController(null, 60);
    subject.focusedToplevel = toplevel("Visible", "visible.app", [firstScreen]);
    verify(subject.active);

    subject.overlayBlocked = true;
    verify(!subject.active);
    subject.focusedToplevel = toplevel("Blocked", "blocked.app", [secondScreen]);
    compare(subject.title, "Blocked");
    compare(subject.targetScreen, secondScreen);
    verify(!subject.active);

    subject.focusedToplevel = null;
    compare(subject.title, "Blocked");
    compare(subject.appId, "blocked.app");
    compare(subject.targetScreen, secondScreen);
    subject.overlayBlocked = false;
    wait(80);
    verify(!subject.active);

    subject.focusedToplevel = toplevel("Fresh", "fresh.app", [firstScreen]);
    verify(subject.active);
  }

  function test_blankFallbacksAndSnapshotBounds(): void {
    const subject = createController(null, 200);
    subject.focusedToplevel = toplevel("   ", " fallback.app ", [firstScreen]);
    compare(subject.title, "fallback.app");
    compare(subject.appId, "fallback.app");

    subject.focusedToplevel = toplevel("", "", [secondScreen]);
    compare(subject.title, "Untitled window");
    compare(subject.appId, "");

    subject.focusedToplevel = toplevel("t".repeat(1100), "a".repeat(300), [firstScreen]);
    compare(subject.title.length, 1024);
    compare(subject.appId.length, 256);
  }
}
