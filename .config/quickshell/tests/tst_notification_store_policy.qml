import QtQuick
import QtTest
import "../features/notifications/policies/NotificationPolicy.js" as NotificationPolicy
import "../features/notifications/policies/NotificationStorePolicy.js" as StorePolicy

TestCase {
  name: "NotificationStorePolicy"

  function entry(uid, values) {
    return Object.assign({
      uid,
      live: true,
      transient: false,
      actions: [],
      toastExpiresAt: 0,
      notificationExpiresAt: 0,
      toastPausedRemainingMs: 0
    }, values || {});
  }

  function isPlainRecord(value) {
    if (value === null || value === undefined)
      return true;
    const type = typeof value;
    if (type !== "object")
      return true;
    if (Array.isArray(value)) {
      for (let index = 0; index < value.length; index += 1) {
        if (!isPlainRecord(value[index]))
          return false;
      }
      return true;
    }

    const prototype = Object.getPrototypeOf(value);
    if (prototype !== Object.prototype && prototype !== null)
      return false;
    const keys = Object.keys(value);
    for (let index = 0; index < keys.length; index += 1) {
      if (!isPlainRecord(value[keys[index]]))
        return false;
    }
    return true;
  }

  function test_updateByUidIsImmutable() {
    const first = entry(1, { unread: true });
    const second = entry(2, { unread: true });
    const source = [first, second];
    let calls = 0;
    const result = StorePolicy.updateByUid(source, 2, function (current) {
      calls += 1;
      return Object.assign({}, current, { unread: false });
    });
    verify(result.updated);
    compare(calls, 1);
    verify(result.entries !== source);
    verify(result.entries[0] === first);
    verify(result.entries[1] !== second);
    verify(second.unread);
    verify(!result.entries[1].unread);
  }

  function test_unknownUidDoesNotPublish() {
    const source = [entry(1)];
    let called = false;
    const result = StorePolicy.updateByUid(source, 99, function () {
      called = true;
      return {};
    });
    verify(!result.updated);
    verify(result.entries === source);
    verify(!called);
  }

  function test_retentionKeepsVisibleTransient() {
    const visibleTransient = entry(1, { transient: true });
    const persistent = entry(2);
    const hiddenTransient = entry(3, { transient: true });
    const result = StorePolicy.partitionForRetention([visibleTransient, persistent, hiddenTransient], [1], 1);
    compare(result.keptEntries, [visibleTransient, persistent]);
    compare(result.prunedEntries, [hiddenTransient]);
  }

  function test_retentionKeepsResidentTransient() {
    const residentTransient = entry(1, { resident: true, transient: true });
    const result = StorePolicy.partitionForRetention([residentTransient], [], 1);
    compare(result.keptEntries, [residentTransient]);
    compare(result.prunedEntries, []);
  }

  function test_retentionCapsPersistentHistory() {
    const entries = [entry(1), entry(2), entry(3), entry(4)];
    const result = StorePolicy.partitionForRetention(entries, [], 2);
    compare(result.keptEntries, [entries[0], entries[1]]);
    compare(result.prunedEntries, [entries[2], entries[3]]);
  }

  function test_removeUids() {
    compare(StorePolicy.removeUids([3, 2, 1], [2, 3]), [1]);
    const unchanged = [1, 2];
    verify(StorePolicy.removeUids(unchanged, [9]) === unchanged);
  }

  function test_actionRecordsContainNoObjects() {
    const actions = NotificationPolicy.actionDescriptors([
      { identifier: "secondary", text: "Secondary" },
      { identifier: "default", text: "<b>Open</b>" }
    ], 12, 20);
    compare(actions, [
      { index: 0, primary: false, text: "Secondary" },
      { index: 1, primary: true, text: "Open" }
    ]);
    verify(isPlainRecord(actions));
  }

  function test_closedEntriesLoseActions() {
    const source = entry(7, {
      actions: NotificationPolicy.actionDescriptors([{ identifier: "default", text: "Open" }], 12, 20),
      toastExpiresAt: 12000,
      notificationExpiresAt: 14000,
      toastPausedRemainingMs: 500
    });
    const closed = StorePolicy.closeEntry(source);
    verify(closed !== source);
    verify(!closed.live);
    compare(closed.actions, []);
    compare(closed.toastExpiresAt, 0);
    compare(closed.notificationExpiresAt, 0);
    compare(closed.toastPausedRemainingMs, 0);
  }

  function test_closedEntriesDropHandleBackedImages() {
    compare(StorePolicy.closeEntry(entry(1, { image: "image://qsimage/83/1" })).image, "");
    compare(StorePolicy.closeEntry(entry(2, { image: "file:///tmp/cover.png" })).image, "file:///tmp/cover.png");
    compare(StorePolicy.closeEntry(entry(3, { appIcon: "firefox" })).appIcon, "firefox");
    compare(StorePolicy.closeEntry(entry(4)).image, "");
  }
}
