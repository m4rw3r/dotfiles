pragma ComponentBehavior: Bound

import QtQuick

QtObject {
  id: root

  enum Level { None, Low, Critical }

  property bool available: false
  property bool onBattery: false
  property real charge: 1
  property int highestLevel: BatteryWarningController.Level.None

  signal warningRequested(int level, int percentage)
  signal clearRequested()

  function evaluate(): void {
    if (!available)
      return;
    if (!onBattery) {
      highestLevel = BatteryWarningController.Level.None;
      clearRequested();
      return;
    }
    if (!Number.isFinite(charge) || charge < 0 || charge > 1)
      return;

    const level = charge <= 0.10 ? BatteryWarningController.Level.Critical
      : (charge <= 0.20 ? BatteryWarningController.Level.Low : BatteryWarningController.Level.None);
    if (level <= highestLevel)
      return;

    highestLevel = level;
    warningRequested(level, Math.round(charge * 100));
  }

  onAvailableChanged: Qt.callLater(root.evaluate)
  onOnBatteryChanged: Qt.callLater(root.evaluate)
  onChargeChanged: Qt.callLater(root.evaluate)
  Component.onCompleted: Qt.callLater(root.evaluate)
}
