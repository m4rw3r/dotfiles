import QtQuick
import QtTest
import "../features/notifications/policies/NotificationDeadlinePolicy.js" as DeadlinePolicy

TestCase {
  name: "NotificationDeadlinePolicy"
  readonly property double now: 10000

  function entry(uid, values) {
    return Object.assign({
      uid,
      generation: uid + 10,
      live: true,
      toastExpiresAt: 0,
      notificationExpiresAt: 0,
      toastPausedRemainingMs: 0
    }, values || {});
  }

  function test_noDeadlines() {
    compare(DeadlinePolicy.nextDeadline([], [], now), 0);
    compare(DeadlinePolicy.nextDeadline([entry(1)], [1], now), 0);
    compare(DeadlinePolicy.dueDeadlines([entry(1)], [1], now), { toastDeadlines: [], notificationDeadlines: [] });
  }

  function test_minimumVisibleDeadline() {
    const entries = [
      entry(1, { toastExpiresAt: 10400, notificationExpiresAt: 10800 }),
      entry(2, { toastExpiresAt: 10200, notificationExpiresAt: 10900 })
    ];
    compare(DeadlinePolicy.nextDeadline(entries, [1, 2], now), 10200);
  }

  function test_hiddenToastIgnored() {
    const entries = [entry(1, { toastExpiresAt: 10100, notificationExpiresAt: 10500 })];
    compare(DeadlinePolicy.nextDeadline(entries, [], now), 10500);
    compare(DeadlinePolicy.dueDeadlines(entries, [], 10200).toastDeadlines, []);
  }

  function test_pausedToastKeepsProtocolDeadline() {
    const entries = [entry(1, {
      toastExpiresAt: 10001,
      toastPausedRemainingMs: 800,
      notificationExpiresAt: 10300
    })];
    compare(DeadlinePolicy.nextDeadline(entries, [1], now), 10300);
    const due = DeadlinePolicy.dueDeadlines(entries, [1], 10400);
    compare(due.toastDeadlines, []);
    compare(due.notificationDeadlines, [{ uid: 1, generation: 11, deadline: 10300 }]);
  }

  function test_simultaneousDueOrdering() {
    const entries = [
      entry(9, { toastExpiresAt: 9900, notificationExpiresAt: 10000 }),
      entry(4, { toastExpiresAt: 10000, notificationExpiresAt: 9999 }),
      entry(7, { toastExpiresAt: 9998, notificationExpiresAt: 0 })
    ];
    const due = DeadlinePolicy.dueDeadlines(entries, [7, 4, 9], now);
    compare(due.toastDeadlines, [
      { uid: 9, generation: 19, deadline: 9900 },
      { uid: 4, generation: 14, deadline: 10000 },
      { uid: 7, generation: 17, deadline: 9998 }
    ]);
    compare(due.notificationDeadlines, [
      { uid: 9, generation: 19, deadline: 10000 },
      { uid: 4, generation: 14, deadline: 9999 }
    ]);
  }

  function test_overdueSchedulesImmediateWake() {
    compare(DeadlinePolicy.nextDeadline([entry(1, { notificationExpiresAt: 9000 })], [], now), now + 1);
  }

  function test_closedEntriesIgnored() {
    const entries = [
      entry(1, { live: false, toastExpiresAt: 9000, notificationExpiresAt: 11000 }),
      entry(2, { live: false, toastExpiresAt: 12000, notificationExpiresAt: 8000 })
    ];
    compare(DeadlinePolicy.nextDeadline(entries, [1, 2], now), 0);
    const due = DeadlinePolicy.dueDeadlines(entries, [1, 2], now);
    compare(due.toastDeadlines, []);
    compare(due.notificationDeadlines, []);
  }
}
