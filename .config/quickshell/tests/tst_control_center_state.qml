import QtQuick
import QtTest
import "../features/controlcenter" as ControlCenterFeature

TestCase {
  name: "ControlCenterState"

  ControlCenterFeature.ControlCenterState {
    id: state
  }

  function init(): void {
    state.notificationHistory.setExpandedGroups({});
    state.powerProfile.setError("");
    state.keyboard.setOnScreenKeyboardResult("", false);
    state.keyboard.setKeyboardRecoveryResult("", false);
  }

  function test_initialValues(): void {
    compare(Object.keys(state.notificationHistory.expandedGroups).length, 0);
    compare(state.powerProfile.error, "");
    compare(state.keyboard.onScreenKeyboardMessage, "");
    compare(state.keyboard.onScreenKeyboardFailed, false);
    compare(state.keyboard.keyboardRecoveryMessage, "");
    compare(state.keyboard.keyboardRecoveryFailed, false);
  }

  function test_notificationStateCopiesInput(): void {
    const expandedGroups = {
      mail: true
    };
    state.notificationHistory.setExpandedGroups(expandedGroups);
    expandedGroups.mail = false;
    compare(state.notificationHistory.expandedGroups.mail, true);
  }

  function test_profileStateSetsAndResetsError(): void {
    state.powerProfile.setError("Unable to switch profile.");
    compare(state.powerProfile.error, "Unable to switch profile.");
    state.powerProfile.setError("");
    compare(state.powerProfile.error, "");
  }

  function test_keyboardResultsRemainIndependent(): void {
    state.keyboard.setOnScreenKeyboardResult("Started.", false);
    state.keyboard.setKeyboardRecoveryResult("Recovery failed.", true);

    compare(state.keyboard.onScreenKeyboardMessage, "Started.");
    compare(state.keyboard.onScreenKeyboardFailed, false);
    compare(state.keyboard.keyboardRecoveryMessage, "Recovery failed.");
    compare(state.keyboard.keyboardRecoveryFailed, true);

    state.keyboard.setOnScreenKeyboardResult("", false);
    compare(state.keyboard.keyboardRecoveryMessage, "Recovery failed.");
    compare(state.keyboard.keyboardRecoveryFailed, true);
  }

  function test_childIdentitiesRemainStable(): void {
    const notificationHistory = state.notificationHistory;
    const powerProfile = state.powerProfile;
    const keyboard = state.keyboard;

    state.notificationHistory.setExpandedGroups({
      chat: true
    });
    state.powerProfile.setError("Error");
    state.keyboard.setOnScreenKeyboardResult("Started.", false);

    compare(state.notificationHistory, notificationHistory);
    compare(state.powerProfile, powerProfile);
    compare(state.keyboard, keyboard);
  }
}
