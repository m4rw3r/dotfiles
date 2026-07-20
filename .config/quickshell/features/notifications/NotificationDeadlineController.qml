pragma ComponentBehavior: Bound

import QtQuick
import "policies/NotificationDeadlinePolicy.js" as DeadlinePolicy

Item {
  id: root

  required property NotificationStore store
  readonly property bool scheduled: deadlineTimer.running
  property bool processing: false

  function reschedule(): void {
    if (processing)
      return;
    const now = Date.now();
    const deadline = DeadlinePolicy.nextDeadline(store.entries, store.toastUids, now);
    if (deadline <= 0) {
      deadlineTimer.stop();
      return;
    }
    deadlineTimer.interval = Math.max(1, deadline - now);
    deadlineTimer.restart();
  }

  function processDue(): void {
    processing = true;
    const due = DeadlinePolicy.dueDeadlines(store.entries, store.toastUids, Date.now());
    for (let index = 0; index < due.toastUids.length; index += 1)
      store.dismissToast(due.toastUids[index]);
    for (let index = 0; index < due.notificationUids.length; index += 1)
      store.expireNotification(due.notificationUids[index]);
    processing = false;
    reschedule();
  }

  Component.onCompleted: reschedule()

  Connections {
    target: root.store
    function onRevisionChanged() { root.reschedule(); }
  }

  Timer {
    id: deadlineTimer
    repeat: false
    onTriggered: root.processDue()
  }
}
