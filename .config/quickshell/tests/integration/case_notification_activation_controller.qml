import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "NotificationActivationController"

  property var controller: null
  property var fixtures: []
  property var finishedRequests: []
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
      property bool resident: true
      property var fixtureValues: ({ transient: false })
      property string desktopEntry: "fixture"
      property string image: ""
      property var hints: ({ "x-niri-window-id": "20" })
      signal closed(int reason)
      function dismiss(): void { closed(2); }
      function expire(): void { closed(1); }
    }
  }

  function acceptNotification() {
    const notification = notificationComponent.createObject(testCase);
    verify(notification !== null, notificationComponent.errorString());
    fixtures.push(notification);
    const uid = controller.repository.acceptNotification(notification);
    return { notification, uid, entry: controller.repository.entryForUid(uid) };
  }

  function init() {
    finishedRequests = [];
    fixtures = [];
    controller = subjectComponent.createObject(testCase);
    verify(controller !== null, subjectComponent.errorString());
    controller.requestFinished.connect((uid, generation, forgetAfterActivation) => {
      testCase.finishedRequests.push({ uid, generation, forgetAfterActivation });
    });
  }

  function cleanup() {
    if (controller)
      controller.destroy();
    controller = null;
    for (let index = 0; index < fixtures.length; index += 1)
      fixtures[index].destroy();
    fixtures = [];
  }

  function test_queuedReplacementCarriesLatestIntent() {
    const fixture = acceptNotification();
    controller.activeUid = fixture.uid;
    controller.activeGeneration = fixture.entry.generation;
    controller.activeWindowId = fixture.entry.niriWindowId;
    controller.activeForgetAfterActivation = true;
    controller.phase = "lookup";

    controller.request(fixture.uid, fixture.entry.generation, fixture.entry.niriWindowId, true);
    controller.request(fixture.uid, fixture.entry.generation, fixture.entry.niriWindowId, false);

    compare(controller.queuedUid, fixture.uid);
    compare(controller.queuedGeneration, fixture.entry.generation);
    compare(controller.queuedWindowId, fixture.entry.niriWindowId);
    verify(!controller.queuedForgetAfterActivation);

    fixture.notification.summary = "Replacement";

    controller.finish();

    compare(finishedRequests.length, 1);
    compare(finishedRequests[0].uid, fixture.uid);
    compare(finishedRequests[0].generation, fixture.entry.generation);
    verify(!finishedRequests[0].forgetAfterActivation);
    compare(controller.activeUid, -1);
    compare(controller.activeGeneration, 0);
    verify(!controller.activeForgetAfterActivation);
    compare(controller.queuedUid, -1);
    compare(controller.queuedGeneration, 0);
    compare(controller.queuedWindowId, "");
    verify(!controller.queuedForgetAfterActivation);
  }

  function test_preserveOnlyMatchingActiveEntry() {
    controller.activeUid = 7;
    controller.activeGeneration = 3;
    controller.activeForgetAfterActivation = true;

    controller.preserveActiveEntry(7, 2);
    verify(controller.activeForgetAfterActivation);

    controller.preserveActiveEntry(7, 3);
    verify(!controller.activeForgetAfterActivation);
  }

  function test_invalidatedActiveRequestSuppressesFallback() {
    const fixture = acceptNotification();
    controller.activeUid = fixture.uid;
    controller.activeGeneration = fixture.entry.generation;
    controller.activeWindowId = fixture.entry.niriWindowId;
    controller.activeForgetAfterActivation = true;
    controller.phase = "lookup";
    let fallbackCount = 0;
    controller.primaryFallbackRequested.connect(() => fallbackCount += 1);

    fixture.notification.body = "Replacement";
    controller.fallbackIfValid();
    controller.finish();

    compare(fallbackCount, 0);
    compare(finishedRequests.length, 1);
    verify(!finishedRequests[0].forgetAfterActivation);
  }
}
