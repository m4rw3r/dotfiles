pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
  id: controller

  property string busyAction: ""
  property string failedAction: ""
  property string lastError: ""
  readonly property bool busy: busyAction !== ""
  readonly property bool errorVisible: lastError !== ""
  readonly property bool bannerVisible: busy || errorVisible
  readonly property var actionDescriptors: ({
    lock: {
      kind: "action",
      action: "lock",
      title: "Lock",
      icon: "lock",
      requiresConfirmation: false,
      failureText: "Unable to start the lock screen."
    },
    sleep: {
      kind: "action",
      action: "sleep",
      title: "Suspend",
      icon: "moon",
      requiresConfirmation: false,
      failureText: "Unable to suspend the system."
    },
    restart: {
      kind: "action",
      action: "restart",
      title: "Restart",
      icon: "restart",
      requiresConfirmation: true,
      failureText: "Unable to restart the system."
    },
    shutdown: {
      kind: "action",
      action: "shutdown",
      title: "Power Off",
      icon: "power",
      requiresConfirmation: true,
      failureText: "Unable to power off the system."
    },
    logout: {
      kind: "action",
      action: "logout",
      title: "Log Out",
      icon: "logout",
      requiresConfirmation: true,
      failureText: "Unable to log out of the current session."
    }
  })
  readonly property var powerMenuEntries: [
    actionDescriptors.lock,
    actionDescriptors.sleep,
    actionDescriptors.restart,
    actionDescriptors.shutdown,
    { kind: "divider" },
    actionDescriptors.logout
  ]

  function actionDescriptor(action) {
    return actionDescriptors[String(action || "")] || null;
  }

  function actionTitle(action) {
    const descriptor = actionDescriptor(action);
    return descriptor ? descriptor.title : "Session Action";
  }

  function actionIcon(action) {
    const descriptor = actionDescriptor(action);
    return descriptor ? descriptor.icon : "alert-circle";
  }

  function busyTitle() {
    return `${actionTitle(busyAction)} in progress`;
  }

  function busyDescription() {
    if (busyAction === "lock")
      return "Waiting for the lock screen to take over.";
    return "Waiting for the session command to finish.";
  }

  function errorTitle() {
    return `${actionTitle(failedAction)} failed`;
  }

  function defaultFailureText(action) {
    const descriptor = actionDescriptor(action);
    return descriptor ? descriptor.failureText : "Unable to complete the requested session action.";
  }

  function lockCommand() {
    const script = "command -v swaylock >/dev/null 2>&1 || { printf 'swaylock is not installed.\\n' >&2; exit 127; }; swaylock >/dev/null 2>&1 & pid=$!; sleep 0.15; if kill -0 \"$pid\" 2>/dev/null; then exit 0; fi; wait \"$pid\"";
    return ["sh", "-lc", script];
  }

  function logoutCommand() {
    return ["sh", "-lc", "if [ -n \"$XDG_SESSION_ID\" ]; then exec loginctl terminate-session \"$XDG_SESSION_ID\"; fi; session=\"$(loginctl show-user \"$USER\" -p Display --value 2>/dev/null)\"; if [ -n \"$session\" ]; then exec loginctl terminate-session \"$session\"; fi; printf 'Unable to determine current session.\\n' >&2; exit 1"];
  }

  function fail(action, errorText) {
    failedAction = action;
    lastError = errorText !== "" ? errorText : defaultFailureText(action);
  }

  function dismissError() {
    failedAction = "";
    lastError = "";
  }

  function retry() {
    if (failedAction === "" || busy)
      return false;
    return run(failedAction);
  }

  function run(action) {
    const nextAction = String(action || "");
    if (busy || nextAction === "")
      return false;

    dismissError();
    busyAction = nextAction;

    if (nextAction === "lock") {
      lockProcess.exec(lockCommand());
      return true;
    }

    if (nextAction === "sleep") {
      actionProcess.exec(["systemctl", "suspend"]);
      return true;
    }

    if (nextAction === "restart") {
      actionProcess.exec(["systemctl", "reboot"]);
      return true;
    }

    if (nextAction === "shutdown") {
      actionProcess.exec(["systemctl", "poweroff"]);
      return true;
    }

    if (nextAction === "logout") {
      actionProcess.exec(logoutCommand());
      return true;
    }

    busyAction = "";
    fail(nextAction, `Unknown session action: ${nextAction}`);
    return false;
  }

  StdioCollector {
    id: actionStderr
    waitForEnd: true
  }

  Process {
    id: actionProcess

    stderr: actionStderr

    Component.onCompleted: exited.connect(function (exitCode) {
      const actionName = controller.busyAction;
      const errorText = String(actionStderr.text || "").trim();
      controller.busyAction = "";
      if (exitCode === 0) {
        controller.dismissError();
        return;
      }

      controller.fail(actionName, errorText);
    })
  }

  StdioCollector {
    id: lockStderr
    waitForEnd: true
  }

  Process {
    id: lockProcess

    stderr: lockStderr

    Component.onCompleted: exited.connect(function (exitCode) {
      const errorText = String(lockStderr.text || "").trim();
      controller.busyAction = "";
      if (exitCode === 0) {
        controller.dismissError();
        return;
      }

      controller.fail("lock", errorText);
    })
  }
}
