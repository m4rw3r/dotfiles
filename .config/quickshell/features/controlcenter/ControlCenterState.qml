pragma ComponentBehavior: Bound

import QtQuick

QtObject {
  id: root

  readonly property var expandedNotificationGroups: internalExpandedNotificationGroups
  readonly property string powerProfileError: internalPowerProfileError
  readonly property string onScreenKeyboardMessage: internalOnScreenKeyboardMessage
  readonly property bool onScreenKeyboardFailed: internalOnScreenKeyboardFailed
  readonly property string keyboardRecoveryMessage: internalKeyboardRecoveryMessage
  readonly property bool keyboardRecoveryFailed: internalKeyboardRecoveryFailed

  property var internalExpandedNotificationGroups: ({})
  property string internalPowerProfileError: ""
  property string internalOnScreenKeyboardMessage: ""
  property bool internalOnScreenKeyboardFailed: false
  property string internalKeyboardRecoveryMessage: ""
  property bool internalKeyboardRecoveryFailed: false

  function setExpandedNotificationGroups(state: var): void {
    internalExpandedNotificationGroups = Object.assign({}, state || {});
  }

  function setPowerProfileError(message: string): void {
    internalPowerProfileError = String(message || "");
  }

  function setOnScreenKeyboardResult(message: string, failed: bool): void {
    internalOnScreenKeyboardMessage = String(message || "");
    internalOnScreenKeyboardFailed = !!failed;
  }

  function setKeyboardRecoveryResult(message: string, failed: bool): void {
    internalKeyboardRecoveryMessage = String(message || "");
    internalKeyboardRecoveryFailed = !!failed;
  }
}
