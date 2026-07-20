pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
  id: root

  required property var inputMethod
  required property bool inputMethodVisible
  required property real inputMethodHeight
  required property bool searchFocused
  required property var command
  required property int fallbackDelayMs
  required property int fallbackHeight
  readonly property bool running: oskProcess.running
  readonly property bool requestedFromTouch: touchRequested
  readonly property real keyboardInset: {
    if (!touchRequested && !oskProcess.running)
      return 0;
    const qtKeyboard = inputMethodVisible ? inputMethodHeight : 0;
    const fallbackKeyboard = oskProcess.running ? fallbackHeight : 0;
    return Math.max(qtKeyboard, fallbackKeyboard);
  }

  property bool touchRequested: false

  signal showInputPanelRequested()
  signal hideInputPanelRequested()

  function requestFromTouch(): void {
    touchRequested = true;
    showInputPanelRequested();
    fallbackTimer.restart();
  }

  function clearTouchRequest(): void {
    touchRequested = false;
  }

  function stop(): void {
    fallbackTimer.stop();
    if (oskProcess.running)
      oskProcess.running = false;
    hideInputPanelRequested();
    touchRequested = false;
  }

  onInputMethodVisibleChanged: {
    if (inputMethodVisible && oskProcess.running)
      oskProcess.running = false;
  }

  Process {
    id: oskProcess
    command: root.command
  }

  Timer {
    id: fallbackTimer

    interval: root.fallbackDelayMs
    repeat: false
    onTriggered: {
      if (!root.touchRequested || !root.searchFocused)
        return;
      if (!root.inputMethodVisible && !oskProcess.running)
        oskProcess.running = true;
    }
  }

  Component.onDestruction: stop()
}
