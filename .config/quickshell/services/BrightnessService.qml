pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
  id: root

  property bool ready: false
  property bool settled: false
  property string screenDevice: ""
  property int screenPercent: 0
  property string lastError: ""
  readonly property bool screenAvailable: screenDevice !== ""
  readonly property int pendingOperationCount: (detectProcess.pending ? 1 : 0)
    + (screenReadProcess.pending ? 1 : 0)
    + (screenWriteProcess.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !detectProcess.running
    && !screenReadProcess.running
    && !screenWriteProcess.running

  function refresh() {
    if (!ready) {
      detectProcess.exec(["brightnessctl", "--list"]);
      return;
    }

    refreshScreen();
  }

  function refreshScreen() {
    if (!screenAvailable)
      return;
    screenReadProcess.exec(["brightnessctl", "-m", "-d", screenDevice]);
  }

  function applyScreenPercent(percent) {
    if (!screenAvailable)
      return;
    screenWriteProcess.exec(["brightnessctl", "-d", screenDevice, "set", `${Math.round(percent)}%`]);
  }

  function parseDeviceList(text) {
    const lines = String(text || "").split("\n");
    let nextScreen = "";

    for (let i = 0; i < lines.length; i += 1) {
      const match = lines[i].match(/^Device '([^']+)' of class '([^']+)'/);
      if (match && match[2] === "backlight") {
        nextScreen = match[1];
        break;
      }
    }

    screenDevice = nextScreen;
    settled = nextScreen === "";
    ready = true;
    refreshScreen();
  }

  function parseBrightness(text) {
    const line = String(text || "").trim();
    if (line === "")
      return;

    const parts = line.split(",");
    if (parts.length < 5)
      return;

    const percent = parseInt(String(parts[3]).replace("%", ""));
    if (Number.isFinite(percent))
      screenPercent = percent;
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
        root.parseBrightness(screenStdout.text);
      else
        root.lastError = "Unable to read screen brightness.";
    }

    onStartFailed: generation => {
      root.settled = true;
      root.lastError = "Unable to read screen brightness.";
    }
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
}
