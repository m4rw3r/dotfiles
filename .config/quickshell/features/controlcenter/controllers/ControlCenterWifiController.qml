pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.features.controlcenter.services as Services

Scope {
  id: root

  required property Services.WifiService service
  required property bool initialLoadDeadlineElapsed
  readonly property bool ready: service.ready
  readonly property bool enabled: service.enabled
  readonly property bool hardwareEnabled: service.hardwareEnabled
  readonly property bool scanning: service.scanning
  readonly property bool busy: service.busy
  readonly property var networks: service.networks
  readonly property string connectedSsid: service.connectedSsid
  readonly property int connectedSignal: service.connectedSignal
  readonly property string lastError: service.lastError
  readonly property int pendingOperationCount: service.pendingOperationCount
  readonly property bool readyToUnload: service.readyToUnload
  property string password: ""
  readonly property string passwordTarget: internalPasswordTarget
  property string internalPasswordTarget: ""
  property var passwordNetwork: null

  function tileTitle(): string {
    return ready && enabled && connectedSsid !== "" ? connectedSsid : "Wi-Fi";
  }

  function signalDbm(signalPercent: int): int {
    return Math.round(signalPercent / 2 - 100);
  }

  function heroHint(): string {
    if (!ready)
      return initialLoadDeadlineElapsed ? "Loading Wi-Fi..." : "";
    if (!hardwareEnabled)
      return "Wi-Fi hardware is blocked.";
    if (!enabled)
      return "Wi-Fi is off";
    if (connectedSsid !== "")
      return `${signalDbm(connectedSignal)} dBm signal`;
    if (networks.length > 0)
      return `${networks.length} networks available`;
    return lastError !== "" ? "Unavailable" : "No networks available";
  }

  function networkSubtitle(network: var): string {
    if (!network)
      return "";
    const security = network.security !== "" ? network.security : "open";
    return `${signalDbm(network.signal)} dBm, ${security}${network.known ? ", saved" : ""}`;
  }

  function showMenu(): void { service.showMenu(); }
  function toggleEnabled(): void { service.setEnabledState(!service.enabled); }
  function scan(): void { service.scan(); }

  function beginConnect(network: var): void {
    if (!network)
      return;
    service.clearLastError();
    if (!network.passwordRequired) {
      cancelPassword();
      service.connectNetwork(network, "");
      return;
    }
    internalPasswordTarget = network.ssid;
    passwordNetwork = network;
    password = "";
  }

  function submitPassword(): void {
    if (internalPasswordTarget !== "" && password !== "")
      service.connectNetwork(passwordNetwork || internalPasswordTarget, password);
  }

  function cancelPassword(): void {
    internalPasswordTarget = "";
    passwordNetwork = null;
    password = "";
  }

  function prepareForClose(): void {
    cancelPassword();
    service.stopScan();
  }

  Connections {
    target: root.service
    function onConnectedSsidChanged() { root.cancelPassword(); }
  }
}
