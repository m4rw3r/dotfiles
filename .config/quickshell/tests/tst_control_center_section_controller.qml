import QtQuick
import QtTest
import "../features/controlcenter/controllers" as Controllers

TestCase {
  id: testCase
  name: "ControlCenterSectionController"

  readonly property int none: Controllers.ControlCenterSectionController.Section.None
  readonly property int power: Controllers.ControlCenterSectionController.Section.Power
  readonly property int wifi: Controllers.ControlCenterSectionController.Section.Wifi
  readonly property int bluetooth: Controllers.ControlCenterSectionController.Section.Bluetooth
  readonly property int notifications: Controllers.ControlCenterSectionController.Section.Notifications

  Controllers.ControlCenterSectionController {
    id: controller
  }

  SignalSpy {
    id: focusSpy
    target: controller
    signalName: "focusRestoreRequested"
  }

  function init() {
    controller.reset();
    focusSpy.clear();
  }

  function test_toggleAndClose() {
    controller.toggle(wifi);
    compare(controller.currentSection, wifi);
    verify(controller.overlayDismissActive);
    controller.toggle(wifi);
    compare(controller.currentSection, none);
    controller.open(power);
    controller.closeCurrent();
    compare(controller.currentSection, none);
  }

  function test_notificationReturn() {
    controller.open(bluetooth);
    controller.toggleNotifications();
    compare(controller.currentSection, notifications);
    compare(controller.notificationReturnSection, bluetooth);
    controller.returnFromNotifications();
    compare(controller.currentSection, bluetooth);
    compare(controller.notificationReturnSection, none);
  }

  function test_ordinaryNotificationDepartureClearsReturn() {
    controller.open(wifi);
    controller.toggleNotifications();
    controller.open(power);
    compare(controller.currentSection, power);
    compare(controller.notificationReturnSection, none);
  }

  function test_popupDismissGuard() {
    controller.open(wifi);
    controller.popupDismissed(wifi);
    verify(controller.popupDismissInProgress);
    compare(controller.currentSection, none);
    tryCompare(controller, "popupDismissInProgress", false);
    compare(focusSpy.count, 1);
  }

  function test_reset() {
    controller.open(power);
    controller.toggleNotifications();
    controller.popupDismissed(notifications);
    controller.reset();
    compare(controller.currentSection, none);
    compare(controller.notificationReturnSection, none);
    verify(!controller.popupDismissInProgress);
    verify(!controller.overlayDismissActive);
  }
}
