pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import "policies/NotificationPolicy.js" as NotificationPolicy

Item {
  id: root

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

  property int nextUid: 1
  property var liveNotifications: ({})
  property var notificationWatchers: ({})
  property var pendingChanges: ({})
  property bool changeFlushScheduled: false

  signal received(int uid, bool lastGeneration)
  signal changed(int uid)
  signal closed(int uid)

  Component {
    id: watcherComponent

    Connections {
      id: watcher

      required property int uid
      required property NotificationLiveSource sourceController
      required property var notification
      target: notification
      ignoreUnknownSignals: true

      function queueChange(): void { sourceController.queueChanged(uid); }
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
      function onClosed() { sourceController.handleClosed(uid); }
    }
  }

  function bounded(value: var, limit: int): string {
    return NotificationPolicy.boundedText(value, limit);
  }

  function integerHint(hints: var, name: string): int {
    if (!hints || name === "")
      return 0;
    const value = Number(hints[name]);
    return Number.isInteger(value) && value > 0 ? value : 0;
  }

  function stringHint(hints: var, name: string, limit: int): string {
    if (!hints || name === "")
      return "";
    const value = hints[name];
    return typeof value === "string" ? value.slice(0, limit) : "";
  }

  function notificationForUid(uid: int): var {
    return liveNotifications[String(uid)] || null;
  }

  function snapshot(uid: int, previousSnapshot: var): var {
    const notification = notificationForUid(uid);
    if (!notification)
      return null;

    const now = Date.now();
    const receivedAt = previousSnapshot ? previousSnapshot.receivedAt : now;
    const expireTimeout = Number(notification.expireTimeout || 0);
    const transient = !!notification.transient;
    const critical = notification.urgency === NotificationUrgency.Critical;
    const deadlines = NotificationPolicy.deadlines(
      now, expireTimeout, critical, transient,
      defaultToastTimeoutMs, minimumToastTimeoutMs, maximumToastTimeoutMs);
    const toastPaused = !!previousSnapshot && Number(previousSnapshot.toastPausedRemainingMs || 0) > 0;
    const pausedRemaining = toastPaused && deadlines.toastExpiresAt > 0
      ? Math.max(1, deadlines.toastExpiresAt - now) : 0;
    const rawActions = notification.actions || [];
    const actions = NotificationPolicy.actionDescriptors(rawActions, maxActions, maximumActionLabelLength);
    const primaryIndex = NotificationPolicy.primaryActionIndex(rawActions);
    const rawPrimaryLabel = NotificationPolicy.primaryActionText(rawActions, maximumActionLabelLength);
    const primaryLabel = rawPrimaryLabel.length > 14 ? "Open" : rawPrimaryLabel;

    return {
      uid,
      live: true,
      unread: previousSnapshot ? !!previousSnapshot.unread : !notification.lastGeneration,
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
      niriWindowId: integerHint(notification.hints, "x-niri-window-id"),
      receivedAt,
      toastExpiresAt: toastPaused ? 0 : deadlines.toastExpiresAt,
      notificationExpiresAt: deadlines.notificationExpiresAt,
      toastPausedRemainingMs: pausedRemaining,
      primaryActionIndex: primaryIndex >= 0 && primaryIndex < maxActions ? primaryIndex : -1,
      primaryActionLabel: primaryIndex >= 0 && primaryIndex < maxActions ? primaryLabel : "",
      actions
    };
  }

  function isLive(uid: int): bool {
    return notificationForUid(uid) !== null;
  }

  function invokeAction(uid: int, actionIndex: int): bool {
    const notification = notificationForUid(uid);
    const index = Number(actionIndex);
    const actions = notification ? notification.actions : null;
    if (!actions || !Number.isInteger(index) || index < 0 || index >= actions.length || index >= maxActions)
      return false;
    actions[index].invoke();
    return true;
  }

  function dismiss(uid: int): bool {
    const notification = notificationForUid(uid);
    if (!notification)
      return false;
    detach(uid);
    notification.dismiss();
    return true;
  }

  function expire(uid: int): bool {
    const notification = notificationForUid(uid);
    if (!notification)
      return false;
    detach(uid);
    notification.expire();
    return true;
  }

  function detach(uid: int): void {
    const key = String(uid);
    const watcher = notificationWatchers[key];
    const nextNotifications = Object.assign({}, liveNotifications);
    const nextWatchers = Object.assign({}, notificationWatchers);
    const nextPending = Object.assign({}, pendingChanges);
    delete nextNotifications[key];
    delete nextWatchers[key];
    delete nextPending[key];
    liveNotifications = nextNotifications;
    notificationWatchers = nextWatchers;
    pendingChanges = nextPending;
    if (watcher)
      watcher.destroy();
  }

  function queueChanged(uid: int): void {
    if (!isLive(uid))
      return;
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
    const pending = pendingChanges;
    pendingChanges = {};
    const keys = Object.keys(pending);
    for (let index = 0; index < keys.length; index += 1) {
      const uid = Number(keys[index]);
      if (isLive(uid))
        changed(uid);
    }
  }

  function handleClosed(uid: int): void {
    if (!isLive(uid))
      return;
    detach(uid);
    closed(uid);
  }

  function acceptNotification(notification: var): void {
    if (!notification)
      return;
    notification.tracked = true;
    const uid = nextUid++;
    const key = String(uid);
    const watcher = watcherComponent.createObject(root, {
      uid,
      sourceController: root,
      notification
    });
    const nextNotifications = Object.assign({}, liveNotifications);
    const nextWatchers = Object.assign({}, notificationWatchers);
    nextNotifications[key] = notification;
    if (watcher)
      nextWatchers[key] = watcher;
    liveNotifications = nextNotifications;
    notificationWatchers = nextWatchers;
    received(uid, !!notification.lastGeneration);
  }

  NotificationServer {
    persistenceSupported: true
    actionsSupported: true
    imageSupported: true
    keepOnReload: true
    onNotification: notification => root.acceptNotification(notification)
  }
}
