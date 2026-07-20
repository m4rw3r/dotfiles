pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.features.controlcenter.services as Services

Scope {
  id: root

  required property Services.BluetoothService service
  readonly property bool adapterAvailable: !!service.adapter
  readonly property bool enabled: service.enabled
  readonly property bool discovering: service.discovering
  readonly property bool busy: service.busy
  readonly property bool blocked: service.blocked
  readonly property bool hardBlocked: service.hardBlocked
  readonly property bool unblockAvailable: service.unblockAvailable
  readonly property var devices: service.devices
  readonly property int connectedCount: service.connectedCount
  readonly property int availableCount: service.availableCount
  readonly property string lastError: service.lastError
  readonly property int pendingOperationCount: service.pendingOperationCount
  readonly property bool readyToUnload: service.readyToUnload

  function tileTitle(): string {
    return connectedCount === 0 ? "Bluetooth" : (connectedCount === 1 ? "1 Device" : `${connectedCount} Devices`);
  }

  function tileSubtitle(): string {
    if (!adapterAvailable) return "Unavailable";
    if (busy) return "Unblocking...";
    if (hardBlocked) return "Hardware Blocked";
    if (blocked) return service.blockStateKnown ? "Blocked" : "Checking Block";
    if (!enabled) return "Off";
    return discovering ? "Scanning" : "Ready";
  }

  function blockedMessage(): string {
    if (!blocked) return "";
    if (busy) return "Unblocking Bluetooth...";
    if (hardBlocked) return "Bluetooth is blocked by hardware or firmware airplane mode.";
    if (!service.blockStateKnown) return "Checking Bluetooth block state...";
    return "Bluetooth is blocked by rfkill. Unblock will try to clear it.";
  }

  function primaryActionText(): string {
    if (busy) return "Unblocking...";
    if (hardBlocked) return "Blocked";
    if (blocked) return service.blockStateKnown ? "Unblock" : "Checking...";
    return enabled ? "Turn Off" : "Turn On";
  }

  function clean(value: var): string { return String(value || "").trim(); }
  function isIdentifier(value: var): bool { return /^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(clean(value)); }

  function deviceTitle(device: BluetoothDevice): string {
    if (!device) return "";
    const alias = clean(device.name);
    const name = clean(device.deviceName);
    const address = clean(device.address);
    if (alias !== "" && !isIdentifier(alias)) return alias;
    if (name !== "" && !isIdentifier(name)) return name;
    return alias || name || address;
  }

  function addressLabel(device: BluetoothDevice): string {
    if (!device) return "";
    const title = deviceTitle(device);
    const address = clean(device.address);
    return address === "" || title === address ? "" : address;
  }

  function connectedSubtitle(device: BluetoothDevice): string {
    if (!device) return "";
    const parts = [device.batteryAvailable ? `${Math.round(device.battery * 100)}% battery` : "Connected"];
    const address = addressLabel(device);
    if (address !== "") parts.push(address);
    return parts.join(" - ");
  }

  function availableSubtitle(device: BluetoothDevice): string {
    if (!device) return "";
    const parts = [device.paired || device.bonded ? "Paired" : "Available"];
    const address = addressLabel(device);
    if (address !== "") parts.push(address);
    return parts.join(" - ");
  }

  function toggleEnabled(): void { service.toggleEnabled(); }
  function toggleDiscovery(): void { service.setDiscoveryEnabled(!service.discovering); }
  function connectDevice(device: BluetoothDevice): void { if (device) device.connect(); }
  function disconnectDevice(device: BluetoothDevice): void { if (device) device.disconnect(); }
  function pairDevice(device: BluetoothDevice): void { if (device) device.pair(); }
  function prepareForClose(): void { service.stopDiscovery(); }
}
