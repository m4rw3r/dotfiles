pragma ComponentBehavior: Bound

import QtQml
import Quickshell
import Quickshell.Io

Scope {
  id: root

  property alias stdout: process.stdout
  property alias stderr: process.stderr
  property alias stdinEnabled: process.stdinEnabled
  readonly property bool running: process.running
  readonly property bool pending: activeIntent !== null || queuedIntent !== null

  signal started(int generation)
  signal exited(int generation, int exitCode, var exitStatus)
  signal startFailed(int generation)
  signal superseded(int generation)

  property int nextGeneration: 0
  property var activeIntent: null
  property var queuedIntent: null
  property bool activeSuperseded: false
  property bool pumpScheduled: false
  property bool intentMutationActive: false

  function exec(command) {
    return execGuarded(command, null);
  }

  function execGuarded(command, guard) {
    const generation = ++nextGeneration;
    const intent = {
      generation,
      command: Array.isArray(command) ? command.slice() : command,
      guard: typeof guard === "function" ? guard : null
    };
    const supersededQueuedIntent = queuedIntent;

    intentMutationActive = true;
    queuedIntent = intent;
    if (supersededQueuedIntent !== null)
      superseded(supersededQueuedIntent.generation);

    if (activeIntent !== null) {
      activeSuperseded = true;
      process.running = false;
    }
    intentMutationActive = false;
    schedulePump();

    return generation;
  }

  function write(data) {
    process.write(String(data || ""));
  }

  function schedulePump() {
    if (pumpScheduled)
      return;

    pumpScheduled = true;
    Qt.callLater(function () {
      root.pumpScheduled = false;
      root.pump();
    });
  }

  function pump() {
    if (intentMutationActive || activeIntent !== null || queuedIntent === null)
      return;

    activeIntent = queuedIntent;
    queuedIntent = null;
    activeSuperseded = false;

    const command = activeIntent.command;
    if (activeIntent.guard !== null) {
      try {
        if (!activeIntent.guard()) {
          completeActive(-1, null, true);
          return;
        }
      } catch (error) {
        console.warn(`TrackedProcess guard failed: ${error}`);
        completeActive(-1, null, true);
        return;
      }
    }
    if (!Array.isArray(command) || command.length === 0 || typeof command[0] !== "string" || command[0] === "") {
      completeActive(-1, null, true);
      return;
    }

    process.exec(command);
  }

  function completeActive(exitCode, exitStatus, failedStart) {
    if (activeIntent === null)
      return;

    const completedIntent = activeIntent;
    const wasSuperseded = activeSuperseded;
    activeIntent = null;
    activeSuperseded = false;

    if (wasSuperseded)
      superseded(completedIntent.generation);
    else if (failedStart)
      startFailed(completedIntent.generation);
    else
      exited(completedIntent.generation, exitCode, exitStatus);

    schedulePump();
  }

  Process {
    id: process

    onStarted: {
      if (root.activeIntent !== null && !root.activeSuperseded)
        root.started(root.activeIntent.generation);
    }

    onRunningChanged: {
      if (!running && root.activeIntent !== null)
        root.completeActive(-1, null, true);
    }

    Component.onCompleted: exited.connect(function (exitCode, exitStatus) {
      root.completeActive(exitCode, exitStatus, false);
    })
  }
}
