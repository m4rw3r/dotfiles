import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "NiriOverviewController"

  property var controller: null
  required property Component subjectComponent
  required property var socketHarness

  QtObject {
    id: firstScreen
    property string name: "first"
  }
  QtObject {
    id: secondScreen
    property string name: "second"
  }

  function windowRecord(id: int, title: string, appId: string, focused: bool): var {
    return { id, title, app_id: appId, is_focused: focused };
  }

  function createController(focusedToplevel: var): var {
    controller = subjectComponent.createObject(testCase, {
      focusedToplevel,
      availableScreens: [firstScreen, secondScreen]
    });
    verify(controller !== null);
    return controller;
  }

  function createSocketController(): var {
    controller = subjectComponent.createObject(testCase, {
      focusedToplevel: null,
      availableScreens: [firstScreen, secondScreen],
      socketEnabled: true,
      socketPath: socketHarness.path,
      reconnectDelayMs: 20,
      reconnectMaxDelayMs: 80
    });
    verify(controller !== null);
    return controller;
  }

  function cleanup(): void {
    if (controller)
      controller.destroy();
    controller = null;
    socketHarness.reset();
  }

  function test_replicationAndOverviewVisibility(): void {
    const subject = createController({ screens: [firstScreen] });
    const first = windowRecord(1, "Browser", "firefox", false);
    const second = windowRecord(2, "Editor", "editor.app", true);

    subject.handleEvent({ WindowsChanged: { windows: [first, second] } });
    compare(subject.focusedWindow, second);
    compare(subject.focusedWindowId, "2");
    compare(subject.title, "Editor");
    compare(subject.appId, "editor.app");
    verify(!subject.showing);

    subject.handleEvent({ OverviewOpenedOrClosed: { is_open: true } });
    verify(subject.overviewOpen);
    verify(subject.showing);
    subject.handleEvent({ OverviewOpenedOrClosed: { is_open: false } });
    verify(!subject.showing);
  }

  function test_incrementalUpdatesReassignMap(): void {
    const subject = createController({ screens: [firstScreen] });
    subject.handleEvent({ WindowsChanged: { windows: [windowRecord(1, "One", "one.app", true)] } });
    const previousWindows = subject.windowsById;

    const updated = windowRecord(1, "One updated", "one.app", true);
    subject.handleEvent({ WindowOpenedOrChanged: { window: updated } });
    verify(subject.windowsById !== previousWindows);
    compare(subject.focusedWindow, updated);
    compare(subject.title, "One updated");

    const secondPreviousWindows = subject.windowsById;
    const second = windowRecord(2, "Two", "two.app", false);
    subject.handleEvent({ WindowOpenedOrChanged: { window: second } });
    verify(subject.windowsById !== secondPreviousWindows);
    compare(subject.windowsById["2"], second);
  }

  function test_focusChangesAndFocusedCloseClearContent(): void {
    const subject = createController({ screens: [firstScreen] });
    subject.handleEvent({ WindowsChanged: { windows: [
      windowRecord(1, "One", "one.app", true),
      windowRecord(2, "Two", "two.app", false)
    ] } });
    subject.handleEvent({ OverviewOpenedOrClosed: { is_open: true } });

    subject.handleEvent({ WindowFocusChanged: { id: 2 } });
    compare(subject.focusedWindowId, "2");
    compare(subject.title, "Two");
    const previousWindows = subject.windowsById;
    subject.handleEvent({ WindowClosed: { id: 2 } });
    verify(subject.windowsById !== previousWindows);
    compare(subject.focusedWindow, null);
    verify(!subject.showing);

    subject.handleEvent({ WorkspaceActiveWindowChanged: { workspace_id: 10, active_window_id: null } });
    compare(subject.focusedWindowId, null);
  }

  function test_overviewWorkspaceSelectionAndOutput(): void {
    const subject = createController(null);
    subject.handleEvent({ WorkspacesChanged: { workspaces: [
      { id: 10, output: "second", is_focused: true, active_window_id: 1 },
      { id: 20, output: "first", is_focused: false, active_window_id: 2 }
    ] } });
    subject.handleEvent({ WindowsChanged: { windows: [
      windowRecord(1, "One", "one.app", false),
      windowRecord(2, "Two", "two.app", false)
    ] } });
    subject.handleEvent({ OverviewOpenedOrClosed: { is_open: true } });

    compare(subject.focusedWindowId, "1");
    compare(subject.title, "One");
    compare(subject.targetScreen, secondScreen);
    verify(subject.showing);

    subject.handleEvent({ WindowOpenedOrChanged: { window: windowRecord(1, "One updated", "one.app", false) } });
    compare(subject.focusedWindowId, "1");
    compare(subject.title, "One updated");
    verify(subject.showing);

    subject.handleEvent({ WorkspaceActiveWindowChanged: { workspace_id: 10, active_window_id: 2 } });
    compare(subject.focusedWindowId, "2");
    compare(subject.title, "Two");

    subject.handleEvent({ WorkspaceActivated: { id: 20, focused: true } });
    compare(subject.focusedWorkspaceId, "20");
    compare(subject.targetScreen, firstScreen);
    compare(subject.focusedWindowId, "2");
  }

  function test_replacementDropsClosedRecords(): void {
    const subject = createController({ screens: [firstScreen] });
    subject.handleEvent({ WindowsChanged: { windows: [
      windowRecord(1, "One", "one.app", true),
      windowRecord(2, "Two", "two.app", false)
    ] } });
    const previousWindows = subject.windowsById;

    subject.handleEvent({ WindowsChanged: { windows: [windowRecord(2, "Two", "two.app", true)] } });
    verify(subject.windowsById !== previousWindows);
    verify(subject.windowsById["1"] === undefined);
    compare(subject.focusedWindowId, "2");
  }

  function test_unknownMalformedAndResetAreSafe(): void {
    const subject = createController({ screens: [firstScreen] });
    subject.handleLine(JSON.stringify({ WindowsChanged: { windows: [windowRecord(1, "One", "one.app", true)] } }));
    subject.handleLine(JSON.stringify({ OverviewOpenedOrClosed: { is_open: true } }));
    const previousWindows = subject.windowsById;

    subject.handleEvent({ KeyboardLayoutsChanged: { keyboard_layouts: {} } });
    subject.handleLine("not json");
    compare(subject.windowsById, previousWindows);
    verify(subject.showing);

    subject.resetState();
    verify(!subject.overviewOpen);
    compare(subject.focusedWindow, null);
    compare(Object.keys(subject.windowsById).length, 0);
    compare(Object.keys(subject.activeWindowByWorkspace).length, 0);
  }

  function test_fallbacksIconAndTargetScreen(): void {
    const subject = createController({ screens: [secondScreen, firstScreen] });
    compare(subject.targetScreen, secondScreen);
    subject.handleEvent({ WindowsChanged: { windows: [windowRecord(1, " ", "missing.example.application", true)] } });
    compare(subject.title, "missing.example.application");
    verify(subject.iconSource !== "");

    subject.handleEvent({ WindowOpenedOrChanged: { window: windowRecord(1, "", "", true) } });
    compare(subject.title, "Untitled window");
    verify(subject.iconSource !== "");

    subject.handleEvent({ WindowOpenedOrChanged: { window: windowRecord(1, "Terminal", "Alacritty", true) } });
    verify(subject.iconSource.indexOf("/usr/share/pixmaps/Alacritty.svg") < 0);

    subject.focusedToplevel = { screens: [firstScreen] };
    compare(subject.targetScreen, firstScreen);
  }

  function test_socketRetriesWithBackoffAndRecovers(): void {
    socketHarness.reset();
    const subject = createSocketController();

    tryCompare(subject, "reconnectAttempt", 2, 1000);
    compare(subject.reconnectDelayForAttempt(0), 20);
    compare(subject.reconnectDelayForAttempt(1), 40);
    compare(subject.reconnectDelayForAttempt(2), 80);
    compare(subject.reconnectDelayForAttempt(8), 80);
    const firstCappedGeneration = subject.socketGeneration;
    tryVerify(() => subject.socketGeneration >= firstCappedGeneration + 2, 1000);
    compare(subject.reconnectAttempt, 2);

    subject.socketEnabled = false;
    compare(subject.eventSocket, null);
    compare(subject.reconnectAttempt, 0);
    const disabledGeneration = subject.socketGeneration;
    wait(120);
    compare(subject.socketGeneration, disabledGeneration);

    subject.socketEnabled = true;
    tryVerify(() => subject.socketGeneration > disabledGeneration, 1000);

    socketHarness.start();
    tryCompare(subject, "socketConnected", true, 1000);
    tryCompare(socketHarness, "requestCount", 1, 1000);
    compare(socketHarness.request, "\"EventStream\"");
    compare(subject.reconnectAttempt, 0);

    verify(socketHarness.sendLine(JSON.stringify({ WindowsChanged: { windows: [
      windowRecord(1, "Recovered", "recovered.app", true)
    ] } })));
    verify(socketHarness.sendLine(JSON.stringify({ OverviewOpenedOrClosed: { is_open: true } })));
    tryCompare(subject, "title", "Recovered", 1000);
    tryCompare(subject, "showing", true, 1000);

    subject.socketPath = `${socketHarness.path}.missing`;
    tryCompare(subject, "socketConnected", false, 1000);
    tryCompare(subject, "overviewOpen", false, 1000);
    subject.socketPath = socketHarness.path;
    tryCompare(subject, "socketConnected", true, 1000);
    tryCompare(socketHarness, "requestCount", 2, 1000);

    socketHarness.stop();
    tryCompare(subject, "socketConnected", false, 1000);
    tryCompare(subject, "overviewOpen", false, 1000);
    compare(subject.focusedWindow, null);

    socketHarness.start();
    tryCompare(subject, "socketConnected", true, 1000);
    tryCompare(socketHarness, "requestCount", 3, 1000);
    compare(subject.reconnectAttempt, 0);
  }
}
