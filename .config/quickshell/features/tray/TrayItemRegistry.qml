pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray

Item {
  id: root

  readonly property var attentionItems: internalAttentionItems
  readonly property var activeItems: internalActiveItems
  readonly property var passiveItems: internalPassiveItems
  readonly property int attentionCount: internalAttentionItems.length
  readonly property int activeCount: internalActiveItems.length
  readonly property int passiveCount: internalPassiveItems.length
  readonly property int itemCount: internalItemCount
  readonly property int revision: internalRevision
  readonly property bool hasAttention: attentionCount > 0
  readonly property bool hasItems: itemCount > 0

  property var internalAttentionItems: []
  property var internalActiveItems: []
  property var internalPassiveItems: []
  property int internalItemCount: 0
  property int internalRevision: 0

  function refresh(): void {
    const attention = [];
    const active = [];
    const passive = [];
    let count = 0;

    // qmllint disable missing-property
    const values = SystemTray.items.values || [];
    for (let index = 0; index < values.length; index += 1) {
      const item = values[index];
      if (!item)
        continue;
      count += 1;
      if (item.status === Status.NeedsAttention)
        attention.push(item);
      else if (item.status === Status.Active)
        active.push(item);
      else if (item.status === Status.Passive)
        passive.push(item);
    }
    // qmllint enable missing-property

    internalAttentionItems = attention;
    internalActiveItems = active;
    internalPassiveItems = passive;
    internalItemCount = count;
    internalRevision += 1;
  }

  Component.onCompleted: refresh()

  Instantiator {
    model: SystemTray.items

    delegate: Item {
      id: trackedItem

      required property var modelData
      visible: false
      width: 0
      height: 0

      Connections {
        target: trackedItem.modelData
        ignoreUnknownSignals: true
        function onStatusChanged() { Qt.callLater(root.refresh); }
        function onReady() { Qt.callLater(root.refresh); }
      }
    }

    onObjectAdded: Qt.callLater(root.refresh)
    onObjectRemoved: Qt.callLater(root.refresh)
  }
}
