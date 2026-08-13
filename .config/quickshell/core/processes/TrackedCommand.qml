pragma ComponentBehavior: Bound

import QtQml
import Quickshell
import Quickshell.Io

Scope {
  id: root

  readonly property bool running: process.running
  readonly property bool pending: process.pending

  signal started(int generation)
  signal completed(int generation, int exitCode, var exitStatus, string stdoutText, string stderrText)
  signal startFailed(int generation)
  signal superseded(int generation)

  function execute(command: var): int {
    return process.exec(command);
  }

  function executeGuarded(command: var, guard: var): int {
    return process.execGuarded(command, guard);
  }

  StdioCollector {
    id: stdoutCollector
    waitForEnd: true
  }

  StdioCollector {
    id: stderrCollector
    waitForEnd: true
  }

  TrackedProcess {
    id: process

    stdout: stdoutCollector
    stderr: stderrCollector

    onStarted: generation => root.started(generation)
    onExited: (generation, exitCode, exitStatus) => {
      const stdoutText = String(stdoutCollector.text || "");
      const stderrText = String(stderrCollector.text || "");
      root.completed(generation, exitCode, exitStatus, stdoutText, stderrText);
    }
    onStartFailed: generation => root.startFailed(generation)
    onSuperseded: generation => root.superseded(generation)
  }
}
