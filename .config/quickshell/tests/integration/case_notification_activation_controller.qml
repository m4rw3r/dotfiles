import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "NotificationActivationController"

  property var controller: null
  property var finishedRequests: []
  required property Component subjectComponent

  function init() {
    finishedRequests = [];
    controller = subjectComponent.createObject(testCase);
    verify(controller !== null, subjectComponent.errorString());
    controller.requestFinished.connect((uid, forgetAfterActivation) => {
      testCase.finishedRequests.push({ uid, forgetAfterActivation });
    });
  }

  function cleanup() {
    if (controller)
      controller.destroy();
    controller = null;
  }

  function test_queuedReplacementCarriesLatestIntent() {
    controller.activeUid = 1;
    controller.activeWindowId = 10;
    controller.activeForgetAfterActivation = true;
    controller.phase = "lookup";

    controller.request(2, 20, true);
    controller.request(2, 20, false);

    compare(controller.queuedUid, 2);
    compare(controller.queuedWindowId, 20);
    verify(!controller.queuedForgetAfterActivation);

    controller.finish();

    compare(finishedRequests.length, 1);
    compare(finishedRequests[0].uid, 1);
    verify(!finishedRequests[0].forgetAfterActivation);
    compare(controller.activeUid, -1);
    verify(!controller.activeForgetAfterActivation);
    compare(controller.queuedUid, -1);
    compare(controller.queuedWindowId, 0);
    verify(!controller.queuedForgetAfterActivation);
  }

  function test_preserveOnlyMatchingActiveEntry() {
    controller.activeUid = 7;
    controller.activeForgetAfterActivation = true;

    controller.preserveActiveEntry(8);
    verify(controller.activeForgetAfterActivation);

    controller.preserveActiveEntry(7);
    verify(!controller.activeForgetAfterActivation);
  }
}
