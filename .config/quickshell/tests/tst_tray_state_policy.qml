import QtQuick
import QtTest
import "../features/tray/policies/TrayStatePolicy.js" as TrayStatePolicy

TestCase {
  name: "TrayStatePolicy"

  readonly property int hidden: 0
  readonly property int peek: 1
  readonly property int expanded: 2

  function test_attentionTransitions() {
    compare(TrayStatePolicy.attentionChanged(hidden, true, false, false), {
      mode: peek, userPinned: false, peekForced: false
    });
    compare(TrayStatePolicy.attentionChanged(peek, false, false, false), {
      mode: hidden, userPinned: false, peekForced: false
    });
  }

  function test_forcedPeekTransitions() {
    compare(TrayStatePolicy.forcePeek(), { mode: peek, userPinned: false, peekForced: true });
    compare(TrayStatePolicy.attentionChanged(peek, false, false, true), {
      mode: peek, userPinned: false, peekForced: true
    });
    compare(TrayStatePolicy.collapse(false, true), {
      mode: peek, userPinned: false, peekForced: true
    });
  }

  function test_pinnedOpenAndClose() {
    compare(TrayStatePolicy.open(), { mode: expanded, userPinned: true, peekForced: false });
    compare(TrayStatePolicy.openFromPeek(), { mode: expanded, userPinned: true, peekForced: false });
    compare(TrayStatePolicy.close(false), { mode: hidden, userPinned: false, peekForced: false });
    compare(TrayStatePolicy.close(true), { mode: peek, userPinned: false, peekForced: false });
  }

  function test_controlCenterOpenIsNotPinned() {
    compare(TrayStatePolicy.openFromControlCenter(), {
      mode: expanded, userPinned: false, peekForced: false
    });
  }

  function test_attentionWhileExpandedPreservesIntent() {
    compare(TrayStatePolicy.attentionChanged(expanded, false, true, false), {
      mode: expanded, userPinned: true, peekForced: false
    });
    compare(TrayStatePolicy.attentionChanged(expanded, true, false, false), {
      mode: expanded, userPinned: false, peekForced: false
    });
  }

  function test_toggle() {
    compare(TrayStatePolicy.toggle(hidden, false), {
      mode: expanded, userPinned: true, peekForced: false
    });
    compare(TrayStatePolicy.toggle(peek, true), {
      mode: expanded, userPinned: true, peekForced: false
    });
    compare(TrayStatePolicy.toggle(expanded, true), {
      mode: peek, userPinned: false, peekForced: false
    });
  }
}
