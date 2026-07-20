pragma ComponentBehavior: Bound

import QtQuick
import "policies/TrayStatePolicy.js" as TrayStatePolicy

Item {
  id: root

  enum Mode {
    Hidden,
    Peek,
    Expanded
  }

  readonly property TrayItemRegistry items: registry
  readonly property int mode: internalMode
  readonly property bool userPinned: internalUserPinned
  readonly property bool peekForced: internalPeekForced
  readonly property bool hasAttention: registry.hasAttention
  readonly property bool hasItems: registry.hasItems

  property int internalMode: TrayStateController.Mode.Hidden
  property bool internalUserPinned: false
  property bool internalPeekForced: false

  function apply(nextState: var): void {
    if (!nextState)
      return;
    internalMode = nextState.mode;
    internalUserPinned = !!nextState.userPinned;
    internalPeekForced = !!nextState.peekForced;
  }

  function collapseToPeekOrHidden(): void {
    apply(TrayStatePolicy.collapse(hasAttention, internalPeekForced));
  }

  function openFromPeek(): void {
    apply(TrayStatePolicy.openFromPeek());
  }

  function openFromControlCenter(): void {
    apply(TrayStatePolicy.openFromControlCenter());
  }

  function toggleFromControlCenter(): void {
    if (internalMode === TrayStateController.Mode.Expanded)
      close();
    else
      openFromControlCenter();
  }

  function forcePeek(): void {
    apply(TrayStatePolicy.forcePeek());
  }

  function close(): void {
    apply(TrayStatePolicy.close(hasAttention));
  }

  function open(): void {
    apply(TrayStatePolicy.open());
  }

  function toggle(): void {
    apply(TrayStatePolicy.toggle(internalMode, hasAttention));
  }

  onHasAttentionChanged: apply(TrayStatePolicy.attentionChanged(
    internalMode, hasAttention, internalUserPinned, internalPeekForced))

  TrayItemRegistry {
    id: registry
  }
}
