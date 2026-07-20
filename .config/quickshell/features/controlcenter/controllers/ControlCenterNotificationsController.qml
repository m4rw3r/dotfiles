pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter as ControlCenterFeature
import qs.features.notifications as NotificationsFeature
import "../../notifications/policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Item {
  id: root

  required property NotificationsFeature.NotificationCenter center
  required property ControlCenterFeature.ControlCenterState persistentState
  required property bool open
  readonly property int revision: center.revision
  readonly property int notificationCount: center.trackedCount
  readonly property int unreadCount: center.unreadCount
  readonly property int criticalUnreadCount: center.criticalUnreadCount
  readonly property bool hasUnread: center.hasUnread
  readonly property bool hasCriticalUnread: center.hasCriticalUnread
  readonly property var groups: center.groupedEntries
  readonly property var footerEntry: center.footerEntry
  readonly property bool readyToUnload: !readTimer.running
  readonly property var expandedGroups: persistentState.expandedNotificationGroups
  property var expandedActions: ({})

  function appLabel(entry: var): string { return center.appLabel(entry); }
  function summaryLabel(entry: var): string { return center.summaryLabel(entry); }
  function bodyLabel(entry: var): string { return center.bodyLabel(entry); }
  function ageLabel(entry: var): string { return center.ageLabel(entry); }
  function unreadCountLabel(): string { return center.unreadCountLabel(); }
  function actionDescriptors(entry: var): var { return center.actionDescriptors(entry); }
  function primaryActionLabel(entry: var): string { return center.primaryActionLabel(entry); }
  function entryHasFocusTarget(entry: var): bool { return center.entryHasFocusTarget(entry); }

  function synchronizeState(): void {
    const validGroups = {};
    const validActions = {};
    for (let groupIndex = 0; groupIndex < groups.length; groupIndex += 1) {
      const group = groups[groupIndex];
      if (!group)
        continue;
      if (group.key !== undefined)
        validGroups[group.key] = true;
      const entries = group.entries || [];
      for (let entryIndex = 0; entryIndex < entries.length; entryIndex += 1) {
        const uid = Number(entries[entryIndex] && entries[entryIndex].uid);
        if (Number.isFinite(uid) && uid >= 0)
          validActions[String(uid)] = true;
      }
    }

    const nextGroups = NotificationHistoryPolicy.pruneBooleanState(expandedGroups, validGroups);
    if (!NotificationHistoryPolicy.booleanMapsEqual(expandedGroups, nextGroups))
      persistentState.setExpandedNotificationGroups(nextGroups);
    const nextActions = NotificationHistoryPolicy.pruneBooleanState(expandedActions, validActions);
    if (!NotificationHistoryPolicy.booleanMapsEqual(expandedActions, nextActions))
      expandedActions = nextActions;
  }

  function isGroupExpanded(groupKey: string): bool { return !!expandedGroups[groupKey]; }

  function toggleGroup(groupKey: string): void {
    const state = Object.assign({}, expandedGroups);
    state[groupKey] = !state[groupKey];
    persistentState.setExpandedNotificationGroups(state);
  }

  function clearGroup(groupKey: string): void {
    center.forgetGroup(groupKey);
    const state = Object.assign({}, expandedGroups);
    delete state[groupKey];
    persistentState.setExpandedNotificationGroups(state);
  }

  function isActionExpanded(uid: int): bool {
    return Number.isFinite(uid) && uid >= 0 && !!expandedActions[String(uid)];
  }

  function toggleActionExpanded(uid: int): void {
    if (!Number.isFinite(uid) || uid < 0)
      return;
    const state = Object.assign({}, expandedActions);
    state[String(uid)] = !state[String(uid)];
    expandedActions = state;
  }

  function collapseAction(uid: int): void {
    const key = String(uid);
    if (!Object.prototype.hasOwnProperty.call(expandedActions, key))
      return;
    const state = Object.assign({}, expandedActions);
    delete state[key];
    expandedActions = state;
  }

  function markRead(uid: int): void { center.markRead(uid); }
  function markAllRead(): void { center.markAllRead(); }
  function activateEntry(uid: int): void { center.activateEntry(uid); }
  function invokePrimaryAction(uid: int): void { collapseAction(uid); center.invokePrimaryAction(uid); }
  function invokeAction(uid: int, actionIndex: int): void { collapseAction(uid); center.invokeAction(uid, actionIndex); }
  function closeLive(uid: int): void { collapseAction(uid); center.closeLive(uid); }
  function forgetEntry(uid: int): void { collapseAction(uid); center.forgetEntry(uid); }
  function clearEntries(): void { center.clearEntries(); }

  function prepareForClose(): void {
    readTimer.stop();
  }

  onOpenChanged: {
    synchronizeState();
    if (open && unreadCount > 0)
      readTimer.restart();
    else
      readTimer.stop();
  }

  Connections {
    target: root.center
    function onRevisionChanged() { root.synchronizeState(); }
    function onUnreadCountChanged() {
      if (root.open && root.center.unreadCount > 0)
        readTimer.restart();
      else
        readTimer.stop();
    }
  }

  Timer {
    id: readTimer
    interval: 350
    repeat: false
    onTriggered: {
      if (root.open)
        root.center.markAllRead();
    }
  }
}
