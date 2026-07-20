pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  enum Section {
    None,
    Power,
    AudioOutputs,
    Wifi,
    Bluetooth,
    Profile,
    Lighting,
    Notifications
  }

  readonly property int currentSection: internalCurrentSection
  readonly property int notificationReturnSection: internalNotificationReturnSection
  readonly property bool popupDismissInProgress: internalPopupDismissInProgress
  readonly property bool overlayDismissActive: internalCurrentSection !== ControlCenterSectionController.Section.None

  property int internalCurrentSection: ControlCenterSectionController.Section.None
  property int internalNotificationReturnSection: ControlCenterSectionController.Section.None
  property bool internalPopupDismissInProgress: false
  property int popupDismissGeneration: 0

  signal sectionTransitioned(int previousSection, int nextSection)
  signal focusRestoreRequested()

  function validSection(section: int): bool {
    return Number.isInteger(section)
      && section >= ControlCenterSectionController.Section.None
      && section <= ControlCenterSectionController.Section.Notifications;
  }

  function transitionTo(section: int, preserveNotificationReturn: bool): void {
    const nextSection = validSection(section) ? section : ControlCenterSectionController.Section.None;
    const previousSection = internalCurrentSection;
    if (previousSection === nextSection)
      return;

    if (!preserveNotificationReturn
        && previousSection === ControlCenterSectionController.Section.Notifications
        && nextSection !== ControlCenterSectionController.Section.Notifications)
      internalNotificationReturnSection = ControlCenterSectionController.Section.None;

    internalCurrentSection = nextSection;
    sectionTransitioned(previousSection, nextSection);
  }

  function open(section: int): void {
    transitionTo(section, false);
  }

  function toggle(section: int): void {
    const normalized = validSection(section) ? section : ControlCenterSectionController.Section.None;
    transitionTo(internalCurrentSection === normalized ? ControlCenterSectionController.Section.None : normalized, false);
  }

  function closeCurrent(): void {
    transitionTo(ControlCenterSectionController.Section.None, false);
  }

  function toggleNotifications(): void {
    if (internalCurrentSection === ControlCenterSectionController.Section.Notifications) {
      returnFromNotifications();
      return;
    }

    internalNotificationReturnSection = internalCurrentSection;
    transitionTo(ControlCenterSectionController.Section.Notifications, true);
  }

  function returnFromNotifications(): void {
    const returnSection = internalNotificationReturnSection;
    internalNotificationReturnSection = ControlCenterSectionController.Section.None;
    transitionTo(returnSection, true);
  }

  function popupDismissed(section: int): void {
    popupDismissGeneration += 1;
    const generation = popupDismissGeneration;
    internalPopupDismissInProgress = true;

    if (internalCurrentSection === section) {
      if (section === ControlCenterSectionController.Section.Notifications)
        returnFromNotifications();
      else
        closeCurrent();
    }

    Qt.callLater(function () {
      if (generation !== root.popupDismissGeneration)
        return;
      root.internalPopupDismissInProgress = false;
      root.focusRestoreRequested();
    });
  }

  function dismissOverlay(): void {
    if (internalCurrentSection === ControlCenterSectionController.Section.Notifications)
      returnFromNotifications();
    else
      closeCurrent();
  }

  function reset(): void {
    popupDismissGeneration += 1;
    internalPopupDismissInProgress = false;
    internalNotificationReturnSection = ControlCenterSectionController.Section.None;
    transitionTo(ControlCenterSectionController.Section.None, true);
  }
}
