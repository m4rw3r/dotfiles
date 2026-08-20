pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtTest
import qs.features.controlcenter.controllers as Controllers
import qs.features.controlcenter.popovers as Popovers
import qs.features.controlcenter.states as States
import qs.features.notifications as Notifications

TestCase {
  id: testCase

  name: "NotificationHistoryPopover"

  property var fixtures: []
  property var notificationController: null
  property var popover: null

  function repository(): var {
    for (let index = 0; index < notificationCenter.children.length; index += 1) {
      const child = notificationCenter.children[index];
      if (child && typeof child.acceptNotification === "function")
        return child;
    }
    return null;
  }

  function createNotification(summary: string): var {
    const notification = notificationComponent.createObject(testCase, { summary });
    verify(notification !== null, notificationComponent.errorString());
    const action = actionComponent.createObject(notification);
    verify(action !== null, actionComponent.errorString());
    notification.actions = [action];
    fixtures.push(notification);
    return notification;
  }

  function initTestCase(): void {
    notificationController = controllerComponent.createObject(testCase, {
      center: notificationCenter,
      historyState: historyState,
      open: true
    });
    verify(notificationController !== null, controllerComponent.errorString());
    popover = popoverComponent.createObject(testWindow.contentItem, {
      controller: notificationController
    });
    verify(popover !== null, popoverComponent.errorString());
  }

  function init(): void {
    fixtures = [];
    activationSpy.clear();
    historyState.setExpandedGroups({});
    repository().clearEntries();
  }

  function cleanup(): void {
    repository().clearEntries();
    for (let index = 0; index < fixtures.length; index += 1)
      fixtures[index].destroy();
    fixtures = [];
  }

  function cleanupTestCase(): void {
    popover.destroy();
    notificationController.destroy();
  }

  function test_groupedCardRoutesPrimaryAction(): void {
    const firstUid = repository().acceptNotification(createNotification("First"));
    const secondUid = repository().acceptNotification(createNotification("Second"));
    tryCompare(notificationController, "notificationCount", 2);
    compare(notificationController.groups.length, 1);

    notificationController.toggleGroup(notificationController.groups[0].key);
    popover.reconcileHistoryGroupsPreservingContentY();

    let card = null;
    tryVerify(function () {
      card = findChild(popover, `notification-history-entry-${secondUid}`);
      return card !== null && card.height > 0;
    });
    verify(card.hasPrimaryAction);
    verify(card.rowClickable);

    const frame = findChild(card, `notification-history-entry-${secondUid}-frame`);
    verify(frame !== null);
    verify(frame.clickable);
    frame.clicked();

    compare(activationSpy.count, 1);
    compare(activationSpy.signalArguments[0][0], secondUid);
    compare(activationSpy.signalArguments[0][1], repository().entryForUid(secondUid).generation);
    verify(notificationController.isGroupExpanded(notificationController.groups[0].key));
    verify(firstUid !== secondUid);
  }

  Component {
    id: notificationComponent

    QtObject {
      property bool tracked: false
      property bool lastGeneration: false
      property real expireTimeout: 0
      property int id: 1
      property string appName: "kitty"
      property string appIcon: ""
      property string summary: ""
      property string body: "Body"
      property int urgency: 1
      property var actions: []
      property bool resident: true
      property var fixtureValues: ({ transient: false })
      property string desktopEntry: ""
      property string image: ""
      property var hints: ({
        category: `x-quickshell-group:${JSON.stringify({ version: 1, key: "fixture", label: "Fixture" })}`
      })
      signal closed(int reason)
      function dismiss(): void { closed(2); }
      function expire(): void { closed(1); }
    }
  }

  Component {
    id: actionComponent

    QtObject {
      property string identifier: "default"
      property string text: "Open"
      function invoke(): void {}
    }
  }

  Component {
    id: controllerComponent

    Controllers.ControlCenterNotificationsController {}
  }

  Component {
    id: popoverComponent

    Popovers.NotificationHistoryPopover {
      width: 340
    }
  }

  Notifications.NotificationCenter {
    id: notificationCenter
    notificationServerEnabled: false
  }

  States.NotificationHistoryState {
    id: historyState
  }

  Window {
    id: testWindow
    visible: true
    width: 400
    height: 640
  }

  SignalSpy {
    id: activationSpy
    target: testCase.notificationController
    signalName: "defaultActionRequested"
  }
}
