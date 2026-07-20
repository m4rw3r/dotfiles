pragma ComponentBehavior: Bound

import QtQuick
import qs.features.session as SessionFeature

Item {
  id: root

  required property SessionFeature.SessionActionController sessionActions
  readonly property string pendingAction: internalPendingAction
  readonly property bool busy: sessionActions.busy
  readonly property var menuEntries: sessionActions.powerMenuEntries
  readonly property string heroTitle: sessionActions.actionTitle(heroAction)
  readonly property string heroIcon: sessionActions.actionIcon(heroAction)
  readonly property string heroHint: busy ? `${sessionActions.actionTitle(sessionActions.busyAction)} in progress...`
    : (internalPendingAction !== "" ? "Press the highlighted action again to confirm" : "")
  readonly property bool readyToUnload: !confirmationTimer.running
  readonly property string heroAction: busy ? sessionActions.busyAction
    : (internalPendingAction !== "" ? internalPendingAction : "shutdown")

  property string internalPendingAction: ""

  signal actionRequested(string action)

  function trigger(action: string): void {
    if (busy)
      return;
    const descriptor = sessionActions.descriptor(action);
    if (!descriptor)
      return;
    if (!descriptor.requiresConfirmation) {
      run(action);
      return;
    }
    if (internalPendingAction === action) {
      run(action);
      return;
    }
    internalPendingAction = action;
    confirmationTimer.restart();
  }

  function run(action: string): void {
    if (busy)
      return;
    confirmationTimer.stop();
    internalPendingAction = "";
    actionRequested(action);
  }

  function reset(): void {
    confirmationTimer.stop();
    internalPendingAction = "";
  }

  Timer {
    id: confirmationTimer
    interval: 2200
    repeat: false
    onTriggered: root.internalPendingAction = ""
  }
}
