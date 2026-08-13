pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {
  id: root

  required property NotificationStore store
  property int activeUid: -1
  property int activeWindowId: 0
  property bool activeForgetAfterActivation: false
  property int queuedUid: -1
  property int queuedWindowId: 0
  property bool queuedForgetAfterActivation: false
  property string phase: ""

  signal focusSucceeded(int uid)
  signal primaryFallbackRequested(int uid)
  signal requestFinished(int uid, bool forgetAfterActivation)

  function currentEntryIsValid(): bool {
    const entry = store.entryForUid(activeUid);
    return !!entry && entry.uid === activeUid && Number(entry.niriWindowId || 0) === activeWindowId;
  }

  function windowListContainsId(text: string, windowId: int): bool {
    if (windowId <= 0)
      return false;
    try {
      const windows = JSON.parse(String(text || "[]"));
      for (let index = 0; index < windows.length; index += 1) {
        if (Number(windows[index] && windows[index].id) === windowId)
          return true;
      }
    } catch (error) {
      return false;
    }
    return false;
  }

  function request(uid: int, windowId: int, forgetAfterActivation: bool): void {
    if (uid < 0 || windowId <= 0)
      return;
    if (phase !== "" || lookupCommand.pending || focusCommand.pending) {
      queuedUid = uid;
      queuedWindowId = windowId;
      queuedForgetAfterActivation = forgetAfterActivation;
      return;
    }
    start(uid, windowId, forgetAfterActivation);
  }

  function start(uid: int, windowId: int, forgetAfterActivation: bool): void {
    const entry = store.entryForUid(uid);
    if (!entry || Number(entry.niriWindowId || 0) !== windowId)
      return;
    activeUid = uid;
    activeWindowId = windowId;
    activeForgetAfterActivation = forgetAfterActivation;
    phase = "lookup";
    lookupCommand.execute(["niri", "msg", "-j", "windows"]);
  }

  function preserveActiveEntry(uid: int): void {
    if (activeUid === uid)
      activeForgetAfterActivation = false;
  }

  function fallbackIfValid(): void {
    if (currentEntryIsValid())
      primaryFallbackRequested(activeUid);
  }

  function finish(): void {
    const finishedUid = activeUid;
    const forgetAfterActivation = activeForgetAfterActivation && currentEntryIsValid();
    activeUid = -1;
    activeWindowId = 0;
    activeForgetAfterActivation = false;
    phase = "";
    requestFinished(finishedUid, forgetAfterActivation);
    if (queuedUid < 0 || queuedWindowId <= 0)
      return;
    const uid = queuedUid;
    const windowId = queuedWindowId;
    const queuedForget = queuedForgetAfterActivation;
    queuedUid = -1;
    queuedWindowId = 0;
    queuedForgetAfterActivation = false;
    start(uid, windowId, queuedForget);
  }

  CoreProcesses.TrackedCommand {
    id: lookupCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      if (root.phase !== "lookup")
        return;
      if (!root.currentEntryIsValid()) {
        root.finish();
        return;
      }
      if (exitCode === 0 && root.windowListContainsId(stdoutText, root.activeWindowId)) {
        root.phase = "focus";
        focusCommand.execute(["niri", "msg", "action", "focus-window", "--id", `${root.activeWindowId}`]);
        return;
      }
      root.fallbackIfValid();
      root.finish();
    }
    onStartFailed: generation => {
      if (root.phase === "lookup") {
        root.fallbackIfValid();
        root.finish();
      }
    }
  }

  CoreProcesses.TrackedCommand {
    id: focusCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      if (root.phase !== "focus")
        return;
      if (exitCode === 0 && root.currentEntryIsValid())
        root.focusSucceeded(root.activeUid);
      else
        root.fallbackIfValid();
      root.finish();
    }
    onStartFailed: generation => {
      if (root.phase === "focus") {
        root.fallbackIfValid();
        root.finish();
      }
    }
  }
}
