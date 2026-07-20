pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Pipewire
import "../../../core/models/DelegateModelPolicy.js" as DelegateModelPolicy

Item {
  id: root

  required property PwNode sink
  readonly property PwNodeAudio audio: sink && sink.audio ? sink.audio : null
  readonly property bool backendReady: Pipewire.ready
  readonly property bool ready: backendReady && !!sink && sink.ready && !!audio
  readonly property bool loading: !Pipewire.ready || (!!sink && !sink.ready)
  readonly property real pendingVolume: internalPendingVolume
  readonly property bool muted: ready && audio.muted
  readonly property string percentText: !ready ? "Unavailable" : (muted ? "Muted" : `${Math.round(normalizedVolume() * 100)}%`)
  readonly property var outputNodes: DelegateModelPolicy.audioSinks(true, Pipewire.nodes.values)
  readonly property bool readyToUnload: !commitTimer.running

  property real internalPendingVolume: 0

  function clamp(value: real): real {
    return Math.max(0, Math.min(1, Number(value) || 0));
  }

  function normalizedVolume(): real {
    return ready ? clamp(Number(audio.volume)) : 0;
  }

  function outputLabel(node: PwNode): string {
    return node ? (node.description || node.nickname || node.name || "Unknown output") : "Unknown output";
  }

  function stageVolume(value: real): void {
    if (!ready)
      return;
    internalPendingVolume = clamp(value);
    if (audio.muted)
      audio.muted = false;
    commitTimer.restart();
  }

  function commitVolume(value: real): void {
    commitTimer.stop();
    if (!ready)
      return;
    internalPendingVolume = clamp(value);
    audio.muted = false;
    audio.volume = internalPendingVolume;
  }

  function toggleMute(): void {
    if (ready)
      audio.muted = !audio.muted;
  }

  function selectOutput(node: PwNode): void {
    if (node)
      Pipewire.preferredDefaultAudioSink = node;
  }

  function refresh(): void {
    if (!commitTimer.running)
      internalPendingVolume = normalizedVolume();
  }

  function prepareForClose(): void {
    if (commitTimer.running)
      commitVolume(internalPendingVolume);
    commitTimer.stop();
  }

  onSinkChanged: {
    commitTimer.stop();
    refresh();
  }
  onAudioChanged: {
    commitTimer.stop();
    refresh();
  }
  onReadyChanged: refresh()

  Connections {
    target: Pipewire
    ignoreUnknownSignals: true
    function onReadyChanged() { root.refresh(); }
  }

  Connections {
    target: root.sink
    ignoreUnknownSignals: true
    function onReadyChanged() { root.refresh(); }
  }

  Connections {
    target: root.audio
    ignoreUnknownSignals: true
    function onVolumesChanged() { root.refresh(); }
    function onMutedChanged() { root.refresh(); }
  }

  PwObjectTracker { objects: [root.sink] }

  Timer {
    id: commitTimer
    interval: 75
    repeat: false
    onTriggered: root.commitVolume(root.internalPendingVolume)
  }
}
