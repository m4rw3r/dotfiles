pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

Item {
  id: root

  property var focusedToplevel: ToplevelManager.activeToplevel
  property bool overlayBlocked: false
  property bool active: false
  property bool initialized: false
  property string title: ""
  property string appId: ""
  property var targetScreen: null
  property int hideDelayMs: 900

  function boundedText(value: var, limit: int): string {
    if (value === undefined || value === null)
      return "";
    return String(value).trim().slice(0, limit);
  }

  function snapshotToplevel(toplevel: var): void {
    const nextAppId = boundedText(toplevel.appId, 256);
    const nextTitle = boundedText(toplevel.title, 1024);
    const screens = toplevel.screens || [];

    appId = nextAppId;
    title = nextTitle || nextAppId || "Untitled window";
    targetScreen = screens.length > 0
      ? screens[0]
      : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
  }

  function revealFocusedToplevel(): void {
    const toplevel = focusedToplevel;
    if (!toplevel)
      return;

    snapshotToplevel(toplevel);
    if (overlayBlocked) {
      active = false;
      hideTimer.stop();
      return;
    }

    active = true;
    hideTimer.restart();
  }

  Component.onCompleted: {
    if (focusedToplevel)
      snapshotToplevel(focusedToplevel);
    initialized = true;
  }

  onFocusedToplevelChanged: {
    if (initialized)
      revealFocusedToplevel();
  }

  onOverlayBlockedChanged: {
    if (!overlayBlocked)
      return;
    active = false;
    hideTimer.stop();
  }

  Timer {
    id: hideTimer

    interval: root.hideDelayMs
    repeat: false
    onTriggered: root.active = false
  }
}
