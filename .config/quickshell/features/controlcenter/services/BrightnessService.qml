pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {
  id: root

  property bool ready: false
  property bool settled: false
  property string screenDevice: ""
  property int screenPercent: 0
  property string lastError: ""
  readonly property bool screenAvailable: screenDevice !== ""
  readonly property int pendingOperationCount: (detectCommand.pending ? 1 : 0)
    + (screenReadCommand.pending ? 1 : 0)
    + (screenWriteCommand.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !detectCommand.running && !screenReadCommand.running && !screenWriteCommand.running

  function refresh(): void {
    if (!ready) {
      detectCommand.execute(["brightnessctl", "--list"]);
      return;
    }
    refreshScreen();
  }

  function refreshScreen(): void {
    if (screenAvailable)
      screenReadCommand.execute(["brightnessctl", "-m", "-d", screenDevice]);
  }

  function applyScreenPercent(percent: real): void {
    if (screenAvailable)
      screenWriteCommand.execute(["brightnessctl", "-d", screenDevice, "set", `${Math.round(percent)}%`]);
  }

  function parseDeviceList(text: string): void {
    const lines = String(text || "").split("\n");
    let nextScreen = "";
    for (let index = 0; index < lines.length; index += 1) {
      const match = lines[index].match(/^Device '([^']+)' of class '([^']+)'/);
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

  function parseBrightness(text: string): void {
    const parts = String(text || "").trim().split(",");
    if (parts.length < 5)
      return;
    const percent = parseInt(String(parts[3]).replace("%", ""));
    if (Number.isFinite(percent))
      screenPercent = percent;
  }

  CoreProcesses.TrackedCommand {
    id: detectCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const error = String(stderrText || "").trim();
      root.lastError = exitCode === 0 ? "" : (error || "Unable to detect brightness devices.");
      if (exitCode === 0)
        root.parseDeviceList(stdoutText);
      else
        root.settled = true;
    }
    onStartFailed: generation => {
      root.lastError = "Unable to detect brightness devices.";
      root.settled = true;
    }
  }

  CoreProcesses.TrackedCommand {
    id: screenReadCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      root.settled = true;
      if (exitCode === 0)
        root.parseBrightness(stdoutText);
      else
        root.lastError = "Unable to read screen brightness.";
    }
    onStartFailed: generation => {
      root.settled = true;
      root.lastError = "Unable to read screen brightness.";
    }
  }

  CoreProcesses.TrackedCommand {
    id: screenWriteCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const error = String(stderrText || "").trim();
      root.lastError = exitCode === 0 ? "" : (error || "Unable to change screen brightness.");
      root.refreshScreen();
    }
    onStartFailed: generation => root.lastError = "Unable to change screen brightness."
  }
}
