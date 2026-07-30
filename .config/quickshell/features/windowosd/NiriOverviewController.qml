pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.icons

Item {
  id: root

  property bool socketEnabled: true
  property string socketPath: String(Quickshell.env("NIRI_SOCKET") || "")
  property int reconnectDelayMs: 1000
  property int reconnectMaxDelayMs: 30000
  property int reconnectAttempt: 0
  property int socketGeneration: 0
  property bool socketLifecycleReady: false
  property var focusedToplevel: ToplevelManager.activeToplevel
  property var availableScreens: Quickshell.screens
  property bool overviewOpen: false
  property var windowsById: ({})
  property var focusedWindowId: null
  property var activeWindowByWorkspace: ({})
  property var outputByWorkspace: ({})
  property var focusedWorkspaceId: null
  readonly property var focusedWindow: {
    const key = windowKey(focusedWindowId);
    return key === "" ? null : (windowsById[key] || null);
  }
  readonly property string appId: boundedText(focusedWindow ? focusedWindow.app_id : "", 256)
  readonly property string title: {
    const windowTitle = boundedText(focusedWindow ? focusedWindow.title : "", 1024);
    return windowTitle || appId || "Untitled window";
  }
  readonly property string iconSource: focusedWindow ? resolveIconSource(appId) : ""
  readonly property string focusedOutputName: {
    const workspaceKey = windowKey(focusedWorkspaceId);
    return workspaceKey === "" ? "" : String(outputByWorkspace[workspaceKey] || "");
  }
  readonly property var targetScreen: {
    const screens = availableScreens || [];
    for (let index = 0; index < screens.length; index += 1) {
      if (focusedOutputName !== "" && screens[index].name === focusedOutputName)
        return screens[index];
    }
    const toplevel = focusedToplevel;
    const toplevelScreens = toplevel && toplevel.screens ? toplevel.screens : [];
    return toplevelScreens.length > 0 ? toplevelScreens[0] : (screens.length > 0 ? screens[0] : null);
  }
  readonly property bool showing: overviewOpen && focusedWindow !== null
  readonly property var eventSocket: eventSocketLoader.item
  readonly property bool socketConnected: eventSocket ? eventSocket.connected : false

  function boundedText(value: var, limit: int): string {
    if (value === undefined || value === null)
      return "";
    return String(value).trim().slice(0, limit);
  }

  function windowKey(id: var): string {
    return id === undefined || id === null ? "" : String(id);
  }

  function resolveIconSource(applicationId: string): string {
    const aliasSource = IconResolver.resolveAliasOnly(applicationId, applicationId, applicationId);
    if (aliasSource !== "")
      return aliasSource;

    const desktopEntry = applicationId === "" ? null : DesktopEntries.heuristicLookup(applicationId);
    const iconName = desktopEntry && desktopEntry.icon ? String(desktopEntry.icon) : "";
    const desktopIcon = iconName === "" ? "" : String(Quickshell.iconPath(iconName, true) || "");
    return desktopIcon || IconResolver.resolve("", { fallback: "application-x-executable" });
  }

  function replaceWindows(windows: var): void {
    const nextWindows = {};
    let nextFocusedId = null;

    for (let index = 0; index < windows.length; index += 1) {
      const window = windows[index];
      const key = windowKey(window ? window.id : null);
      if (key === "")
        continue;
      nextWindows[key] = window;
      if (window.is_focused)
        nextFocusedId = key;
    }

    windowsById = nextWindows;
    const workspaceKey = windowKey(focusedWorkspaceId);
    const activeWindowKey = workspaceKey === "" ? "" : windowKey(activeWindowByWorkspace[workspaceKey]);
    focusedWindowId = nextFocusedId || activeWindowKey || null;
  }

  function replaceWorkspaces(workspaces: var): void {
    const nextActiveWindows = {};
    const nextOutputs = {};
    let nextFocusedWorkspaceId = null;

    for (let index = 0; index < workspaces.length; index += 1) {
      const workspace = workspaces[index];
      const key = windowKey(workspace ? workspace.id : null);
      if (key === "")
        continue;
      nextActiveWindows[key] = windowKey(workspace.active_window_id) || null;
      nextOutputs[key] = String(workspace.output || "");
      if (workspace.is_focused)
        nextFocusedWorkspaceId = key;
    }

    activeWindowByWorkspace = nextActiveWindows;
    outputByWorkspace = nextOutputs;
    focusedWorkspaceId = nextFocusedWorkspaceId;
    focusedWindowId = nextFocusedWorkspaceId === null
      ? null
      : (nextActiveWindows[nextFocusedWorkspaceId] || null);
  }

  function updateWorkspaceActiveWindow(workspaceId: var, activeWindowId: var): void {
    const workspaceKey = windowKey(workspaceId);
    if (workspaceKey === "")
      return;

    const nextActiveWindows = Object.assign({}, activeWindowByWorkspace);
    nextActiveWindows[workspaceKey] = windowKey(activeWindowId) || null;
    activeWindowByWorkspace = nextActiveWindows;
    if (windowKey(focusedWorkspaceId) === workspaceKey)
      focusedWindowId = nextActiveWindows[workspaceKey];
  }

  function activateWorkspace(workspaceId: var, focused: bool): void {
    if (!focused)
      return;
    const workspaceKey = windowKey(workspaceId);
    if (workspaceKey === "")
      return;
    focusedWorkspaceId = workspaceKey;
    focusedWindowId = activeWindowByWorkspace[workspaceKey] || null;
  }

  function updateWindow(window: var): void {
    const key = windowKey(window ? window.id : null);
    if (key === "")
      return;

    const nextWindows = Object.assign({}, windowsById);
    nextWindows[key] = window;
    windowsById = nextWindows;
    if (window.is_focused)
      focusedWindowId = key;
  }

  function closeWindow(id: var): void {
    const key = windowKey(id);
    if (key === "" || !Object.prototype.hasOwnProperty.call(windowsById, key))
      return;

    const nextWindows = Object.assign({}, windowsById);
    delete nextWindows[key];
    windowsById = nextWindows;
    if (windowKey(focusedWindowId) === key)
      focusedWindowId = null;
  }

  function focusWindow(id: var): void {
    const key = windowKey(id);
    focusedWindowId = key === "" ? null : key;
  }

  function handleEvent(event: var): void {
    if (!event || typeof event !== "object")
      return;

    if (event.OverviewOpenedOrClosed) {
      overviewOpen = event.OverviewOpenedOrClosed.is_open === true;
      return;
    }
    if (event.WorkspacesChanged && Array.isArray(event.WorkspacesChanged.workspaces)) {
      replaceWorkspaces(event.WorkspacesChanged.workspaces);
      return;
    }
    if (event.WorkspaceActiveWindowChanged) {
      updateWorkspaceActiveWindow(
        event.WorkspaceActiveWindowChanged.workspace_id,
        event.WorkspaceActiveWindowChanged.active_window_id
      );
      return;
    }
    if (event.WorkspaceActivated) {
      activateWorkspace(event.WorkspaceActivated.id, event.WorkspaceActivated.focused === true);
      return;
    }
    if (event.WindowsChanged && Array.isArray(event.WindowsChanged.windows)) {
      replaceWindows(event.WindowsChanged.windows);
      return;
    }
    if (event.WindowOpenedOrChanged) {
      updateWindow(event.WindowOpenedOrChanged.window);
      return;
    }
    if (event.WindowClosed) {
      closeWindow(event.WindowClosed.id);
      return;
    }
    if (event.WindowFocusChanged && windowKey(event.WindowFocusChanged.id) !== "")
      focusWindow(event.WindowFocusChanged.id);
  }

  function handleLine(line: string): void {
    const text = String(line || "").trim();
    if (text === "")
      return;

    try {
      handleEvent(JSON.parse(text));
    } catch (error) {
      // A malformed event must not terminate the compositor state stream.
    }
  }

  function resetState(): void {
    overviewOpen = false;
    windowsById = {};
    focusedWindowId = null;
    activeWindowByWorkspace = {};
    outputByWorkspace = {};
    focusedWorkspaceId = null;
  }

  function socketWanted(): bool {
    return socketEnabled && socketPath !== "";
  }

  function reconnectDelayForAttempt(attempt: int): int {
    const initialDelay = Math.max(1, reconnectDelayMs);
    const maximumDelay = Math.max(initialDelay, reconnectMaxDelayMs);
    return Math.min(maximumDelay, initialDelay * Math.pow(2, Math.max(0, attempt)));
  }

  function connectSocket(): void {
    if (socketWanted() && !eventSocketLoader.active)
      eventSocketLoader.active = true;
  }

  function scheduleReconnect(socket: var): void {
    if (socket !== eventSocketLoader.item)
      return;

    resetState();
    eventSocketLoader.active = false;
    reconnectTimer.stop();
    if (!socketWanted())
      return;

    const maximumDelay = Math.max(Math.max(1, reconnectDelayMs), reconnectMaxDelayMs);
    const delay = reconnectDelayForAttempt(reconnectAttempt);
    reconnectTimer.interval = delay;
    if (delay < maximumDelay)
      reconnectAttempt += 1;
    reconnectTimer.restart();
  }

  function handleSocketState(socket: var): void {
    if (socket !== eventSocketLoader.item)
      return;

    if (socket.connected) {
      reconnectTimer.stop();
      reconnectAttempt = 0;
      socket.write("\"EventStream\"\n");
      socket.flush();
      return;
    }

    scheduleReconnect(socket);
  }

  function restartSocket(): void {
    reconnectTimer.stop();
    reconnectAttempt = 0;
    eventSocketLoader.active = false;
    resetState();
    connectSocket();
  }

  Component.onCompleted: {
    socketLifecycleReady = true;
    connectSocket();
  }

  onSocketEnabledChanged: {
    if (socketLifecycleReady)
      restartSocket();
  }

  onSocketPathChanged: {
    if (socketLifecycleReady)
      restartSocket();
  }

  Component {
    id: eventSocketComponent

    Socket {
      id: socket

      path: root.socketPath
      parser: SplitParser {
        onRead: data => root.handleLine(data)
      }
      onConnectionStateChanged: root.handleSocketState(socket)
      // qmllint disable signal-handler-parameters
      onError: root.scheduleReconnect(socket)
      // qmllint enable signal-handler-parameters
    }
  }

  Loader {
    id: eventSocketLoader

    active: false
    sourceComponent: eventSocketComponent
    onLoaded: {
      root.socketGeneration += 1;
      item.connected = true;
    }
  }

  Timer {
    id: reconnectTimer

    interval: root.reconnectDelayMs
    repeat: false
    onTriggered: root.connectSocket()
  }
}
