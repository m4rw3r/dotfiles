import QtQuick
import QtQml.Models
import "../policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Item {
  id: root

  readonly property var model: groupOrderModel
  readonly property int count: groupOrderModel.count
  property var internalGroupsByKey: Object.create(null)
  readonly property var groupsByKey: internalGroupsByKey

  function keyAt(index: int): string {
    if (index < 0 || index >= groupOrderModel.count)
      return "";
    return String(groupOrderModel.get(index).groupKey || "");
  }

  function groupForKey(key: string): var {
    return Object.prototype.hasOwnProperty.call(internalGroupsByKey, key)
      ? internalGroupsByKey[key]
      : null;
  }

  function indexOfKey(key: string, fromIndex: int): int {
    for (let index = Math.max(0, fromIndex); index < groupOrderModel.count; index += 1) {
      if (keyAt(index) === key)
        return index;
    }
    return -1;
  }

  function reconcile(groups: var): bool {
    if (!Array.isArray(groups))
      throw new Error("Notification history groups must be an array");

    const seenKeys = Object.create(null);
    for (let index = 0; index < groups.length; index += 1) {
      const group = groups[index];
      const key = group && typeof group.key === "string" ? group.key : "";
      if (key === "" || Object.prototype.hasOwnProperty.call(seenKeys, key))
        throw new Error("Notification history groups must have unique non-empty string keys");
      seenKeys[key] = true;
    }

    const previousGroupsByKey = internalGroupsByKey;
    const nextGroupsByKey = Object.create(null);
    let payloadsChanged = Object.keys(previousGroupsByKey).length !== groups.length;

    for (let index = 0; index < groups.length; index += 1) {
      const group = groups[index];
      const key = group.key;
      const previousGroup = Object.prototype.hasOwnProperty.call(previousGroupsByKey, key)
        ? previousGroupsByKey[key]
        : null;
      const nextGroup = NotificationHistoryPolicy.groupPayloadsEqual(previousGroup, group)
        ? previousGroup
        : group;
      nextGroupsByKey[key] = nextGroup;
      if (nextGroup !== previousGroup)
        payloadsChanged = true;
    }

    let structureChanged = false;
    for (let index = groupOrderModel.count - 1; index >= 0; index -= 1) {
      if (Object.prototype.hasOwnProperty.call(seenKeys, keyAt(index)))
        continue;
      groupOrderModel.remove(index, 1);
      structureChanged = true;
    }

    if (payloadsChanged)
      internalGroupsByKey = nextGroupsByKey;

    for (let targetIndex = 0; targetIndex < groups.length; targetIndex += 1) {
      const targetKey = groups[targetIndex].key;
      if (targetIndex < groupOrderModel.count && keyAt(targetIndex) === targetKey)
        continue;

      const existingIndex = indexOfKey(targetKey, targetIndex + 1);
      if (existingIndex >= 0)
        groupOrderModel.move(existingIndex, targetIndex, 1);
      else
        groupOrderModel.insert(targetIndex, { groupKey: targetKey });
      structureChanged = true;
    }

    return structureChanged || payloadsChanged;
  }

  function clear(): void {
    reconcile([]);
  }

  ListModel {
    id: groupOrderModel

    dynamicRoles: false
  }
}
