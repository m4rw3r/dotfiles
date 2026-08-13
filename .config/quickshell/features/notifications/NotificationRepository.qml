pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import "policies/NotificationPolicy.js" as NotificationPolicy
import "policies/NotificationPresentationPolicy.js" as PresentationPolicy
import "policies/NotificationStorePolicy.js" as StorePolicy

Item {
  id: root

  property bool notificationServerEnabled: true
  property int maxToasts: 3
  property int maxHistoryEntries: 80
  property int maxLiveNotifications: 80
  property int maxActions: 12
  property int maximumAppNameLength: 128
  property int maximumDesktopEntryLength: 256
  property int maximumAppIconLength: 512
  property int maximumCategoryLength: 1024
  property int maximumSummaryLength: 512
  property int maximumBodyLength: 4096
  property int maximumActionLabelLength: 20
  property int maximumImageSourceLength: 2048
  property real defaultToastTimeoutMs: 6500
  property int minimumToastTimeoutMs: 3500
  property int maximumToastTimeoutMs: 12000

  readonly property var entries: internalState.entries
  readonly property var allEntries: internalState.entries
  readonly property var toastUids: internalState.toastUids
  readonly property int revision: internalState.revision

  property var internalState: ({ entries: [], toastUids: [], revision: 0 })
  property int nextUid: 1
  property var sessions: ({})
  property var pendingChanges: ({})
  property bool changeFlushScheduled: false

  signal soundRequested()

  Component {
    id: watcherComponent

    Connections {
      id: watcher

      required property int uid
      required property NotificationRepository repository
      required property var notification
      target: notification
      ignoreUnknownSignals: true

      function queueChange(): void { repository.queueChanged(uid, notification); }
      function onExpireTimeoutChanged() { queueChange(); }
      function onAppNameChanged() { queueChange(); }
      function onAppIconChanged() { queueChange(); }
      function onSummaryChanged() { queueChange(); }
      function onBodyChanged() { queueChange(); }
      function onUrgencyChanged() { queueChange(); }
      function onActionsChanged() { queueChange(); }
      function onResidentChanged() { queueChange(); }
      function onTransientChanged() { queueChange(); }
      function onDesktopEntryChanged() { queueChange(); }
      function onImageChanged() { queueChange(); }
      function onHintsChanged() { queueChange(); }
      function onClosed() { repository.handleClosed(uid, notification); }
    }
  }

  function bounded(value: var, limit: int): string {
    return NotificationPolicy.boundedText(value, limit);
  }

  function positiveIntegerHint(hints: var, name: string): string {
    if (!hints || name === "")
      return "";
    const value = String(hints[name] === undefined ? "" : hints[name]).trim();
    if (!/^[1-9][0-9]*$/.test(value))
      return "";
    const numeric = Number(value);
    return Number.isSafeInteger(numeric) && numeric > 0 ? String(numeric) : "";
  }

  function stringHint(hints: var, name: string, limit: int): string {
    if (!hints || name === "")
      return "";
    const value = hints[name];
    return typeof value === "string" ? value.slice(0, limit) : "";
  }

  function notificationValue(notification: var, name: string, fallback: var): var {
    const value = notification[name];
    if (value !== undefined)
      return value;
    const fixtureValues = notification.fixtureValues;
    return fixtureValues && fixtureValues[name] !== undefined ? fixtureValues[name] : fallback;
  }

  function sessionForUid(uid: int): var {
    return sessions[String(uid)] || null;
  }

  function entryForUid(uid: int): var {
    for (let index = 0; index < internalState.entries.length; index += 1) {
      const entry = internalState.entries[index];
      if (entry && entry.uid === uid)
        return entry;
    }
    return null;
  }

  function isCurrent(uid: int, generation: int): bool {
    const session = sessionForUid(uid);
    return !!session && !session.dirty && session.generation === generation;
  }

  function matchesLiveGeneration(uid: int, generation: int, windowId: string): bool {
    const entry = entryForUid(uid);
    return isCurrent(uid, generation) && !!entry && entry.live
      && entry.generation === generation && entry.niriWindowId === windowId;
  }

  function matchesActivationTarget(uid: int, generation: int, windowId: string): bool {
    const entry = entryForUid(uid);
    if (!entry || entry.generation !== generation || entry.niriWindowId !== windowId)
      return false;
    return !entry.live || isCurrent(uid, generation);
  }

  function recordMatches(uid: int, generation: int): bool {
    const entry = entryForUid(uid);
    return !!entry && entry.generation === generation
      && (!entry.live || isCurrent(uid, generation));
  }

  function snapshot(uid: int, previous: var): var {
    const session = sessionForUid(uid);
    if (!session)
      return null;
    const notification = session.notification;
    const now = Date.now();
    const receivedAt = previous ? previous.receivedAt : now;
    const expireTimeout = Number(notification.expireTimeout || 0);
    const transient = !!notificationValue(notification, "transient", false);
    const critical = notification.urgency === NotificationUrgency.Critical;
    const deadlines = NotificationPolicy.deadlines(
      now, expireTimeout, critical, transient,
      defaultToastTimeoutMs, minimumToastTimeoutMs, maximumToastTimeoutMs);
    const toastPaused = !!previous && Number(previous.toastPausedRemainingMs || 0) > 0;
    const pausedRemaining = toastPaused && deadlines.toastExpiresAt > 0
      ? Math.max(1, deadlines.toastExpiresAt - now) : 0;
    const rawActions = notification.actions || [];

    return {
      uid,
      generation: session.generation,
      protocolId: Number(notification.id || 0),
      live: true,
      unread: previous ? !!previous.unread : !notification.lastGeneration,
      resident: !!notification.resident,
      transient,
      urgency: notification.urgency,
      appName: bounded(notification.appName, maximumAppNameLength),
      desktopEntry: bounded(notification.desktopEntry, maximumDesktopEntryLength),
      appIcon: bounded(notification.appIcon, maximumAppIconLength),
      summary: bounded(notification.summary, maximumSummaryLength),
      body: bounded(notification.body, maximumBodyLength),
      image: NotificationPolicy.safeImageSource(notification.image, maximumImageSourceLength),
      category: stringHint(notification.hints, "category", maximumCategoryLength),
      niriWindowId: positiveIntegerHint(notification.hints, "x-niri-window-id"),
      receivedAt,
      updatedAt: now,
      expireTimeout,
      lastGeneration: !!notification.lastGeneration,
      toastExpiresAt: toastPaused ? 0 : deadlines.toastExpiresAt,
      notificationExpiresAt: deadlines.notificationExpiresAt,
      toastPausedRemainingMs: pausedRemaining,
      actions: NotificationPolicy.actionDescriptors(rawActions, maxActions, maximumActionLabelLength)
    };
  }

  function publishState(nextEntries: var, nextToastUids: var): void {
    if (nextEntries === internalState.entries && nextToastUids === internalState.toastUids)
      return;
    internalState = {
      entries: nextEntries,
      toastUids: nextToastUids,
      revision: internalState.revision + 1
    };
  }

  function detachSession(uid: int, expectedNotification: var): var {
    const key = String(uid);
    const session = sessions[key];
    if (!session || (expectedNotification && session.notification !== expectedNotification))
      return null;
    const nextSessions = Object.assign({}, sessions);
    const nextPending = Object.assign({}, pendingChanges);
    delete nextSessions[key];
    delete nextPending[key];
    sessions = nextSessions;
    pendingChanges = nextPending;
    if (session.watcher)
      session.watcher.destroy();
    return session.notification;
  }

  function synchronizePendingEntries(entries: var): var {
    const pending = pendingChanges;
    pendingChanges = {};
    const keys = Object.keys(pending);
    let synchronized = entries;
    for (let index = 0; index < keys.length; index += 1) {
      const uid = Number(keys[index]);
      const session = sessionForUid(uid);
      let previous = null;
      for (let entryIndex = 0; entryIndex < synchronized.length; entryIndex += 1) {
        if (synchronized[entryIndex] && synchronized[entryIndex].uid === uid) {
          previous = synchronized[entryIndex];
          break;
        }
      }
      if (!session || !session.dirty || !previous || !previous.live)
        continue;
      const replacement = snapshot(uid, previous);
      session.dirty = false;
      if (!replacement)
        continue;
      const result = StorePolicy.updateByUid(synchronized, uid, function () { return replacement; });
      synchronized = result.entries;
    }
    return synchronized;
  }

  function finalizeState(nextEntries: var, nextToastUids: var, requestedExpirations: var,
      enforceLiveLimit: bool, pruneHistory: bool): void {
    let entries = synchronizePendingEntries(nextEntries);
    let toastUids = nextToastUids;
    const notificationsToExpire = [];
    const expiring = {};

    function expireEntry(entry): void {
      if (!entry || !entry.live || !root.isCurrent(entry.uid, entry.generation))
        return;
      const uid = entry.uid;
      const key = String(uid);
      if (expiring[key])
        return;
      const notification = root.detachSession(uid, null);
      if (!notification)
        return;
      expiring[key] = true;
      notificationsToExpire.push(notification);
      const result = StorePolicy.updateByUid(entries, uid, StorePolicy.closeEntry);
      entries = result.entries;
      toastUids = StorePolicy.removeUids(toastUids, [uid]);
    }

    const initialExpirations = requestedExpirations || [];
    for (let index = 0; index < initialExpirations.length; index += 1) {
      const uid = Number(initialExpirations[index]);
      const entry = entries.find(candidate => candidate && candidate.uid === uid);
      if (entry && entry.transient)
        expireEntry(entry);
    }

    if (enforceLiveLimit) {
      const liveEntries = entries.filter(entry => entry && entry.live && root.sessionForUid(entry.uid));
      let excess = liveEntries.length - root.maxLiveNotifications;
      if (excess > 0) {
        const reversed = liveEntries.slice().reverse();
        const candidates = reversed.filter(entry => entry.urgency !== NotificationUrgency.Critical)
          .concat(reversed.filter(entry => entry.urgency === NotificationUrgency.Critical));
        for (let index = 0; index < candidates.length && excess > 0; index += 1) {
          expireEntry(candidates[index]);
          excess -= 1;
        }
      }
    }

    if (pruneHistory) {
      const partition = StorePolicy.partitionForRetention(entries, toastUids, maxHistoryEntries);
      for (let index = 0; index < partition.prunedEntries.length; index += 1) {
        const entry = partition.prunedEntries[index];
        expireEntry(entry);
      }
      entries = partition.keptEntries;
      const removedUids = partition.prunedEntries.filter(entry => !!entry).map(entry => entry.uid);
      toastUids = StorePolicy.removeUids(toastUids, removedUids);
    }

    const retained = {};
    for (let index = 0; index < entries.length; index += 1)
      retained[String(entries[index].uid)] = !!entries[index].live;
    const validToasts = toastUids.filter(uid => retained[String(uid)] && root.sessionForUid(uid));
    if (validToasts.length !== toastUids.length)
      toastUids = validToasts;

    publishState(entries, toastUids);
    for (let index = 0; index < notificationsToExpire.length; index += 1)
      notificationsToExpire[index].expire();
  }

  function acceptNotification(notification: var): int {
    if (!notification)
      return -1;
    notification.tracked = true;
    const uid = nextUid++;
    const key = String(uid);
    const session = {
      notification,
      watcher: null,
      generation: 1,
      dirty: false
    };
    const nextSessions = Object.assign({}, sessions);
    nextSessions[key] = session;
    sessions = nextSessions;
    const watcher = watcherComponent.createObject(root, {
      uid,
      repository: root,
      notification
    });
    if (!watcher) {
      detachSession(uid, notification);
      notification.tracked = false;
      return -1;
    }
    session.watcher = watcher;

    const entry = snapshot(uid, null);
    if (!entry) {
      detachSession(uid, notification);
      notification.tracked = false;
      return -1;
    }
    const nextEntries = internalState.entries.slice();
    nextEntries.unshift(entry);
    let nextToastUids = internalState.toastUids;
    const evictedUids = [];
    if (!notification.lastGeneration) {
      nextToastUids = StorePolicy.removeUids(nextToastUids, [uid]).slice();
      nextToastUids.unshift(uid);
      if (nextToastUids.length > maxToasts) {
        const overflowUids = nextToastUids.slice(maxToasts);
        nextToastUids.length = maxToasts;
        for (let index = 0; index < overflowUids.length; index += 1)
          evictedUids.push(overflowUids[index]);
      }
    }
    finalizeState(nextEntries, nextToastUids, evictedUids, true, true);
    if (!notification.lastGeneration)
      soundRequested();
    return uid;
  }

  function queueChanged(uid: int, notification: var): void {
    const session = sessionForUid(uid);
    if (!session || session.notification !== notification)
      return;
    if (!session.dirty) {
      session.generation += 1;
      session.dirty = true;
    }
    const nextPending = Object.assign({}, pendingChanges);
    nextPending[String(uid)] = true;
    pendingChanges = nextPending;
    if (changeFlushScheduled)
      return;
    changeFlushScheduled = true;
    Qt.callLater(root.flushChanges);
  }

  function flushChanges(): void {
    changeFlushScheduled = false;
    finalizeState(internalState.entries, internalState.toastUids, [], true, true);
  }

  function handleClosed(uid: int, notification: var): void {
    const session = sessionForUid(uid);
    if (!session || session.notification !== notification)
      return;
    const previous = entryForUid(uid);
    const latest = previous ? snapshot(uid, previous) : null;
    detachSession(uid, notification);
    let nextEntries = internalState.entries;
    if (latest) {
      const result = StorePolicy.updateByUid(nextEntries, uid, function () {
        return StorePolicy.closeEntry(latest);
      });
      nextEntries = result.entries;
    }
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    finalizeState(nextEntries, nextToasts, [], false, true);
  }

  function markReadIfCurrent(uid: int, generation: int): bool {
    if (!recordMatches(uid, generation))
      return false;
    const result = StorePolicy.updateByUid(internalState.entries, uid, function (entry) {
      return entry.unread ? Object.assign({}, entry, { unread: false }) : entry;
    });
    publishState(result.entries, internalState.toastUids);
    return true;
  }

  function markAllRead(): void {
    let changed = false;
    const nextEntries = internalState.entries.map(function (entry) {
      if (!entry || !entry.unread)
        return entry;
      changed = true;
      return Object.assign({}, entry, { unread: false });
    });
    if (changed)
      publishState(nextEntries, internalState.toastUids);
  }

  function dismissToast(uid: int, generation: int): bool {
    if (!isCurrent(uid, generation))
      return false;
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    if (nextToasts === internalState.toastUids)
      return false;
    finalizeState(internalState.entries, nextToasts, [], false, true);
    return true;
  }

  function dismissToastIfCurrent(uid: int, generation: int, expectedDeadline: real): bool {
    const entry = entryForUid(uid);
    if (!entry || entry.toastExpiresAt !== expectedDeadline
        || Number(entry.toastPausedRemainingMs || 0) > 0)
      return false;
    return dismissToast(uid, generation);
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

  function pauseToast(uid: int, generation: int): void {
    const current = entryForUid(uid);
    if (!isCurrent(uid, generation) || !current || Number(current.toastExpiresAt || 0) <= 0
        || Number(current.toastPausedRemainingMs || 0) > 0)
      return;
    const result = StorePolicy.updateByUid(internalState.entries, uid, function (entry) {
      return Object.assign({}, entry, {
        toastPausedRemainingMs: Math.max(1, root.toastRemainingMs(entry)),
        toastExpiresAt: 0
      });
    });
    publishState(result.entries, internalState.toastUids);
  }

  function resumeToast(uid: int, generation: int): void {
    const current = entryForUid(uid);
    const remaining = Number(current && current.toastPausedRemainingMs || 0);
    if (!isCurrent(uid, generation) || !current || remaining <= 0)
      return;
    const result = StorePolicy.updateByUid(internalState.entries, uid, function (entry) {
      return Object.assign({}, entry, {
        toastPausedRemainingMs: 0,
        toastExpiresAt: Date.now() + remaining
      });
    });
    publishState(result.entries, internalState.toastUids);
  }

  function invokeAction(uid: int, generation: int, actionIndex: int): bool {
    if (!isCurrent(uid, generation))
      return false;
    const session = sessionForUid(uid);
    const entry = entryForUid(uid);
    const index = Number(actionIndex);
    const actions = session ? session.notification.actions : null;
    if (!entry || !entry.live || !actions || !Number.isInteger(index)
        || index < 0 || index >= actions.length || index >= maxActions)
      return false;

    const notification = session.notification;
    const action = actions[index];
    const resident = !!notification.resident;
    let nextEntries;
    if (resident) {
      const result = StorePolicy.updateByUid(internalState.entries, uid, function (current) {
        return current.unread ? Object.assign({}, current, { unread: false }) : current;
      });
      nextEntries = result.entries;
    } else {
      detachSession(uid, notification);
      nextEntries = internalState.entries.filter(current => current && current.uid !== uid);
    }
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    publishState(nextEntries, nextToasts);
    action.invoke();
    if (resident)
      finalizeState(internalState.entries, internalState.toastUids, [], false, true);
    return true;
  }

  function closeLive(uid: int, generation: int): bool {
    if (!isCurrent(uid, generation))
      return false;
    const notification = detachSession(uid, null);
    if (!notification)
      return false;
    const result = StorePolicy.updateByUid(internalState.entries, uid, StorePolicy.closeEntry);
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    finalizeState(result.entries, nextToasts, [], false, true);
    notification.dismiss();
    return true;
  }

  function expireNotificationIfCurrent(uid: int, generation: int, expectedDeadline: real): bool {
    const entry = entryForUid(uid);
    if (!isCurrent(uid, generation) || !entry || entry.notificationExpiresAt !== expectedDeadline)
      return false;
    const notification = detachSession(uid, null);
    if (!notification)
      return false;
    const result = StorePolicy.updateByUid(internalState.entries, uid, StorePolicy.closeEntry);
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    finalizeState(result.entries, nextToasts, [], false, true);
    notification.expire();
    return true;
  }

  function forgetEntry(uid: int, generation: int): bool {
    if (!recordMatches(uid, generation))
      return false;
    const notification = detachSession(uid, null);
    const nextEntries = internalState.entries.filter(entry => entry && entry.uid !== uid);
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, [uid]);
    publishState(nextEntries, nextToasts);
    if (notification)
      notification.dismiss();
    return true;
  }

  function forgetGroup(groupKey: string): void {
    if (groupKey === "")
      return;
    if (Object.keys(pendingChanges).length > 0)
      flushChanges();
    const removedUids = [];
    const nextEntries = [];
    const notifications = [];
    for (let index = 0; index < internalState.entries.length; index += 1) {
      const entry = internalState.entries[index];
      if (PresentationPolicy.sourceKey(entry) === groupKey) {
        removedUids.push(entry.uid);
        const notification = detachSession(entry.uid, null);
        if (notification)
          notifications.push(notification);
      } else {
        nextEntries.push(entry);
      }
    }
    if (removedUids.length === 0)
      return;
    const nextToasts = StorePolicy.removeUids(internalState.toastUids, removedUids);
    publishState(nextEntries, nextToasts);
    for (let index = 0; index < notifications.length; index += 1)
      notifications[index].dismiss();
  }

  function clearEntries(): void {
    const notifications = [];
    const keys = Object.keys(sessions);
    for (let index = 0; index < keys.length; index += 1) {
      const notification = detachSession(Number(keys[index]), null);
      if (notification)
        notifications.push(notification);
    }
    publishState([], []);
    for (let index = 0; index < notifications.length; index += 1)
      notifications[index].dismiss();
  }

  Loader {
    active: root.notificationServerEnabled

    sourceComponent: Component {
      NotificationServer {
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        keepOnReload: true
        onNotification: notification => root.acceptNotification(notification)
      }
    }
  }
}
