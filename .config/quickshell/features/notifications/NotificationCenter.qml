pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import "policies/NotificationPresentationPolicy.js" as PresentationPolicy

Item {
  id: root

  property bool notificationServerEnabled: true
  readonly property var entries: repository.entries
  readonly property var groupedEntries: PresentationPolicy.buildGroups(entries, NotificationUrgency.Critical)
  readonly property var toastUids: repository.toastUids
  readonly property int revision: repository.revision
  readonly property int unreadCount: PresentationPolicy.countUnread(entries)
  readonly property int criticalUnreadCount: PresentationPolicy.countCriticalUnread(entries, NotificationUrgency.Critical)
  readonly property bool hasUnread: unreadCount > 0
  readonly property bool hasCriticalUnread: criticalUnreadCount > 0
  readonly property var latestEntry: entries.length > 0 ? entries[0] : null
  readonly property var latestUnreadEntry: PresentationPolicy.firstUnread(entries)
  readonly property var footerEntry: hasUnread ? latestUnreadEntry : latestEntry
  readonly property int trackedCount: entries.length

  function entryForUid(uid: int): var {
    return repository.entryForUid(uid);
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
    return repository.toastRemainingMs(entry);
  }

  function entryHasFocusTarget(entry: var): bool {
    return PresentationPolicy.entryHasFocusTarget(entry);
  }

  function markAllRead(): void {
    repository.markAllRead();
  }

  function dismissToast(uid: int, generation: int): void {
    repository.dismissToast(uid, generation);
  }

  function pauseToast(uid: int, generation: int): void {
    repository.pauseToast(uid, generation);
  }

  function resumeToast(uid: int, generation: int): void {
    repository.resumeToast(uid, generation);
  }

  function activateEntry(uid: int, generation: int): void {
    const entry = entryForUid(uid);
    if (!entry || entry.generation !== generation)
      return;
    if (entryHasFocusTarget(entry)) {
      activation.request(uid, generation, entry.niriWindowId, false);
      return;
    }
    invokePrimaryAction(uid, generation);
  }

  function activateAndForgetEntry(uid: int, generation: int): void {
    const entry = entryForUid(uid);
    if (!entry || entry.generation !== generation)
      return;
    if (entryHasFocusTarget(entry)) {
      activation.request(uid, generation, entry.niriWindowId, true);
      return;
    }
    invokePrimaryAction(uid, generation);
  }

  function invokePrimaryFallback(uid: int, generation: int): bool {
    const entry = entryForUid(uid);
    const action = PresentationPolicy.primaryAction(entry);
    if (!entry || !entry.live || entry.generation !== generation || !action)
      return false;
    return invokeAction(uid, generation, action.index);
  }

  function invokePrimaryAction(uid: int, generation: int): void {
    const entry = entryForUid(uid);
    const action = PresentationPolicy.primaryAction(entry);
    if (!entry || !entry.live || entry.generation !== generation || !action)
      return;
    invokeAction(uid, generation, action.index);
  }

  function invokeAction(uid: int, generation: int, actionIndex: int): bool {
    return repository.invokeAction(uid, generation, actionIndex);
  }

  function closeLive(uid: int, generation: int): void {
    repository.closeLive(uid, generation);
  }

  function forgetEntry(uid: int, generation: int): void {
    repository.forgetEntry(uid, generation);
  }

  function forgetGroup(groupKey: string): void {
    repository.forgetGroup(groupKey);
  }

  function clearEntries(): void {
    repository.clearEntries();
  }

  NotificationRepository {
    id: repository
    notificationServerEnabled: root.notificationServerEnabled
    onSoundRequested: sound.play()
  }

  NotificationDeadlineController {
    repository: repository
  }

  NotificationActivationController {
    id: activation
    repository: repository
    onFocusSucceeded: (uid, generation) => {
      repository.markReadIfCurrent(uid, generation);
      repository.dismissToast(uid, generation);
    }
    onPrimaryFallbackRequested: (uid, generation) => {
      if (root.invokePrimaryFallback(uid, generation))
        activation.preserveActiveEntry(uid, generation);
    }
    onRequestFinished: (uid, generation, forgetAfterActivation) => {
      if (forgetAfterActivation)
        root.forgetEntry(uid, generation);
    }
  }

  NotificationSoundController {
    id: sound
    soundPath: "/usr/share/sounds/freedesktop/stereo/message.oga"
  }
}
