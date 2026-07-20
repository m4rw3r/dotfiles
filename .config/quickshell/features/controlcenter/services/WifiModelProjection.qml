pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import Quickshell
import Quickshell.Networking
import "WifiModelPolicy.js" as WifiModelPolicy

Scope {
  id: root

  property WifiDevice device: null
  required property bool enabled
  required property bool hardwareEnabled
  readonly property var networks: internalNetworks
  readonly property string connectedSsid: internalConnectedSsid
  readonly property int connectedSignal: internalConnectedSignal
  readonly property bool networkStateChanging: internalNetworkStateChanging
  readonly property bool refreshScheduled: internalRefreshScheduled

  property var internalNetworks: []
  property string internalConnectedSsid: ""
  property int internalConnectedSignal: 0
  property bool internalNetworkStateChanging: false
  property bool internalRefreshScheduled: false

  signal connectionFailed(WifiNetwork network, int reason)

  function networkObjects(): var {
    return device && device.networks && device.networks.values ? device.networks.values : [];
  }

  function signalPercent(network: var): int {
    return Math.max(0, Math.min(100, Math.round(Number(network.signalStrength || 0) * 100)));
  }

  function networkName(network: var): string {
    return String(network && network.name !== undefined ? network.name : "");
  }

  function isOpenLikeSecurity(security: int): bool {
    return security === WifiSecurityType.Open || security === WifiSecurityType.Owe;
  }

  function isPskSecurity(security: int): bool {
    return security === WifiSecurityType.WpaPsk || security === WifiSecurityType.Wpa2Psk || security === WifiSecurityType.Sae;
  }

  function securityLabel(network: var): string {
    return !network || network.security === WifiSecurityType.Open ? "" : WifiSecurityType.toString(network.security);
  }

  function refresh(): void {
    internalRefreshScheduled = false;
    if (!device || !enabled || !hardwareEnabled) {
      if (internalNetworks.length !== 0)
        internalNetworks = [];
      internalConnectedSsid = "";
      internalConnectedSignal = 0;
      internalNetworkStateChanging = false;
      return;
    }

    const sourceNetworks = networkObjects();
    const winners = {};
    for (let index = 0; index < sourceNetworks.length; index += 1) {
      const sourceNetwork = sourceNetworks[index];
      const ssid = networkName(sourceNetwork);
      if (ssid === "")
        continue;
      const candidate = {
        sourceNetwork,
        signal: signalPercent(sourceNetwork),
        active: !!sourceNetwork.connected,
        known: !!sourceNetwork.known
      };
      const key = `${ssid}\u0000${sourceNetwork.security}`;
      if (WifiModelPolicy.preferDisplayedCandidate(candidate, winners[key]))
        winners[key] = candidate;
    }

    const previousRows = {};
    for (let index = 0; index < internalNetworks.length; index += 1) {
      const row = internalNetworks[index];
      previousRows[`${row.ssid}\u0000${row.securityType}`] = row;
    }

    const nextNetworks = [];
    const keys = Object.keys(winners);
    for (let index = 0; index < keys.length; index += 1) {
      const key = keys[index];
      const winner = winners[key];
      const sourceNetwork = winner.sourceNetwork;
      const ssid = networkName(sourceNetwork);
      const securityType = sourceNetwork.security;
      const candidate = {
        active: winner.active,
        bssid: "",
        ssid,
        signal: winner.signal,
        security: securityLabel(sourceNetwork),
        secure: !isOpenLikeSecurity(securityType),
        known: winner.known,
        sourceNetwork,
        securityType,
        passwordRequired: !winner.known && isPskSecurity(securityType),
        passwordConnectSupported: isPskSecurity(securityType),
        unsupportedSecurity: !winner.known && !isOpenLikeSecurity(securityType) && !isPskSecurity(securityType)
      };
      const previous = previousRows[key];
      nextNetworks.push(previous && WifiModelPolicy.rowsEquivalent(previous, candidate) ? previous : candidate);
    }
    nextNetworks.sort(WifiModelPolicy.compareRows);

    let activeSsid = "";
    let activeSignal = 0;
    let changing = false;
    for (let index = 0; index < nextNetworks.length; index += 1) {
      const row = nextNetworks[index];
      if (row.active && (activeSsid === "" || row.signal > activeSignal)) {
        activeSsid = row.ssid;
        activeSignal = row.signal;
      }
    }
    for (let index = 0; index < sourceNetworks.length; index += 1) {
      if (sourceNetworks[index] && sourceNetworks[index].stateChanging)
        changing = true;
    }

    if (!WifiModelPolicy.listsEquivalent(internalNetworks, nextNetworks))
      internalNetworks = nextNetworks;
    internalConnectedSsid = activeSsid;
    internalConnectedSignal = activeSignal;
    internalNetworkStateChanging = changing;
  }

  function scheduleRefresh(): void {
    if (internalRefreshScheduled)
      return;
    internalRefreshScheduled = true;
    Qt.callLater(root.flushScheduledRefresh);
  }

  function flushScheduledRefresh(): void {
    if (internalRefreshScheduled)
      refresh();
  }

  onDeviceChanged: refresh()
  onEnabledChanged: refresh()
  onHardwareEnabledChanged: refresh()

  Connections {
    target: root.device
    ignoreUnknownSignals: true
    function onScannerEnabledChanged() { root.scheduleRefresh(); }
    function onConnectedChanged() { root.scheduleRefresh(); }
    function onStateChanged() { root.scheduleRefresh(); }
  }

  Connections {
    target: root.device && root.device.networks ? root.device.networks : null
    ignoreUnknownSignals: true
    function onValuesChanged() { root.scheduleRefresh(); }
    function onObjectInsertedPost() { root.scheduleRefresh(); }
    function onObjectRemovedPost() { root.scheduleRefresh(); }
  }

  Instantiator {
    model: root.device && root.device.networks ? root.device.networks : null

    delegate: Scope {
      id: watcher
      required property WifiNetwork modelData
      readonly property WifiNetwork network: modelData

      Connections {
        target: watcher.network
        ignoreUnknownSignals: true
        function onConnectionFailed(reason) {
          root.scheduleRefresh();
          root.connectionFailed(watcher.network, reason);
        }
        function onConnectedChanged() { root.scheduleRefresh(); }
        function onKnownChanged() { root.scheduleRefresh(); }
        function onStateChanged() { root.scheduleRefresh(); }
        function onStateChangingChanged() { root.scheduleRefresh(); }
        function onSignalStrengthChanged() { root.scheduleRefresh(); }
        function onSecurityChanged() { root.scheduleRefresh(); }
      }
    }
  }
}
