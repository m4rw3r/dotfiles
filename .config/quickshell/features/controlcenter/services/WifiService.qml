pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import Quickshell
import Quickshell.Networking

Scope {
  id: root

  property bool ready: false
  readonly property bool enabled: Networking.wifiEnabled
  readonly property bool hardwareEnabled: Networking.wifiHardwareEnabled
  readonly property bool scanning: scanFeedbackTimer.running && !!(currentWifiDevice && currentWifiDevice.scannerEnabled)
  readonly property bool busy: operationBusy || projection.networkStateChanging
  readonly property bool readyToUnload: !operationBusy && !operationTimer.running
    && !serviceRefreshScheduled && !projection.refreshScheduled
  readonly property var networks: projection.networks
  readonly property string connectedSsid: projection.connectedSsid
  readonly property int connectedSignal: projection.connectedSignal
  readonly property int pendingOperationCount: operationBusy ? 1 : 0

  property string lastError: ""
  property string lastErrorContext: ""
  property string lastErrorTargetSsid: ""
  property string pendingSsid: ""
  property WifiDevice currentWifiDevice: null
  property bool operationBusy: false
  property bool scanRequested: false
  property bool pendingPasswordSubmitted: false
  property bool serviceRefreshScheduled: false
  readonly property string noAdapterError: "No Wi-Fi adapter found."

  signal passwordRequested(WifiNetwork network)

  Component.onCompleted: refresh()
  Component.onDestruction: stopScan()

  function clearLastError(): void {
    lastError = "";
    lastErrorContext = "";
    lastErrorTargetSsid = "";
  }

  function setLastError(message: string, context: string, targetSsid: string): void {
    lastError = message;
    lastErrorContext = context || "";
    lastErrorTargetSsid = targetSsid || "";
  }

  function networkObjects(device: WifiDevice): var {
    return device && device.networks && device.networks.values ? device.networks.values : [];
  }

  function wifiDevice(): WifiDevice {
    const devices = Networking.devices && Networking.devices.values ? Networking.devices.values : [];
    for (let index = 0; index < devices.length; index += 1) {
      if (devices[index] && devices[index].type === DeviceType.Wifi)
        return devices[index];
    }
    return null;
  }

  function signalPercent(network: var): int {
    return Math.max(0, Math.min(100, Math.round(Number(network.signalStrength || 0) * 100)));
  }

  function isOpenLikeSecurity(security: int): bool {
    return security === WifiSecurityType.Open || security === WifiSecurityType.Owe;
  }

  function isPskSecurity(security: int): bool {
    return security === WifiSecurityType.WpaPsk || security === WifiSecurityType.Wpa2Psk || security === WifiSecurityType.Sae;
  }

  function networkName(network: var): string {
    return String(network && network.name !== undefined ? network.name : "");
  }

  function targetSsid(target: var): string {
    if (typeof target === "string")
      return target;
    try {
      if (target && target.ssid !== undefined)
        return String(target.ssid || "");
      if (target && target.name !== undefined)
        return String(target.name || "");
    } catch (error) {
      return "";
    }
    return "";
  }

  function betterConnectionTarget(candidate: var, current: var, password: string): bool {
    if (!current)
      return true;
    if (candidate.connected !== current.connected)
      return candidate.connected;
    if (candidate.known !== current.known)
      return candidate.known;
    if (password !== "" && isPskSecurity(candidate.security) !== isPskSecurity(current.security))
      return isPskSecurity(candidate.security);
    return signalPercent(candidate) > signalPercent(current);
  }

  function networkForSsid(ssid: string, password: string): WifiNetwork {
    if (ssid === "")
      return null;
    const candidates = networkObjects(currentWifiDevice || wifiDevice());
    let match = null;
    for (let index = 0; index < candidates.length; index += 1) {
      const network = candidates[index];
      if (!network || networkName(network) !== ssid)
        continue;
      if (betterConnectionTarget(network, match, password))
        match = network;
    }
    return match;
  }

  function networkFromTarget(target: var, password: string): WifiNetwork {
    if (target && typeof target !== "string") {
      try {
        if (target.sourceNetwork)
          return target.sourceNetwork;
        if (target.name !== undefined && target.connect)
          return target;
      } catch (error) {
        return networkForSsid(targetSsid(target), password);
      }
    }
    return networkForSsid(targetSsid(target), password);
  }

  function clearRecoveredError(): void {
    if (lastError === "" || pendingSsid !== "" || projection.networkStateChanging)
      return;
    if (lastErrorContext === "connect" || lastErrorContext === "password" || lastErrorContext === "unsupported") {
      if (connectedSsid !== "" && (lastErrorTargetSsid === "" || connectedSsid === lastErrorTargetSsid))
        clearLastError();
      return;
    }
    if (lastErrorContext !== "adapter" && enabled && hardwareEnabled && currentWifiDevice
        && (connectedSsid !== "" || networks.length > 0))
      clearLastError();
  }

  function synchronizeOperationState(): void {
    clearRecoveredError();
    if (pendingSsid !== "" && connectedSsid === pendingSsid) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
      operationBusy = false;
      clearLastError();
      return;
    }

    if (pendingSsid === "" || operationBusy)
      return;
    const sourceNetworks = networkObjects(currentWifiDevice);
    let pendingChanging = false;
    for (let index = 0; index < sourceNetworks.length; index += 1) {
      if (sourceNetworks[index] && networkName(sourceNetworks[index]) === pendingSsid && sourceNetworks[index].stateChanging) {
        pendingChanging = true;
        break;
      }
    }
    if (!pendingChanging) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
    }
  }

  function refresh(): void {
    serviceRefreshScheduled = false;
    const device = wifiDevice();
    if (currentWifiDevice && currentWifiDevice !== device)
      currentWifiDevice.scannerEnabled = false;
    currentWifiDevice = device;
    if (device)
      device.scannerEnabled = scanRequested && enabled && hardwareEnabled;
    projection.device = device;
    projection.refresh();
    ready = true;
    if (!device) {
      setLastError(noAdapterError, "adapter", "");
      return;
    }
    if (lastErrorContext === "adapter")
      clearLastError();
    synchronizeOperationState();
  }

  function scheduleRefresh(): void {
    if (serviceRefreshScheduled)
      return;
    serviceRefreshScheduled = true;
    Qt.callLater(root.flushScheduledRefresh);
  }

  function flushScheduledRefresh(): void {
    if (serviceRefreshScheduled)
      refresh();
  }

  function showMenu(): void {
    refresh();
    if (enabled && hardwareEnabled && currentWifiDevice)
      scan();
  }

  function scan(): void {
    const device = currentWifiDevice || wifiDevice();
    if (!device) {
      refresh();
      setLastError(noAdapterError, "adapter", "");
      return;
    }
    if (!enabled || !hardwareEnabled) {
      refresh();
      return;
    }
    clearLastError();
    scanRequested = true;
    scanFeedbackTimer.restart();
    refresh();
  }

  function stopScan(): void {
    scanRequested = false;
    scanFeedbackTimer.stop();
    if (currentWifiDevice)
      currentWifiDevice.scannerEnabled = false;
  }

  function setEnabledState(nextState: bool): void {
    operationBusy = true;
    operationTimer.restart();
    clearLastError();
    try {
      Networking.wifiEnabled = nextState;
    } catch (error) {
      operationBusy = false;
      setLastError(`Unable to ${nextState ? "enable" : "disable"} Wi-Fi: ${error}`, "toggle", "");
    }
    refresh();
  }

  function connectNetwork(target: var, password: string): void {
    const submittedPassword = String(password || "");
    const ssid = targetSsid(target);
    if (ssid === "")
      return;
    const network = networkFromTarget(target, submittedPassword);
    if (!network) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
      operationBusy = false;
      setLastError(`${ssid} is no longer available.`, "connect", ssid);
      return;
    }

    let connectAction = null;
    if (isPskSecurity(network.security) && submittedPassword !== "")
      connectAction = function () { network.connectWithPsk(submittedPassword); };
    else if (network.known || isOpenLikeSecurity(network.security))
      connectAction = function () { network.connect(); };
    else if (isPskSecurity(network.security)) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
      operationBusy = false;
      setLastError(`Password required for ${ssid}.`, "password", ssid);
      return;
    } else {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
      operationBusy = false;
      setLastError(`Connection for ${WifiSecurityType.toString(network.security)} networks is not supported yet.`, "unsupported", ssid);
      return;
    }

    pendingSsid = networkName(network);
    pendingPasswordSubmitted = submittedPassword !== "";
    operationBusy = true;
    operationTimer.restart();
    clearLastError();
    try {
      connectAction();
    } catch (error) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
      operationBusy = false;
      setLastError(`Unable to connect to ${ssid}: ${error}`, "connect", ssid);
    }
    projection.scheduleRefresh();
  }

  function connectionFailureText(reason: int): string {
    if (reason === ConnectionFailReason.NoSecrets)
      return "";
    if (reason === ConnectionFailReason.WifiAuthTimeout)
      return "Wi-Fi authentication timed out.";
    if (reason === ConnectionFailReason.WifiNetworkLost)
      return "Wi-Fi network lost.";
    if (reason === ConnectionFailReason.WifiClientDisconnected)
      return "Wi-Fi client disconnected.";
    if (reason === ConnectionFailReason.WifiClientFailed)
      return "Wi-Fi client failed.";
    const label = ConnectionFailReason.toString(reason);
    return label && label !== "Unknown" ? `Connection failed: ${label}.` : "Unable to connect.";
  }

  function handleConnectionFailed(network: WifiNetwork, reason: int): void {
    const ssid = networkName(network);
    const targetName = ssid !== "" ? ssid : pendingSsid;
    const passwordSubmitted = pendingPasswordSubmitted;
    if (pendingSsid === "" || pendingSsid === targetName) {
      pendingSsid = "";
      pendingPasswordSubmitted = false;
    }
    operationBusy = false;
    refresh();
    if (reason !== ConnectionFailReason.NoSecrets) {
      setLastError(`${targetName}: ${connectionFailureText(reason)}`, "connect", targetName);
      return;
    }
    setLastError(passwordSubmitted ? `Incorrect or missing password for ${targetName}.` : `Password required for ${targetName}.`, "connect", targetName);
    if (network && isPskSecurity(network.security))
      passwordRequested(network);
  }

  WifiModelProjection {
    id: projection
    enabled: root.enabled
    hardwareEnabled: root.hardwareEnabled
    onConnectionFailed: (network, reason) => root.handleConnectionFailed(network, reason)
  }

  Connections {
    target: Networking
    function onWifiEnabledChanged() { root.scheduleRefresh(); }
    function onWifiHardwareEnabledChanged() { root.scheduleRefresh(); }
  }

  Connections {
    target: Networking.devices
    ignoreUnknownSignals: true
    function onValuesChanged() { root.scheduleRefresh(); }
    function onObjectInsertedPost() { root.scheduleRefresh(); }
    function onObjectRemovedPost() { root.scheduleRefresh(); }
  }

  Connections {
    target: projection
    function onConnectedSsidChanged() { root.synchronizeOperationState(); }
    function onNetworkStateChangingChanged() { root.synchronizeOperationState(); }
    function onNetworksChanged() { root.clearRecoveredError(); }
  }

  Timer {
    id: scanFeedbackTimer
    interval: 7000
    repeat: false
  }

  Timer {
    id: operationTimer
    interval: 1200
    repeat: false
    onTriggered: {
      root.operationBusy = false;
      root.refresh();
    }
  }
}
