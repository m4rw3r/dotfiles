pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.core.processes as CoreProcesses
import qs.features.controlcenter as ControlCenterFeature

Item {
  id: root

  required property ControlCenterFeature.ControlCenterState persistentState
  readonly property bool busy: command.pending
  readonly property string shortLabel: PowerProfiles.profile === PowerProfile.PowerSaver ? "Power Saver"
    : (PowerProfiles.profile === PowerProfile.Performance ? "Performance" : "Balanced")
  readonly property var options: [
    {
      title: "Performance", profile: PowerProfile.Performance,
      enabled: PowerProfiles.hasPerformanceProfile, selected: PowerProfiles.profile === PowerProfile.Performance,
      dividerVisible: true
    },
    {
      title: "Balanced", profile: PowerProfile.Balanced,
      enabled: true, selected: PowerProfiles.profile === PowerProfile.Balanced,
      dividerVisible: true
    },
    {
      title: "Power Saver", profile: PowerProfile.PowerSaver,
      enabled: true, selected: PowerProfiles.profile === PowerProfile.PowerSaver,
      dividerVisible: false
    }
  ]
  readonly property string error: persistentState.powerProfileError
  readonly property int pendingOperationCount: command.pending ? 1 : 0
  readonly property bool readyToUnload: !command.pending && !command.running

  function commandValue(profile: int): string {
    if (profile === PowerProfile.PowerSaver) return "quiet";
    if (profile === PowerProfile.Performance) return "performance";
    return "balanced";
  }

  function selectProfile(profile: int): void {
    persistentState.setPowerProfileError("");
    command.execute(["z13ctl", "profile", "--set", commandValue(profile)]);
  }

  CoreProcesses.TrackedCommand {
    id: command
    onCompleted: (generation, exitCode, exitStatus, stdoutText, stderrText) => {
      const error = String(stderrText || "").trim();
      root.persistentState.setPowerProfileError(exitCode === 0 ? "" : (error || "Unable to change the power profile."));
    }
    onStartFailed: generation => root.persistentState.setPowerProfileError("Unable to change the power profile.")
  }
}
