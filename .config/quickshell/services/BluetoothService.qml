pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

Scope {
  id: root

  property string adapterKey: "defaultAdapter"
  property var adapter: null
  readonly property var devices: adapter && adapter.devices ? adapter.devices.values : []
  readonly property bool blocked: !!adapter && adapter.state === BluetoothAdapterState.Blocked
  readonly property bool enabled: !!(adapter && adapter.enabled)
  readonly property bool discovering: !!(adapter && adapter.discovering)
  readonly property int connectedCount: countDevices(true)
  readonly property int availableCount: countDevices(false)
  readonly property bool unblockAvailable: blocked && blockStateKnown && !hardBlocked
  readonly property int pendingOperationCount: (blockStateProcess.pending ? 1 : 0)
    + (unblockProcess.pending ? 1 : 0)
    + (discoveryProcess.pending ? 1 : 0)
  readonly property bool readyToUnload: pendingOperationCount === 0
    && !blockStateProcess.running
    && !unblockProcess.running
    && !discoveryProcess.running
    && !discoveryStopPending
    && !unblockVerificationTimer.running
    && !busy
    && !blockStateRefreshing
    && !blockStateRefreshQueued

  property bool busy: false
  property bool blockStateKnown: false
  property bool blockStateRefreshing: false
  property bool blockStateRefreshQueued: false
  property bool hardBlocked: false
  property int unblockVerificationAttempts: 0
  property bool discoveryTargetEnabled: false
  property bool discoveryStopPending: false
  property string lastError: ""

  readonly property int unblockVerificationMaxAttempts: 12

  Component.onCompleted: {
    adapter = currentAdapter();
    refreshBlockState();
  }
  Component.onDestruction: stopDiscovery()

  function currentAdapter() {
    return Bluetooth[adapterKey];
  }

  function countDevices(connected) {
    if (!adapter || !adapter.enabled) return 0;

    let count = 0;
    for (let i = 0; i < devices.length; i += 1) {
      const device = devices[i];
      if (!!(device && device.connected) === connected) count += 1;
    }

    return count;
  }

  function parseBlockState(text) {
    let nextKnown = false;
    let nextHardBlocked = false;

    try {
      const payload = JSON.parse(String(text || "{}"));
      const devices = payload && payload.rfkilldevices ? payload.rfkilldevices : [];

      for (let i = 0; i < devices.length; i += 1) {
        const device = devices[i];
        if (!device || device.type !== "bluetooth") continue;

        nextKnown = true;
        if (device.hard === "blocked" || device.hard === true || device.hard === 1 || device.hard === "1")
          nextHardBlocked = true;
      }
    } catch (error) {
      blockStateKnown = false;
      hardBlocked = false;
      if (lastError === "") lastError = `Unable to parse Bluetooth block state: ${error}`;
      return;
    }

    blockStateKnown = nextKnown;
    hardBlocked = nextHardBlocked;
  }

  function refreshBlockState() {
    if (!blocked) {
      blockStateRefreshQueued = false;
      blockStateKnown = !!adapter;
      hardBlocked = false;
      return;
    }

    if (blockStateRefreshing) {
      blockStateRefreshQueued = true;
      return;
    }

    blockStateRefreshing = true;
    blockStateProcess.exec(["rfkill", "--json", "--output", "TYPE,SOFT,HARD,DEVICE", "list", "bluetooth"]);
  }

  function beginUnblockVerification() {
    unblockVerificationAttempts = 0;
    verifyUnblock();
  }

  function finishBlockStateRefresh(exitCode, failedStart) {
    blockStateRefreshing = false;

    if (!blocked) {
      blockStateKnown = !!adapter;
      hardBlocked = false;
    } else if (!failedStart && exitCode === 0) {
      parseBlockState(blockStateStdout.text);
    } else {
      const stderrText = failedStart ? "" : String(blockStateStderr.text || "").trim();
      blockStateKnown = false;
      hardBlocked = false;
      if (lastError === "")
        lastError = stderrText !== "" ? stderrText : "Unable to inspect Bluetooth block state.";
    }

    if (blockStateRefreshQueued) {
      blockStateRefreshQueued = false;
      refreshBlockState();
    }
  }

  function verifyUnblock() {
    if (!adapter) {
      busy = false;
      lastError = "No Bluetooth adapter found.";
      return;
    }

    refreshBlockState();

    if (blocked) {
      unblockVerificationAttempts += 1;
      if (unblockVerificationAttempts < unblockVerificationMaxAttempts) {
        unblockVerificationTimer.restart();
        return;
      }

      busy = false;
      if (!hardBlocked) lastError = "Bluetooth is still blocked after the unblock attempt.";
      return;
    }

    if (!adapter.enabled) adapter.enabled = true;
    busy = false;
    lastError = "";
  }

  function stopDiscovery() {
    discoveryTargetEnabled = false;
    discoveryStopPending = discoveryProcess.pending || discoveryProcess.running;
    if (discoveryProcess.running)
      discoveryProcess.write("scan off\nquit\n");
  }

  function setDiscoveryEnabled(enabled) {
    if (!adapter)
      return;
    discoveryTargetEnabled = !!enabled;
    lastError = "";
    if (!discoveryTargetEnabled) {
      stopDiscovery();
      return;
    }

    discoveryStopPending = false;
    if (discoveryProcess.running) {
      discoveryProcess.write("scan on\n");
    } else if (!discoveryProcess.pending) {
      discoveryProcess.exec(["/usr/bin/bluetoothctl"]);
    }
  }

  function toggleEnabled() {
    if (!adapter || busy) return;

    lastError = "";

    if (blocked) {
      if (!blockStateKnown) {
        refreshBlockState();
        return;
      }
      if (hardBlocked) {
        lastError = "Bluetooth is blocked by hardware or firmware airplane mode.";
        return;
      }

      busy = true;
      unblockProcess.exec(["rfkill", "unblock", "bluetooth"]);
      return;
    }

    const nextEnabled = !adapter.enabled;
    adapter.enabled = nextEnabled;
    if (!nextEnabled) stopDiscovery();
  }

  Connections {
    target: Bluetooth
    ignoreUnknownSignals: true

    function onDefaultAdapterChanged() {
      root.adapter = root.currentAdapter();
      root.refreshBlockState();
    }
  }

  Connections {
    target: root.adapter
    ignoreUnknownSignals: true

    function onStateChanged() {
      root.refreshBlockState();
    }
  }

  StdioCollector {
    id: blockStateStdout
    waitForEnd: true
  }

  StdioCollector {
    id: blockStateStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: blockStateProcess

    stdout: blockStateStdout
    stderr: blockStateStderr

    onExited: (generation, exitCode) => root.finishBlockStateRefresh(exitCode, false)
    onStartFailed: generation => root.finishBlockStateRefresh(-1, true)
  }

  StdioCollector {
    id: unblockStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: unblockProcess

    stderr: unblockStderr

    onExited: (generation, exitCode) => {
      const stderrText = String(unblockStderr.text || "").trim();

      if (exitCode === 0) {
        root.lastError = "";
        root.beginUnblockVerification();
        return;
      }

      root.busy = false;
      root.lastError = stderrText !== "" ? stderrText : "Unable to unblock Bluetooth.";
    }

    onStartFailed: generation => {
      root.busy = false;
      root.lastError = "Unable to unblock Bluetooth.";
    }
  }

  StdioCollector {
    id: discoveryStderr
    waitForEnd: true
  }

  TrackedProcess {
    id: discoveryProcess

    stdinEnabled: true
    stderr: discoveryStderr

    onStarted: generation => {
      if (root.discoveryTargetEnabled)
        write("scan on\n");
      else
        write("quit\n");
    }
    onExited: (generation, exitCode) => {
      const wasStopping = root.discoveryStopPending || !root.discoveryTargetEnabled;
      const stderrText = String(discoveryStderr.text || "").trim();
      root.discoveryStopPending = false;
      if (!wasStopping)
        root.lastError = stderrText !== "" ? stderrText : "Bluetooth discovery stopped unexpectedly.";
    }
    onStartFailed: generation => {
      root.discoveryStopPending = false;
      if (root.discoveryTargetEnabled)
        root.lastError = "Unable to start Bluetooth discovery.";
    }
  }

  Timer {
    id: unblockVerificationTimer
    interval: 250
    repeat: false

    onTriggered: root.verifyUnblock()
  }
}
