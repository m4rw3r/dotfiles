pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {
  id: root

  required property NotificationRepository repository
  property int activeUid: -1
  property int activeGeneration: 0
  property string activeWindowId: ""
  property bool activeForgetAfterActivation: false
  property int queuedUid: -1
  property int queuedGeneration: 0
  property string queuedWindowId: ""
  property bool queuedForgetAfterActivation: false
  property string phase: ""
  property int lookupExecutionGeneration: 0
  property int focusExecutionGeneration: 0

  signal focusSucceeded(int uid, int generation)
  signal primaryFallbackRequested(int uid, int generation)
  signal requestFinished(int uid, int generation, bool forgetAfterActivation)

  function currentEntryIsValid(): bool {
    return repository.matchesActivationTarget(activeUid, activeGeneration, activeWindowId);
  }

  function windowListContainsId(text: string, windowId: string): bool {
    if (windowId === "")
      return false;
    try {
      const windows = JSON.parse(String(text || "[]"));
      for (let index = 0; index < windows.length; index += 1) {
        if (String(windows[index] && windows[index].id || "") === windowId)
          return true;
      }
    } catch (error) {
      return false;
    }
    return false;
  }

  function request(uid: int, generation: int, windowId: string, forgetAfterActivation: bool): void {
    if (uid < 0 || generation <= 0 || windowId === ""
        || !repository.matchesActivationTarget(uid, generation, windowId))
      return;
    if (phase !== "" || lookupCommand.pending || focusCommand.pending) {
      queuedUid = uid;
      queuedGeneration = generation;
      queuedWindowId = windowId;
      queuedForgetAfterActivation = forgetAfterActivation;
      return;
    }
    start(uid, generation, windowId, forgetAfterActivation);
  }

  function start(uid: int, generation: int, windowId: string, forgetAfterActivation: bool): void {
    if (!repository.matchesActivationTarget(uid, generation, windowId))
      return;
    activeUid = uid;
    activeGeneration = generation;
    activeWindowId = windowId;
    activeForgetAfterActivation = forgetAfterActivation;
    phase = "lookup";
    lookupExecutionGeneration = lookupCommand.execute(["niri", "msg", "-j", "windows"]);
  }

  function preserveActiveEntry(uid: int, generation: int): void {
    if (activeUid === uid && activeGeneration === generation)
      activeForgetAfterActivation = false;
  }

  function fallbackIfValid(): void {
    if (currentEntryIsValid())
      primaryFallbackRequested(activeUid, activeGeneration);
  }

  function finish(): void {
    const finishedUid = activeUid;
    const finishedGeneration = activeGeneration;
    const forgetAfterActivation = activeForgetAfterActivation && currentEntryIsValid();
    activeUid = -1;
    activeGeneration = 0;
    activeWindowId = "";
    activeForgetAfterActivation = false;
    phase = "";
    lookupExecutionGeneration = 0;
    focusExecutionGeneration = 0;
    requestFinished(finishedUid, finishedGeneration, forgetAfterActivation);
    if (queuedUid < 0 || queuedGeneration <= 0 || queuedWindowId === "")
      return;
    const uid = queuedUid;
    const generation = queuedGeneration;
    const windowId = queuedWindowId;
    const queuedForget = queuedForgetAfterActivation;
    queuedUid = -1;
    queuedGeneration = 0;
    queuedWindowId = "";
    queuedForgetAfterActivation = false;
    start(uid, generation, windowId, queuedForget);
  }

  CoreProcesses.TrackedCommand {
    id: lookupCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      if (root.phase !== "lookup" || generation !== root.lookupExecutionGeneration)
        return;
      if (!root.currentEntryIsValid()) {
        root.finish();
        return;
      }
      if (exitCode === 0 && root.windowListContainsId(stdoutText, root.activeWindowId)) {
        root.phase = "focus";
        root.focusExecutionGeneration = focusCommand.executeGuarded(
          ["niri", "msg", "action", "focus-window", "--id", root.activeWindowId],
          () => root.phase === "focus" && root.currentEntryIsValid());
        return;
      }
      root.fallbackIfValid();
      root.finish();
    }
    onStartFailed: generation => {
      if (root.phase === "lookup" && generation === root.lookupExecutionGeneration) {
        root.fallbackIfValid();
        root.finish();
      }
    }
  }

  CoreProcesses.TrackedCommand {
    id: focusCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      if (root.phase !== "focus" || generation !== root.focusExecutionGeneration)
        return;
      if (exitCode === 0 && root.currentEntryIsValid())
        root.focusSucceeded(root.activeUid, root.activeGeneration);
      else
        root.fallbackIfValid();
      root.finish();
    }
    onStartFailed: generation => {
      if (root.phase === "focus" && generation === root.focusExecutionGeneration) {
        root.fallbackIfValid();
        root.finish();
      }
    }
  }
}
