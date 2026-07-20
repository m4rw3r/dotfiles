pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter.services as Services

Item {
  id: root

  required property Services.BrightnessService service
  readonly property bool available: service.screenAvailable
  readonly property bool settled: service.settled
  readonly property bool loading: !service.settled
  readonly property real pendingPercent: internalPendingPercent
  readonly property string lastError: service.lastError
  readonly property int pendingOperationCount: service.pendingOperationCount
  readonly property bool readyToUnload: !commitTimer.running && service.readyToUnload

  property real internalPendingPercent: 0

  function refresh(): void {
    service.refresh();
    if (!commitTimer.running)
      internalPendingPercent = service.screenPercent;
  }

  function stagePercent(value: real): void {
    internalPendingPercent = Math.max(0, Math.min(100, Number(value) || 0));
    commitTimer.restart();
  }

  function commitPercent(value: real): void {
    commitTimer.stop();
    internalPendingPercent = Math.max(0, Math.min(100, Number(value) || 0));
    service.applyScreenPercent(internalPendingPercent);
  }

  function prepareForClose(): void {
    if (commitTimer.running)
      commitPercent(internalPendingPercent);
    commitTimer.stop();
  }

  Connections {
    target: root.service
    function onScreenPercentChanged() {
      if (!commitTimer.running)
        root.internalPendingPercent = root.service.screenPercent;
    }
  }

  Timer {
    id: commitTimer
    interval: 90
    repeat: false
    onTriggered: root.commitPercent(root.internalPendingPercent)
  }
}
