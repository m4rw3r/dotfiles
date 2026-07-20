pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import "policies/NotificationPresentationPolicy.js" as PresentationPolicy
import "policies/NotificationStorePolicy.js" as StorePolicy

Item {
  id: root

  required property NotificationLiveSource source
  property int maxToasts: 3
  property int maxHistoryEntries: 80
  property int maxLiveNotifications: 80
  property int maxActions: 12
  readonly property var entries: internalEntries
  readonly property var toastUids: internalToastUids
  readonly property int revision: internalRevision

  property var internalEntries: []
  property var internalToastUids: []
  property int internalRevision: 0

  signal soundRequested()

  function publishEntries(nextEntries: var): void {
    if (nextEntries === internalEntries)
      return;
    internalEntries = nextEntries;
    internalRevision += 1;
  }

  function publishToastUids(nextToastUids: var): void {
    if (nextToastUids === internalToastUids)
      return;
    internalToastUids = nextToastUids;
    internalRevision += 1;
  }

  function entryForUid(uid: int): var {
    for (let index = 0; index < internalEntries.length; index += 1) {
      if (internalEntries[index] && internalEntries[index].uid === uid)
        return internalEntries[index];
    }
    return null;
  }

  function accept(uid: int, lastGeneration: bool): void {
    const entry = source.snapshot(uid, null);
    if (!entry)
      return;
    const nextEntries = internalEntries.slice();
    nextEntries.unshift(entry);
    publishEntries(nextEntries);
    if (!lastGeneration)
      queueToast(uid);
    enforceLiveLimit();
    pruneHistory();
  }

  function synchronize(uid: int): void {
    const previous = entryForUid(uid);
    if (!previous || !previous.live)
      return;
    const snapshot = source.snapshot(uid, previous);
    if (!snapshot)
      return;
    const result = StorePolicy.updateByUid(internalEntries, uid, function () { return snapshot; });
    if (result.updated)
      publishEntries(result.entries);
    enforceLiveLimit();
    pruneHistory();
  }

  function markClosed(uid: int): void {
    dismissToast(uid, false);
    const result = StorePolicy.updateByUid(internalEntries, uid, StorePolicy.closeEntry);
    if (result.updated)
      publishEntries(result.entries);
    pruneHistory();
  }

  function markRead(uid: int): void {
    const result = StorePolicy.updateByUid(internalEntries, uid, function (entry) {
      return entry.unread ? Object.assign({}, entry, { unread: false }) : entry;
    });
    if (result.updated)
      publishEntries(result.entries);
  }

  function markAllRead(): void {
    let changed = false;
    const nextEntries = internalEntries.map(function (entry) {
      if (!entry || !entry.unread)
        return entry;
      changed = true;
      return Object.assign({}, entry, { unread: false });
    });
    if (changed)
      publishEntries(nextEntries);
  }

  function dismissToast(uid: int, shouldPrune): void {
    const nextToastUids = StorePolicy.removeUids(internalToastUids, [uid]);
    if (nextToastUids !== internalToastUids) {
      publishToastUids(nextToastUids);
      if (shouldPrune === undefined || shouldPrune)
        pruneHistory();
    }
  }

  function toastRemainingMs(entry: var): real {
    if (!entry)
      return 0;
    const paused = Number(entry.toastPausedRemainingMs || 0);
    if (paused > 0)
      return paused;
    const deadline = Number(entry.toastExpiresAt || 0);
    return deadline > 0 ? Math.max(0, deadline - Date.now()) : 0;
  }

  function pauseToast(uid: int): void {
    const current = entryForUid(uid);
    if (!current || !current.live || Number(current.toastExpiresAt || 0) <= 0
        || Number(current.toastPausedRemainingMs || 0) > 0)
      return;
    const result = StorePolicy.updateByUid(internalEntries, uid, function (entry) {
      return Object.assign({}, entry, {
        toastPausedRemainingMs: Math.max(1, root.toastRemainingMs(entry)),
        toastExpiresAt: 0
      });
    });
    if (result.updated)
      publishEntries(result.entries);
  }

  function resumeToast(uid: int): void {
    const current = entryForUid(uid);
    const remaining = Number(current && current.toastPausedRemainingMs || 0);
    if (!current || !current.live || remaining <= 0)
      return;
    const result = StorePolicy.updateByUid(internalEntries, uid, function (entry) {
      return Object.assign({}, entry, {
        toastPausedRemainingMs: 0,
        toastExpiresAt: Date.now() + remaining
      });
    });
    if (result.updated)
      publishEntries(result.entries);
  }

  function expireNotification(uid: int): void {
    const entry = entryForUid(uid);
    dismissToast(uid, false);
    if (!entry) {
      pruneHistory();
      return;
    }
    source.expire(uid);
    markClosed(uid);
  }

  function closeLive(uid: int): void {
    const entry = entryForUid(uid);
    if (!entry)
      return;
    dismissToast(uid, false);
    source.dismiss(uid);
    markClosed(uid);
  }

  function forgetEntry(uid: int): void {
    const entry = entryForUid(uid);
    if (!entry)
      return;
    dismissToast(uid, false);
    source.dismiss(uid);
    publishEntries(internalEntries.filter(existing => existing && existing.uid !== uid));
  }

  function forgetGroup(groupKey: string): void {
    if (groupKey === "")
      return;
    const removedUids = [];
    const nextEntries = [];
    for (let index = 0; index < internalEntries.length; index += 1) {
      const entry = internalEntries[index];
      if (PresentationPolicy.sourceKey(entry) === groupKey)
        removedUids.push(entry.uid);
      else
        nextEntries.push(entry);
    }
    if (removedUids.length === 0)
      return;
    publishEntries(nextEntries);
    const nextToastUids = StorePolicy.removeUids(internalToastUids, removedUids);
    if (nextToastUids !== internalToastUids)
      publishToastUids(nextToastUids);
    for (let index = 0; index < removedUids.length; index += 1)
      source.dismiss(removedUids[index]);
  }

  function clearEntries(): void {
    const removedEntries = internalEntries.slice();
    publishEntries([]);
    publishToastUids([]);
    for (let index = 0; index < removedEntries.length; index += 1) {
      if (removedEntries[index])
        source.dismiss(removedEntries[index].uid);
    }
  }

  function queueToast(uid: int): void {
    const withoutUid = StorePolicy.removeUids(internalToastUids, [uid]);
    const nextToastUids = withoutUid.slice();
    nextToastUids.unshift(uid);
    const evictedUids = nextToastUids.length > maxToasts ? nextToastUids.slice(maxToasts) : [];
    if (nextToastUids.length > maxToasts)
      nextToastUids.length = maxToasts;
    publishToastUids(nextToastUids);

    for (let index = 0; index < evictedUids.length; index += 1) {
      const evicted = entryForUid(evictedUids[index]);
      if (evicted && evicted.transient)
        expireNotification(evicted.uid);
    }
    soundRequested();
  }

  function enforceLiveLimit(): void {
    const liveEntries = internalEntries.filter(entry => entry && entry.live && source.isLive(entry.uid));
    let excess = liveEntries.length - maxLiveNotifications;
    if (excess <= 0)
      return;
    const reversed = liveEntries.slice().reverse();
    const candidates = reversed.filter(entry => entry.urgency !== NotificationUrgency.Critical)
      .concat(reversed.filter(entry => entry.urgency === NotificationUrgency.Critical));
    for (let index = 0; index < candidates.length && excess > 0; index += 1) {
      expireNotification(candidates[index].uid);
      excess -= 1;
    }
  }

  function pruneHistory(): void {
    const partition = StorePolicy.partitionForRetention(
      internalEntries, internalToastUids, maxHistoryEntries);
    if (partition.prunedEntries.length === 0)
      return;

    for (let index = 0; index < partition.prunedEntries.length; index += 1) {
      const entry = partition.prunedEntries[index];
      if (entry && entry.live)
        source.expire(entry.uid);
    }
    publishEntries(partition.keptEntries);

    const removedUids = partition.prunedEntries.filter(entry => !!entry).map(entry => entry.uid);
    const nextToastUids = StorePolicy.removeUids(internalToastUids, removedUids);
    if (nextToastUids !== internalToastUids)
      publishToastUids(nextToastUids);
  }

  function prune(): void {
    pruneHistory();
  }

  Connections {
    target: root.source
    function onReceived(uid, lastGeneration) { root.accept(uid, lastGeneration); }
    function onChanged(uid) { root.synchronize(uid); }
    function onClosed(uid) { root.markClosed(uid); }
  }
}
