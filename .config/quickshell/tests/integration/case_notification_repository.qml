import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "NotificationRepository"

  property var repository: null
  property var fixtures: []
  required property Component subjectComponent

  Component {
    id: notificationComponent

    QtObject {
      property bool tracked: false
      property bool lastGeneration: false
      property real expireTimeout: 0
      property int id: 1
      property string appName: "Fixture"
      property string appIcon: ""
      property string summary: "Summary"
      property string body: "Body"
      property int urgency: 1
      property var actions: []
      property bool resident: false
      property var fixtureValues: ({ transient: false })
      property string desktopEntry: "fixture"
      property string image: ""
      property var hints: ({})
      property int dismissCount: 0
      property int expireCount: 0

      signal closed(int reason)

      function dismiss(): void {
        dismissCount += 1;
        closed(2);
      }

      function expire(): void {
        expireCount += 1;
        closed(1);
      }
    }
  }

  Component {
    id: actionComponent

    QtObject {
      required property var notification
      property string identifier: "default"
      property string text: "Open"
      property int invocationCount: 0
      property bool forceSynchronousClose: false

      function invoke(): void {
        invocationCount += 1;
        if (forceSynchronousClose || !notification.resident)
          notification.closed(2);
      }
    }
  }

  function createNotification(properties) {
    const notification = notificationComponent.createObject(testCase, properties || {});
    verify(notification !== null, notificationComponent.errorString());
    fixtures.push(notification);
    return notification;
  }

  function addAction(notification, properties) {
    const action = actionComponent.createObject(notification, Object.assign({ notification }, properties || {}));
    verify(action !== null, actionComponent.errorString());
    notification.actions = notification.actions.concat([action]);
    return action;
  }

  function init() {
    fixtures = [];
    repository = subjectComponent.createObject(testCase);
    verify(repository !== null, subjectComponent.errorString());
  }

  function cleanup() {
    if (repository) {
      repository.clearEntries();
      repository.destroy();
    }
    repository = null;
    for (let index = 0; index < fixtures.length; index += 1)
      fixtures[index].destroy();
    fixtures = [];
  }

  function test_generationInvalidatesBeforePublication() {
    const notification = createNotification();
    const uid = repository.acceptNotification(notification);
    const previous = repository.entryForUid(uid);
    const revision = repository.revision;

    notification.summary = "Changed";
    notification.body = "Changed body";

    verify(!repository.isCurrent(uid, previous.generation));
    verify(repository.entryForUid(uid) === previous);
    compare(repository.revision, revision);

    tryCompare(repository, "revision", revision + 1);
    const replacement = repository.entryForUid(uid);
    compare(replacement.generation, previous.generation + 1);
    compare(replacement.summary, "Changed");
    compare(replacement.body, "Changed body");
  }

  function test_staleActionRejectedWithoutSideEffects() {
    const notification = createNotification({ resident: true });
    const oldAction = addAction(notification, { text: "Old" });
    const uid = repository.acceptNotification(notification);
    const previous = repository.entryForUid(uid);
    const replacementAction = addAction(notification, { text: "New" });
    notification.actions = [replacementAction];
    verify(!repository.invokeAction(uid, previous.generation, 0));
    compare(oldAction.invocationCount, 0);
    compare(replacementAction.invocationCount, 0);
    verify(repository.entryForUid(uid).unread);
    verify(repository.toastUids.includes(uid));

    tryVerify(() => repository.entryForUid(uid).generation === previous.generation + 1);
    const replacement = repository.entryForUid(uid);
    verify(repository.invokeAction(uid, replacement.generation, 0));
    compare(replacementAction.invocationCount, 1);
    verify(!repository.entryForUid(uid).unread);
    verify(!repository.toastUids.includes(uid));
  }

  function test_residentActionRetainsCurrentEntry() {
    const notification = createNotification({ resident: true });
    const action = addAction(notification);
    const uid = repository.acceptNotification(notification);
    const entry = repository.entryForUid(uid);

    verify(repository.invokeAction(uid, entry.generation, 0));
    compare(action.invocationCount, 1);
    const retained = repository.entryForUid(uid);
    verify(retained.live);
    verify(!retained.unread);
    verify(repository.isCurrent(uid, entry.generation));
    verify(!repository.toastUids.includes(uid));
  }

  function test_nonresidentSynchronousCloseForgetsEntry() {
    const notification = createNotification();
    const action = addAction(notification);
    const uid = repository.acceptNotification(notification);
    const generation = repository.entryForUid(uid).generation;

    verify(repository.invokeAction(uid, generation, 0));
    compare(action.invocationCount, 1);
    compare(repository.entryForUid(uid), null);
    verify(!repository.invokeAction(uid, generation, 0));
    compare(action.invocationCount, 1);
  }

  function test_residentSenderCloseLeavesInertHistory() {
    const notification = createNotification({ resident: true });
    const action = addAction(notification, { forceSynchronousClose: true });
    const uid = repository.acceptNotification(notification);
    const generation = repository.entryForUid(uid).generation;

    verify(repository.invokeAction(uid, generation, 0));
    compare(action.invocationCount, 1);
    const closed = repository.entryForUid(uid);
    verify(closed !== null);
    verify(!closed.live);
    compare(closed.actions, []);
    compare(closed.toastExpiresAt, 0);
    compare(closed.notificationExpiresAt, 0);
  }

  function test_dismissIsIdempotent() {
    const notification = createNotification();
    const uid = repository.acceptNotification(notification);
    const generation = repository.entryForUid(uid).generation;

    verify(repository.closeLive(uid, generation));
    compare(notification.dismissCount, 1);
    const revision = repository.revision;
    verify(!repository.closeLive(uid, generation));
    compare(notification.dismissCount, 1);
    compare(repository.revision, revision);
  }

  function test_expireIsGenerationAndDeadlineGuarded() {
    const notification = createNotification({ expireTimeout: 1000 });
    const uid = repository.acceptNotification(notification);
    const entry = repository.entryForUid(uid);

    verify(!repository.expireNotificationIfCurrent(uid, entry.generation, entry.notificationExpiresAt + 1));
    compare(notification.expireCount, 0);
    verify(repository.expireNotificationIfCurrent(uid, entry.generation, entry.notificationExpiresAt));
    compare(notification.expireCount, 1);
    verify(!repository.expireNotificationIfCurrent(uid, entry.generation, entry.notificationExpiresAt));
    compare(notification.expireCount, 1);
  }

  function test_dirtyToastEvictionUsesLatestTransientState() {
    repository.maxToasts = 1;
    const first = createNotification({ fixtureValues: ({ transient: true }) });
    const firstUid = repository.acceptNotification(first);
    first.fixtureValues = { transient: false };
    first.summary = "Now persistent";

    const second = createNotification();
    repository.acceptNotification(second);

    compare(first.expireCount, 0);
    const retained = repository.entryForUid(firstUid);
    verify(retained !== null);
    verify(!retained.transient);
    compare(retained.summary, "Now persistent");
  }

  function test_staleGenerationCannotExpireReplacement() {
    const notification = createNotification({ expireTimeout: 1000 });
    const uid = repository.acceptNotification(notification);
    const previous = repository.entryForUid(uid);
    notification.expireTimeout = 2000;

    verify(!repository.expireNotificationIfCurrent(
      uid, previous.generation, previous.notificationExpiresAt));
    compare(notification.expireCount, 0);
    tryVerify(() => repository.entryForUid(uid).generation === previous.generation + 1);
    verify(repository.entryForUid(uid).live);
  }
}
