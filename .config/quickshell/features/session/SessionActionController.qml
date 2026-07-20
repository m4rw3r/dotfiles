pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {
  id: controller

  property string busyAction: ""
  property string failedAction: ""
  property string lastError: ""
  readonly property bool busy: busyAction !== ""
  readonly property bool errorVisible: lastError !== ""
  readonly property bool bannerVisible: busy || errorVisible
  readonly property var powerMenuEntries: [
    descriptor("lock"),
    descriptor("sleep"),
    descriptor("restart"),
    descriptor("shutdown"),
    { kind: "divider" },
    descriptor("logout")
  ]

  function lockCommand(): var {
    const script = "command -v swaylock >/dev/null 2>&1 || { printf 'swaylock is not installed.\\n' >&2; exit 127; }; swaylock >/dev/null 2>&1 & pid=$!; sleep 0.15; if kill -0 \"$pid\" 2>/dev/null; then exit 0; fi; wait \"$pid\"";
    return ["sh", "-lc", script];
  }

  function logoutCommand(): var {
    return ["sh", "-lc", "if [ -n \"$XDG_SESSION_ID\" ]; then exec loginctl terminate-session \"$XDG_SESSION_ID\"; fi; session=\"$(loginctl show-user \"$USER\" -p Display --value 2>/dev/null)\"; if [ -n \"$session\" ]; then exec loginctl terminate-session \"$session\"; fi; printf 'Unable to determine current session.\\n' >&2; exit 1"];
  }

  function descriptor(action: string): var {
    switch (String(action || "")) {
    case "lock":
      return {
        kind: "action", id: "lock", title: "Lock", icon: "lock",
        busyDescription: "Waiting for the lock screen to take over.",
        failureText: "Unable to start the lock screen.", requiresConfirmation: false,
        argv: lockCommand()
      };
    case "sleep":
      return {
        kind: "action", id: "sleep", title: "Suspend", icon: "moon",
        busyDescription: "Waiting for the session command to finish.",
        failureText: "Unable to suspend the system.", requiresConfirmation: false,
        argv: ["systemctl", "suspend"]
      };
    case "restart":
      return {
        kind: "action", id: "restart", title: "Restart", icon: "restart",
        busyDescription: "Waiting for the session command to finish.",
        failureText: "Unable to restart the system.", requiresConfirmation: true,
        argv: ["systemctl", "reboot"]
      };
    case "shutdown":
      return {
        kind: "action", id: "shutdown", title: "Power Off", icon: "power",
        busyDescription: "Waiting for the session command to finish.",
        failureText: "Unable to power off the system.", requiresConfirmation: true,
        argv: ["systemctl", "poweroff"]
      };
    case "logout":
      return {
        kind: "action", id: "logout", title: "Log Out", icon: "logout",
        busyDescription: "Waiting for the session command to finish.",
        failureText: "Unable to log out of the current session.", requiresConfirmation: true,
        argv: logoutCommand()
      };
    default:
      return null;
    }
  }

  function actionDescriptor(action: string): var {
    return descriptor(action);
  }

  function actionTitle(action: string): string {
    const value = descriptor(action);
    return value ? value.title : "Session Action";
  }

  function actionIcon(action: string): string {
    const value = descriptor(action);
    return value ? value.icon : "alert-circle";
  }

  function busyTitle(): string {
    return `${actionTitle(busyAction)} in progress`;
  }

  function busyDescription(): string {
    const value = descriptor(busyAction);
    return value ? value.busyDescription : "Waiting for the session command to finish.";
  }

  function errorTitle(): string {
    return `${actionTitle(failedAction)} failed`;
  }

  function defaultFailureText(action: string): string {
    const value = descriptor(action);
    return value ? value.failureText : "Unable to complete the requested session action.";
  }

  function fail(action: string, errorText: string): void {
    failedAction = action;
    lastError = errorText !== "" ? errorText : defaultFailureText(action);
  }

  function dismissError(): void {
    failedAction = "";
    lastError = "";
  }

  function retry(): bool {
    if (failedAction === "" || busy)
      return false;
    return run(failedAction);
  }

  function run(action: string): bool {
    const value = descriptor(String(action || ""));
    if (busy || !value) {
      if (!busy && String(action || "") !== "")
        fail(String(action), `Unknown session action: ${action}`);
      return false;
    }

    dismissError();
    busyAction = value.id;
    actionCommand.execute(value.argv);
    return true;
  }

  CoreProcesses.TrackedCommand {
    id: actionCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const action = controller.busyAction;
      controller.busyAction = "";
      if (exitCode === 0) {
        controller.dismissError();
        return;
      }
      controller.fail(action, String(stderrText || "").trim());
    }
    onStartFailed: generation => {
      const action = controller.busyAction;
      controller.busyAction = "";
      controller.fail(action, "");
    }
  }
}
