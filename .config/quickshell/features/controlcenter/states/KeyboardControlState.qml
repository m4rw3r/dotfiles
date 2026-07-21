pragma ComponentBehavior: Bound

import QtQml

QtObject {
  readonly property string onScreenKeyboardMessage: internalOnScreenKeyboardMessage
  readonly property bool onScreenKeyboardFailed: internalOnScreenKeyboardFailed
  readonly property string keyboardRecoveryMessage: internalKeyboardRecoveryMessage
  readonly property bool keyboardRecoveryFailed: internalKeyboardRecoveryFailed

  property string internalOnScreenKeyboardMessage: ""
  property bool internalOnScreenKeyboardFailed: false
  property string internalKeyboardRecoveryMessage: ""
  property bool internalKeyboardRecoveryFailed: false

  function setOnScreenKeyboardResult(message: string, failed: bool): void {
    internalOnScreenKeyboardMessage = String(message || "");
    internalOnScreenKeyboardFailed = !!failed;
  }

  function setKeyboardRecoveryResult(message: string, failed: bool): void {
    internalKeyboardRecoveryMessage = String(message || "");
    internalKeyboardRecoveryFailed = !!failed;
  }
}
