pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  signal launcherOpening
  signal launcherClosed

  property bool launcherOpen: false
  property string launcherQuery: ""
  property int launcherResultLimit: 240
  property int launcherPage: 0
  property int launcherColumns: 4
  property int launcherRows: 3
  property int launcherPageSize: launcherColumns * launcherRows
  property int launcherSelectedIndex: 0
  property string pendingLauncherQuery: ""
  property int focusedOutputLookupDeadlineMs: 90
  property int pendingOpenRequestId: 0
  property string launcherPresentationOutput: ""
  readonly property var launcherResults: launcherSearch.results
  readonly property var activeScreen: focusedOutput.activeScreen
  readonly property var inputMethod: Qt.inputMethod
  readonly property real inputMethodHeight: inputMethod ? inputMethod.keyboardRectangle.height : 0
  readonly property bool inputMethodVisible: inputMethod ? inputMethod.visible || inputMethod.animating || inputMethodHeight > 0 : false
  readonly property bool hasLauncherResults: launcherResults.length > 0
  readonly property var selectedLauncherEntry: hasLauncherResults ? launcherResults[launcherSelectedIndex] : null
  property var oskCommand: ["wvkbd-mobintl"]
  property int oskFallbackDelayMs: 180
  property int oskFallbackHeight: 320

  function showInputPanel() {
    if (inputMethod)
      inputMethod.show();
  }

  function hideInputPanel() {
    if (inputMethod)
      inputMethod.hide();
  }

  function setActiveScreen(screen) {
    return focusedOutput.ensureActiveScreen(screen);
  }

  function setLauncherPresentationScreen(screen) {
    launcherPresentationOutput = focusedOutput.screenName(screen);
  }

  function finishPendingLauncherOpen(requestId, preferredScreen) {
    if (requestId === 0 || requestId !== pendingOpenRequestId)
      return;

    pendingOpenRequestId = 0;
    const wasOpen = launcherOpen;
    const screen = focusedOutput.ensureActiveScreen(preferredScreen);
    if (!screen) {
      if (wasOpen) {
        if (launcherOpen)
          closeLauncher();
        return;
      }
      pendingLauncherQuery = "";
      launcherQuery = "";
      launcherPage = 0;
      launcherSelectedIndex = 0;
      launcherClosed();
      return;
    }

    launcherPresentationOutput = "";
    launcherQuery = pendingLauncherQuery;
    launcherPage = 0;
    launcherSelectedIndex = 0;
    launcherOpen = true;
  }

  function clampLauncherSelection() {
    if (launcherResults.length === 0) {
      launcherSelectedIndex = 0;
      launcherPage = 0;
      return;
    }

    const maxIndex = launcherResults.length - 1;
    launcherSelectedIndex = Math.max(0, Math.min(launcherSelectedIndex, maxIndex));

    const maxPage = Math.max(0, Math.ceil(launcherResults.length / launcherPageSize) - 1);
    const targetPage = Math.floor(launcherSelectedIndex / launcherPageSize);
    launcherPage = Math.max(0, Math.min(targetPage, maxPage));
  }

  function setLauncherSelection(index) {
    launcherSelectedIndex = index;
    clampLauncherSelection();
  }

  function refreshLauncherResults() {
    launcherSearch.refresh();
  }

  function openLauncher(query) {
    launcherOpening();
    pendingLauncherQuery = query === undefined ? "" : String(query);
    pendingOpenRequestId = focusedOutput.request();
  }

  function closeLauncher() {
    pendingOpenRequestId = 0;
    focusedOutput.cancel();
    launcherOpen = false;
    launcherPresentationOutput = "";
    launcherClosed();
    pendingLauncherQuery = "";
    launcherQuery = "";
    launcherPage = 0;
    launcherSelectedIndex = 0;
    hideInputPanel();
    refreshLauncherResults();
  }

  function toggleLauncher() {
    if (launcherOpen || pendingOpenRequestId !== 0)
      closeLauncher();
    else
      openLauncher("");
  }

  function launchCommand(entry) {
    const entryCommand = [];
    for (let i = 0; i < entry.command.length; i += 1) {
      entryCommand.push(String(entry.command[i]));
    }

    if (entryCommand.length === 0)
      return false;

    const command = ["systemd-run", "--user", "--scope", "--quiet", "--collect"];
    const workingDirectory = String(entry.workingDirectory || "");
    if (workingDirectory !== "")
      command.push(`--working-directory=${workingDirectory}`);

    if (entry.runInTerminal) {
      command.push("alacritty");
      if (workingDirectory !== "")
        command.push("--working-directory", workingDirectory);
      command.push("-e");
    }

    for (let i = 0; i < entryCommand.length; i += 1) {
      command.push(entryCommand[i]);
    }

    Quickshell.execDetached(command);
    return true;
  }

  function launchEntry(entry) {
    if (!entry)
      return;
    if (!launchCommand(entry))
      return;
    launcherSearch.recordLaunch(entry);
    closeLauncher();
  }

  onLauncherQueryChanged: {
    launcherPage = 0;
    launcherSelectedIndex = 0;
  }
  onLauncherResultsChanged: clampLauncherSelection()
  onActiveScreenChanged: {
    if (launcherOpen && activeScreen === null)
      closeLauncher();
  }

  LauncherSearchModel {
    id: launcherSearch

    query: root.launcherQuery
    limit: root.launcherResultLimit
  }

  FocusedOutputResolver {
    id: focusedOutput

    deadlineMs: root.focusedOutputLookupDeadlineMs
    onResolved: function (requestId, screen) {
      root.finishPendingLauncherOpen(requestId, screen);
    }
  }

  IpcHandler {
    target: "launcher"

    readonly property bool presentationLoaded: launcherPresentation.active
    readonly property string presentationOutput: launcherPresentation.active ? root.launcherPresentationOutput : ""

    function toggle(): void {
      root.toggleLauncher();
    }
    function open(): void {
      root.openLauncher("");
    }
    function close(): void {
      root.closeLauncher();
    }
    function search(query: string): void {
      root.openLauncher(query);
    }
  }

  LazyLoader {
    id: launcherPresentation

    active: root.launcherOpen && root.activeScreen !== null

    LauncherWindow {
      controller: root
      targetScreen: root.activeScreen
    }
  }
}
