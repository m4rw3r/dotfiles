pragma ComponentBehavior: Bound

import QtQuick
import "policies/NotificationDeadlinePolicy.js" as DeadlinePolicy

Item {
  id: root

  required property NotificationRepository repository
  readonly property bool scheduled: deadlineTimer.running
  property bool processing: false

  function reschedule(): void {
    if (processing)
      return;
    const now = Date.now();
    const deadline = DeadlinePolicy.nextDeadline(repository.allEntries, repository.toastUids, now);
    if (deadline <= 0) {
      deadlineTimer.stop();
      return;
    }
    deadlineTimer.interval = Math.max(1, deadline - now);
    deadlineTimer.restart();
  }

  function processDue(): void {
    processing = true;
    try {
      const due = DeadlinePolicy.dueDeadlines(repository.allEntries, repository.toastUids, Date.now());
      for (let index = 0; index < due.toastDeadlines.length; index += 1) {
        const deadline = due.toastDeadlines[index];
        repository.dismissToastIfCurrent(deadline.uid, deadline.generation, deadline.deadline);
      }
      for (let index = 0; index < due.notificationDeadlines.length; index += 1) {
        const deadline = due.notificationDeadlines[index];
        repository.expireNotificationIfCurrent(deadline.uid, deadline.generation, deadline.deadline);
      }
    } finally {
      processing = false;
      reschedule();
    }
  }

  Component.onCompleted: reschedule()

  Connections {
    target: root.repository
    function onRevisionChanged() { root.reschedule(); }
  }

  Timer {
    id: deadlineTimer
    repeat: false
    onTriggered: root.processDue()
  }
}
