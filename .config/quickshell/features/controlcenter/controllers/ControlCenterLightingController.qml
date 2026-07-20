pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter.services as Services

Item {
  id: root

  required property Services.LightingService service
  readonly property bool commandAvailable: service.commandAvailable
  readonly property bool available: service.available
  readonly property int levelIndex: indexForLevel(service.level)
  readonly property string levelLabel: labelForIndex(levelIndex)
  readonly property string lastError: service.lastError
  readonly property var options: [
    { title: "Off", index: 0, dividerVisible: true },
    { title: "Low", index: 1, dividerVisible: true },
    { title: "Medium", index: 2, dividerVisible: true },
    { title: "High", index: 3, dividerVisible: false }
  ]
  readonly property int pendingOperationCount: service.pendingOperationCount
  readonly property bool readyToUnload: service.readyToUnload

  function indexForLevel(level: string): int {
    if (level === "high") return 3;
    if (level === "medium") return 2;
    if (level === "low") return 1;
    return 0;
  }

  function keyForIndex(index: int): string {
    if (index === 3) return "high";
    if (index === 2) return "medium";
    if (index === 1) return "low";
    return "off";
  }

  function labelForIndex(index: int): string {
    if (index === 3) return "High";
    if (index === 2) return "Medium";
    if (index === 1) return "Low";
    return "Off";
  }

  function refresh(): void { service.refresh(); }

  function setLevel(index: int): void {
    if (available)
      service.applyLevel(keyForIndex(index));
  }
}
