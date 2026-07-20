pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  signal launcherOpening()
  signal launcherClosed()

  property bool launcherOpen: false
  property string launcherQuery: ""
  property int launcherResultLimit: 240
  property int launcherColumns: 4
  property int launcherRows: 3
  property string pendingLauncherQuery: ""
  property int focusedOutputLookupDeadlineMs: 90
  property int pendingOpenRequestId: 0
  property string launcherPresentationOutput: ""
  readonly property var launcherResults: launcherSearch.results
  readonly property bool hasLauncherResults: paging.hasResults
  readonly property var selectedLauncherEntry: paging.selectedEntry
  readonly property int launcherPage: paging.page
  readonly property int launcherPageSize: paging.pageSize
  readonly property int launcherSelectedIndex: paging.selectedIndex
  readonly property LauncherPagingController pagingController: paging
  readonly property ShellScreen activeScreen: focusedOutput.activeScreen
  readonly property var inputMethod: Qt.inputMethod
  readonly property real inputMethodHeight: inputMethod ? inputMethod.keyboardRectangle.height : 0
  readonly property bool inputMethodVisible: inputMethod ? inputMethod.visible || inputMethod.animating || inputMethodHeight > 0 : false
  property var oskCommand: ["wvkbd-mobintl"]
  property int oskFallbackDelayMs: 180
  property int oskFallbackHeight: 320

  function showInputPanel(): void {
    if (inputMethod)
      inputMethod.show();
  }

  function hideInputPanel(): void {
    if (inputMethod)
      inputMethod.hide();
  }

  function setActiveScreen(screen: ShellScreen): ShellScreen {
    return focusedOutput.ensureActiveScreen(screen);
  }

  function setLauncherPresentationScreen(screen: ShellScreen): void {
    launcherPresentationOutput = focusedOutput.screenName(screen);
  }

  function finishPendingLauncherOpen(requestId: int, preferredScreen: ShellScreen): void {
    if (requestId === 0 || requestId !== pendingOpenRequestId)
      return;

    pendingOpenRequestId = 0;
    const wasOpen = launcherOpen;
    const screen = focusedOutput.ensureActiveScreen(preferredScreen);
    if (!screen) {
      if (wasOpen && launcherOpen)
        closeLauncher();
      else {
        pendingLauncherQuery = "";
        launcherQuery = "";
        paging.reset();
        launcherClosed();
      }
      return;
    }

    launcherPresentationOutput = "";
    launcherQuery = pendingLauncherQuery;
    paging.reset();
    launcherOpen = true;
  }

  function setLauncherSelection(index: int): void {
    paging.select(index);
  }

  function openLauncher(query: string): void {
    launcherOpening();
    pendingLauncherQuery = query === undefined ? "" : String(query);
    pendingOpenRequestId = focusedOutput.request();
  }

  function closeLauncher(): void {
    if (!launcherOpen && pendingOpenRequestId === 0)
      return;

    pendingOpenRequestId = 0;
    focusedOutput.cancel();
    launcherOpen = false;
    launcherPresentationOutput = "";
    launcherClosed();
    pendingLauncherQuery = "";
    launcherQuery = "";
    paging.reset();
    hideInputPanel();
  }

  function toggleLauncher(): void {
    if (launcherOpen || pendingOpenRequestId !== 0)
      closeLauncher();
    else
      openLauncher("");
  }

  function launchCommand(entry: var): bool {
    const entryCommand = [];
    for (let index = 0; index < entry.command.length; index += 1)
      entryCommand.push(String(entry.command[index]));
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
    for (let index = 0; index < entryCommand.length; index += 1)
      command.push(entryCommand[index]);

    Quickshell.execDetached(command);
    return true;
  }

  function launchEntry(entry: var): void {
    if (!entry || !launchCommand(entry))
      return;
    launcherSearch.recordLaunch(entry);
    closeLauncher();
  }

  onLauncherQueryChanged: paging.reset()
  onActiveScreenChanged: {
    if (launcherOpen && activeScreen === null)
      closeLauncher();
  }

  LauncherSearchModel {
    id: launcherSearch

    query: root.launcherQuery
    limit: root.launcherResultLimit
  }

  LauncherPagingController {
    id: paging

    results: root.launcherResults
    columns: root.launcherColumns
    rows: root.launcherRows
  }

  FocusedOutputResolver {
    id: focusedOutput

    deadlineMs: root.focusedOutputLookupDeadlineMs
    onResolved: (requestId, screen) => root.finishPendingLauncherOpen(requestId, screen)
  }

  IpcHandler {
    target: "launcher"

    readonly property bool presentationLoaded: launcherPresentation.active
    readonly property string presentationOutput: launcherPresentation.active ? root.launcherPresentationOutput : ""

    function toggle(): void { root.toggleLauncher(); }
    function open(): void { root.openLauncher(""); }
    function close(): void { root.closeLauncher(); }
    function search(query: string): void { root.openLauncher(query); }
  }

  LazyLoader {
    id: launcherPresentation

    active: root.launcherOpen && root.activeScreen !== null

    LauncherWindow {
      // qmllint disable incompatible-type
      controller: root
      // qmllint enable incompatible-type
      targetScreen: root.activeScreen
    }
  }
}
