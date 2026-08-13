pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import "policies/NotificationPolicy.js" as NotificationPolicy
import "policies/NotificationPresentationPolicy.js" as PresentationPolicy

Item {
  id: root

  readonly property var entries: store.entries
  readonly property var groupedEntries: PresentationPolicy.buildGroups(entries, NotificationUrgency.Critical)
  readonly property var toastUids: store.toastUids
  readonly property int revision: store.revision
  readonly property int unreadCount: PresentationPolicy.countUnread(entries)
  readonly property int criticalUnreadCount: PresentationPolicy.countCriticalUnread(entries, NotificationUrgency.Critical)
  readonly property bool hasUnread: unreadCount > 0
  readonly property bool hasCriticalUnread: criticalUnreadCount > 0
  readonly property var latestEntry: entries.length > 0 ? entries[0] : null
  readonly property var latestUnreadEntry: PresentationPolicy.firstUnread(entries)
  readonly property var footerEntry: hasUnread ? latestUnreadEntry : latestEntry
  readonly property int trackedCount: entries.length

  function entryForUid(uid: int): var {
    return store.entryForUid(uid);
  }

  function appLabel(entry: var): string {
    return PresentationPolicy.appLabel(entry);
  }

  function summaryLabel(entry: var): string {
    return PresentationPolicy.summaryLabel(entry);
  }

  function bodyLabel(entry: var): string {
    return PresentationPolicy.bodyLabel(entry);
  }

  function ageLabel(entry: var): string {
    return PresentationPolicy.ageLabel(entry, Date.now());
  }

  function unreadCountLabel(): string {
    if (unreadCount <= 0)
      return "";
    return unreadCount === 1 ? "1 unread" : `${unreadCount} unread`;
  }

  function actionDescriptors(entry: var): var {
    return PresentationPolicy.actionDescriptors(entry);
  }

  function primaryActionLabel(entry: var): string {
    return PresentationPolicy.primaryActionLabel(entry);
  }

  function toastRemainingMs(entry: var): real {
    return store.toastRemainingMs(entry);
  }

  function entryHasFocusTarget(entry: var): bool {
    return PresentationPolicy.entryHasFocusTarget(entry);
  }

  function markAllRead(): void {
    store.markAllRead();
  }

  function dismissToast(uid: int): void {
    store.dismissToast(uid);
  }

  function pauseToast(uid: int): void {
    store.pauseToast(uid);
  }

  function resumeToast(uid: int): void {
    store.resumeToast(uid);
  }

  function activateEntry(uid: int): void {
    const entry = entryForUid(uid);
    if (!entry)
      return;
    if (entryHasFocusTarget(entry)) {
      activation.request(uid, Number(entry.niriWindowId || 0), false);
      return;
    }
    invokePrimaryAction(uid);
  }

  function activateAndForgetEntry(uid: int): void {
    const entry = entryForUid(uid);
    if (!entry)
      return;
    if (entryHasFocusTarget(entry)) {
      activation.request(uid, Number(entry.niriWindowId || 0), true);
      return;
    }
    invokePrimaryAction(uid);
  }

  function invokePrimaryFallback(uid: int): bool {
    const entry = entryForUid(uid);
    if (!entry || !entry.live || entry.primaryActionIndex < 0)
      return false;
    return invokeAction(uid, entry.primaryActionIndex);
  }

  function invokePrimaryAction(uid: int): void {
    const entry = entryForUid(uid);
    if (!entry || !entry.live || entry.primaryActionIndex < 0)
      return;
    invokeAction(uid, entry.primaryActionIndex);
  }

  function invokeAction(uid: int, actionIndex: int): bool {
    const entry = entryForUid(uid);
    if (!entry || !entry.live)
      return false;
    store.markRead(uid);
    store.dismissToast(uid, false);
    const invoked = liveSource.invokeAction(uid, actionIndex);
    if (NotificationPolicy.actionInvocationShouldForget(entry, invoked))
      store.forgetEntry(uid);
    else
      store.prune();
    return invoked;
  }

  function closeLive(uid: int): void {
    store.closeLive(uid);
  }

  function forgetEntry(uid: int): void {
    store.forgetEntry(uid);
  }

  function forgetGroup(groupKey: string): void {
    store.forgetGroup(groupKey);
  }

  function clearEntries(): void {
    store.clearEntries();
  }

  NotificationLiveSource {
    id: liveSource
    maxActions: store.maxActions
  }

  NotificationStore {
    id: store
    source: liveSource
    onSoundRequested: sound.play()
  }

  NotificationDeadlineController {
    store: store
  }

  NotificationActivationController {
    id: activation
    store: store
    onFocusSucceeded: uid => {
      store.markRead(uid);
      store.dismissToast(uid);
    }
    onPrimaryFallbackRequested: uid => {
      if (root.invokePrimaryFallback(uid))
        activation.preserveActiveEntry(uid);
    }
    onRequestFinished: (uid, forgetAfterActivation) => {
      if (forgetAfterActivation)
        root.forgetEntry(uid);
    }
  }

  NotificationSoundController {
    id: sound
    soundPath: "/usr/share/sounds/freedesktop/stereo/message.oga"
  }
}
