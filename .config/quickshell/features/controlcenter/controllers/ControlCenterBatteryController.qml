pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower

QtObject {
  id: root

  readonly property UPowerDevice device: UPower.displayDevice
  readonly property bool available: !!root.device
    && root.device.ready
    && root.device.isPresent
    && root.device.isLaptopBattery
  readonly property int percentage: root.available
    ? Math.round(Math.max(0, Math.min(1, Number(root.device.percentage) || 0)) * 100)
    : 0
  readonly property bool charging: root.available
    && (root.device.state === UPowerDeviceState.Charging
      || root.device.state === UPowerDeviceState.PendingCharge)
  readonly property string summary: root.available ? `${root.percentage}%` : "N/A"
  readonly property string iconName: root.charging ? "battery-charging" : "battery"
}
