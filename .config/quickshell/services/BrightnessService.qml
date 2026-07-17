pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
  id: root

  property bool ready: false
  property bool settled: false
  property bool screenLoaded: false
  property string screenDevice: ""
  property string keyboardDevice: ""
  property int screenPercent: 0
  property int keyboardPercent: 0
  property int keyboardValue: 0
  property int keyboardMax: 0
  property string lastError: ""
  readonly property bool screenAvailable: screenDevice !== ""
  readonly property bool keyboardDeviceAvailable: keyboardDevice !== ""
  readonly property bool keyboardAvailable: keyboardDeviceAvailable && keyboardMax > 0
  readonly property int pendingOperationCount: (detectProcess.pending ? 1 : 0)
    + (screenReadProcess.pending ? 1 : 0)
    + (keyboardReadProcess.pending ? 1 : 0)
    + (screenWriteProcess.pending ? 1 : 0)
    + (keyboardWriteProcess.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !detectProcess.running
    && !screenReadProcess.running
    && !keyboardReadProcess.running
    && !screenWriteProcess.running
    && !keyboardWriteProcess.running

  function refresh() {
    if (!ready) {
      detectProcess.exec(["brightnessctl", "--list"]);
      return;
    }

    refreshScreen();
    refreshKeyboard();
  }

  function refreshScreen() {
    if (!screenAvailable)
      return;
    screenReadProcess.exec(["brightnessctl", "-m", "-d", screenDevice]);
  }

  function refreshKeyboard() {
    if (!keyboardDeviceAvailable)
      return;
    keyboardReadProcess.exec(["brightnessctl", "-m", "-d", keyboardDevice]);
  }

  function applyScreenPercent(percent) {
    if (!screenAvailable)
      return;
    screenWriteProcess.exec(["brightnessctl", "-d", screenDevice, "set", `${Math.round(percent)}%`]);
  }

  function applyKeyboardValue(value) {
    if (!keyboardAvailable)
      return;
    keyboardWriteProcess.exec(["brightnessctl", "-d", keyboardDevice, "set", `${Math.round(value)}`]);
  }

  function parseDeviceList(text) {
    const lines = String(text || "").split("\n");
    let nextScreen = "";
    let nextKeyboard = "";

    for (let i = 0; i < lines.length; i += 1) {
      const line = lines[i];
      const match = line.match(/^Device '([^']+)' of class '([^']+)'/);
      if (!match)
        continue;

      const deviceName = match[1];
      const deviceClass = match[2];

      if (deviceClass === "backlight" && nextScreen === "")
        nextScreen = deviceName;
      if (deviceClass === "leds" && deviceName.indexOf("kbd_backlight") >= 0) {
        if (nextKeyboard === "" || deviceName.indexOf("::kbd_backlight") >= 0)
          nextKeyboard = deviceName;
      }
    }

    screenDevice = nextScreen;
    keyboardDevice = nextKeyboard;
    screenLoaded = false;
    settled = nextScreen === "";
    ready = true;
    refreshScreen();
    refreshKeyboard();
  }

  function parseBrightness(text, isKeyboard) {
    const line = String(text || "").trim();
    if (line === "")
      return;

    const parts = line.split(",");
    if (parts.length < 5)
      return;

    const percent = parseInt(String(parts[3]).replace("%", ""));
    if (!Number.isFinite(percent))
      return;

    if (isKeyboard) {
      keyboardPercent = percent;
      keyboardValue = parseInt(parts[2]) || 0;
      keyboardMax = parseInt(parts[4]) || 0;
    } else {
      screenLoaded = true;
      screenPercent = percent;
    }
  }

  StdioCollector {
    id: detectStdout
    waitForEnd: true
  }

  StdioCollector {
    id: detectStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: detectProcess

    stdout: detectStdout
    stderr: detectStderr

    onExited: (generation, exitCode) => {
      const stderrText = String(detectStderr.text || "").trim();
      root.lastError = exitCode === 0 ? "" : (stderrText !== "" ? stderrText : "Unable to detect brightness devices.");
      if (exitCode === 0)
        root.parseDeviceList(detectStdout.text);
      else
        root.settled = true;
    }

    onStartFailed: generation => {
      root.lastError = "Unable to detect brightness devices.";
      root.settled = true;
    }
  }

  StdioCollector {
    id: screenStdout
    waitForEnd: true
  }

  TrackedProcess {
    id: screenReadProcess
    stdout: screenStdout

    onExited: (generation, exitCode) => {
      root.settled = true;
      if (exitCode === 0)
        root.parseBrightness(screenStdout.text, false);
      else
        root.lastError = "Unable to read screen brightness.";
    }

    onStartFailed: generation => {
      root.settled = true;
      root.lastError = "Unable to read screen brightness.";
    }
  }

  StdioCollector {
    id: keyboardStdout
    waitForEnd: true
  }

  TrackedProcess {
    id: keyboardReadProcess
    stdout: keyboardStdout

    onExited: (generation, exitCode) => {
      if (exitCode === 0)
        root.parseBrightness(keyboardStdout.text, true);
      else
        root.lastError = "Unable to read keyboard brightness.";
    }

    onStartFailed: generation => root.lastError = "Unable to read keyboard brightness."
  }

  StdioCollector {
    id: screenWriteStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: screenWriteProcess
    stderr: screenWriteStderr

    onExited: (generation, exitCode) => {
      const stderrText = String(screenWriteStderr.text || "").trim();
      root.lastError = exitCode === 0 ? "" : (stderrText !== "" ? stderrText : "Unable to change screen brightness.");
      root.refreshScreen();
    }

    onStartFailed: generation => root.lastError = "Unable to change screen brightness."
  }

  StdioCollector {
    id: keyboardWriteStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: keyboardWriteProcess
    stderr: keyboardWriteStderr

    onExited: (generation, exitCode) => {
      const stderrText = String(keyboardWriteStderr.text || "").trim();
      root.lastError = exitCode === 0 ? "" : (stderrText !== "" ? stderrText : "Unable to change keyboard brightness.");
      root.refreshKeyboard();
    }

    onStartFailed: generation => root.lastError = "Unable to change keyboard brightness."
  }
}
