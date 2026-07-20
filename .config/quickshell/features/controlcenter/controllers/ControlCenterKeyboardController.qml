pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses
import qs.features.controlcenter as ControlCenterFeature

Item {
  id: root

  required property ControlCenterFeature.ControlCenterState persistentState
  readonly property bool onScreenKeyboardBusy: onScreenKeyboardCommand.pending
  readonly property bool keyboardRecoveryBusy: recoveryCommand.pending
  readonly property string onScreenKeyboardMessage: persistentState.onScreenKeyboardMessage
  readonly property bool onScreenKeyboardFailed: persistentState.onScreenKeyboardFailed
  readonly property string keyboardRecoveryMessage: persistentState.keyboardRecoveryMessage
  readonly property bool keyboardRecoveryFailed: persistentState.keyboardRecoveryFailed
  readonly property int pendingOperationCount: (onScreenKeyboardCommand.pending ? 1 : 0) + (recoveryCommand.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !onScreenKeyboardCommand.running && !recoveryCommand.running

  signal hardwareRefreshRequested()

  function toggleOnScreenKeyboard(): void {
    if (onScreenKeyboardBusy)
      return;
    persistentState.setOnScreenKeyboardResult("", false);
    onScreenKeyboardCommand.execute(["sh", "-lc", "if systemctl --user is-active --quiet on-screen-keyboard.service; then pkill -RTMIN sysboard && printf 'toggled\\n'; else systemctl --user start on-screen-keyboard.service && printf 'started\\n'; fi"]);
  }

  function recoverKeyboard(): void {
    if (keyboardRecoveryBusy)
      return;
    persistentState.setKeyboardRecoveryResult("", false);
    recoveryCommand.execute(["/home/m4rw3r/.local/bin/recover-z13-keyboard.sh"]);
  }

  function prepareForClose(): void {
    persistentState.setOnScreenKeyboardResult("", false);
    persistentState.setKeyboardRecoveryResult("", false);
  }

  CoreProcesses.TrackedCommand {
    id: onScreenKeyboardCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const action = String(stdoutText || "").trim();
      const message = exitCode === 0
        ? (action === "started" ? "On-screen keyboard started." : "On-screen keyboard toggled.")
        : (String(stderrText || "").trim() || "Unable to control the on-screen keyboard.");
      root.persistentState.setOnScreenKeyboardResult(message, exitCode !== 0);
    }
    onStartFailed: generation => root.persistentState.setOnScreenKeyboardResult("Unable to control the on-screen keyboard.", true)
  }

  CoreProcesses.TrackedCommand {
    id: recoveryCommand
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const message = exitCode === 0 ? "Keyboard recovery complete."
        : (String(stderrText || "").trim() || "Unable to recover the detachable keyboard.");
      root.persistentState.setKeyboardRecoveryResult(message, exitCode !== 0);
      root.hardwareRefreshRequested();
    }
    onStartFailed: generation => root.persistentState.setKeyboardRecoveryResult("Unable to recover the detachable keyboard.", true)
  }
}
