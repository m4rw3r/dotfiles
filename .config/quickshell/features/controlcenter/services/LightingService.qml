pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {
  id: root

  property bool commandAvailable: false
  property bool available: false
  property bool settled: false
  property string level: "off"
  property string lastError: ""
  readonly property int pendingOperationCount: (stateReadCommand.pending ? 1 : 0) + (writeCommand.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !stateReadCommand.running && !writeCommand.running && !refreshTimer.running

  function refresh(): void {
    stateReadCommand.execute(["zsh", "-lc", "command -v z13ctl >/dev/null 2>&1 || exit 127; state_file=${XDG_STATE_HOME:-$HOME/.local/state}/z13ctl/state.json; [ -r \"$state_file\" ] || exit 66; command cat \"$state_file\""]);
  }

  function applyLevel(nextLevel: string): void {
    const requestedLevel = String(nextLevel || "");
    const valid = requestedLevel === "off" || requestedLevel === "low" || requestedLevel === "medium" || requestedLevel === "high";
    if (!valid) {
      lastError = `Invalid lighting level: ${requestedLevel}`;
      return;
    }
    if (!available)
      return;
    lastError = "";
    writeCommand.execute(["z13ctl", "brightness", requestedLevel]);
  }

  function parseState(text: string): void {
    let parsed;
    try {
      parsed = JSON.parse(String(text || "{}"));
    } catch (error) {
      commandAvailable = true;
      available = false;
      settled = true;
      level = "off";
      lastError = "Unable to parse lighting state.";
      return;
    }

    const lighting = parsed && parsed.lighting ? parsed.lighting : null;
    const keyboard = parsed && parsed.devices && parsed.devices.keyboard ? parsed.devices.keyboard : null;
    if (!lighting && !keyboard) {
      commandAvailable = true;
      available = false;
      settled = true;
      level = "off";
      lastError = "Lighting state unavailable.";
      return;
    }

    const enabled = lighting && lighting.enabled !== undefined ? Boolean(lighting.enabled)
      : !!(keyboard && keyboard.enabled);
    const brightness = lighting && lighting.brightness !== undefined ? Number(lighting.brightness)
      : Number(keyboard && keyboard.brightness || 0);
    commandAvailable = true;
    available = true;
    settled = true;
    lastError = "";
    if (!enabled || !Number.isFinite(brightness) || brightness <= 0)
      level = "off";
    else if (brightness >= 3)
      level = "high";
    else if (brightness >= 2)
      level = "medium";
    else
      level = "low";
  }

  CoreProcesses.TrackedCommand {
    id: stateReadCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      root.settled = true;
      if (exitCode === 0) {
        root.parseState(stdoutText);
        return;
      }
      root.commandAvailable = exitCode !== 127;
      root.available = false;
      root.level = "off";
      const error = String(stderrText || "").trim();
      root.lastError = exitCode === 127 ? "" : (exitCode === 66 ? "Lighting state unavailable." : (error || "Unable to read lighting state."));
    }
    onStartFailed: generation => {
      root.commandAvailable = false;
      root.available = false;
      root.settled = true;
      root.level = "off";
      root.lastError = "Unable to read lighting state.";
    }
  }

  CoreProcesses.TrackedCommand {
    id: writeCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const error = String(stderrText || "").trim();
      root.lastError = exitCode === 0 ? "" : (error || "Unable to change lighting level.");
      refreshTimer.restart();
    }
    onStartFailed: generation => root.lastError = "Unable to change lighting level."
  }

  Timer {
    id: refreshTimer
    interval: 150
    repeat: false
    onTriggered: root.refresh()
  }
}
