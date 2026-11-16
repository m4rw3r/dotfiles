pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.core.processes as CoreProcesses
import qs.features.notifications as NotificationsFeature

Item {
  id: root

  required property NotificationsFeature.NotificationCenter notificationCenter
  readonly property UPowerDevice device: UPower.displayDevice
  property var requestedWarning: null
  property var attemptedWarning: undefined

  function closeWarnings(): void {
    const entries = notificationCenter.entries;
    for (let index = 0; index < entries.length; index += 1) {
      const entry = entries[index];
      if (entry.live && entry.appName === "Battery" && entry.category === "device.power")
        notificationCenter.closeLive(entry.uid, entry.generation);
    }
  }

  function synchronizeNotification(): void {
    if (notificationCommand.pending || requestedWarning === attemptedWarning)
      return;

    closeWarnings();
    attemptedWarning = requestedWarning;
    if (!requestedWarning)
      return;

    const critical = requestedWarning.level === BatteryWarningController.Level.Critical;
    notificationCommand.execute([
      "notify-send",
      "--app-name=Battery",
      `--icon=${critical ? "battery-caution" : "battery-low"}`,
      `--urgency=${critical ? "critical" : "normal"}`,
      `--expire-time=${critical ? 0 : 10000}`,
      "--hint=string:category:device.power",
      critical ? "Battery critically low" : "Battery low",
      `${requestedWarning.percentage}% remaining. ${critical ? "Connect a charger and save your work." : "Connect a charger."}`
    ]);
  }

  BatteryWarningController {
    available: root.device.ready && root.device.isPresent && root.device.isLaptopBattery
    onBattery: UPower.onBattery
    charge: root.device.percentage

    onWarningRequested: (level, percentage) => {
      root.requestedWarning = { level, percentage };
      Qt.callLater(root.synchronizeNotification);
    }
    onClearRequested: {
      root.requestedWarning = null;
      Qt.callLater(root.synchronizeNotification);
    }
  }

  CoreProcesses.TrackedCommand {
    id: notificationCommand

    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      if (exitCode !== 0)
        console.warn(`Battery warning notification failed: ${String(stderrText).trim() || exitCode}`);
    }
    onStartFailed: generation => console.warn("Unable to start notify-send for the battery warning.")
    onPendingChanged: {
      if (!pending)
        Qt.callLater(root.synchronizeNotification);
    }
  }

  Component.onCompleted: Qt.callLater(root.synchronizeNotification)
}
