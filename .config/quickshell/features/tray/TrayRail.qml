pragma ComponentBehavior: Bound

import QtQuick
import "../../core/models/DelegateModelPolicy.js" as DelegateModelPolicy
import qs.theme
import qs.ui.primitives as Ui

FocusScope {
  id: root

  required property int mode
  required property TrayItemRegistry items
  required property TrayNativeMenu nativeMenu
  required property bool companion
  required property bool forcedVisible
  required property bool delegateModelActive
  readonly property bool expanded: mode === TrayStateController.Mode.Expanded
  readonly property bool introRunning: introAnimation.running
  property bool showPassive: false
  readonly property bool showPlaceholder: !items.hasItems || (forcedVisible && !items.hasAttention && !expanded)
  property real offsetX: 0

  signal dismissRequested()
  signal expandRequested()

  implicitWidth: railSurface.implicitWidth
  implicitHeight: railSurface.implicitHeight

  Keys.onEscapePressed: {
    if (expanded)
      dismissRequested();
  }

  function modelFor(values: var): var {
    return DelegateModelPolicy.valuesWhenActive(delegateModelActive, values);
  }

  function triggerIntro(): void {
    offsetX = companion ? 12 : 18;
    root.opacity = 0;
    introAnimation.restart();
  }

  Component.onCompleted: triggerIntro()
  onModeChanged: {
    if (!expanded)
      showPassive = false;
    triggerIntro();
  }
  onCompanionChanged: triggerIntro()

  ParallelAnimation {
    id: introAnimation

    NumberAnimation {
      target: root
      property: "offsetX"
      to: 0
      duration: Theme.motionBase
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "opacity"
      to: 1
      duration: Theme.motionFast
      easing.type: Easing.OutCubic
    }
  }

  transform: Translate { x: root.offsetX }

  Ui.UiSurface {
    id: railSurface

    width: implicitWidth
    implicitWidth: root.expanded ? 104 : 60
    implicitHeight: railColumn.implicitHeight + Theme.insetSm * 2
    tone: Ui.UiSurface.Tone.PanelOverlay
    radius: Theme.radiusLg
    border.width: Theme.stroke
    border.color: Theme.borderStrong

    Column {
      id: railColumn

      width: parent.width - Theme.insetSm * 2
      anchors.top: parent.top
      anchors.topMargin: Theme.insetSm
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Theme.gapXs

      TrayItemButton {
        visible: root.showPlaceholder && !root.expanded
        nativeMenu: root.nativeMenu
        item: null
        attention: root.items.hasAttention
        peekButton: true
        expanded: root.expanded
        placeholder: true
        onExpandRequested: root.expandRequested()
      }

      TrayItemButton {
        visible: root.expanded
        nativeMenu: root.nativeMenu
        item: null
        attention: false
        peekButton: false
        expanded: root.expanded
        placeholder: true
        iconName: "x"
        onPrimaryTriggered: root.dismissRequested()
      }

      Rectangle {
        visible: root.expanded && root.items.hasItems
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      Repeater {
        model: root.modelFor(root.items.attentionItems)

        delegate: TrayItemButton {
          required property var modelData
          nativeMenu: root.nativeMenu
          item: modelData
          attention: true
          peekButton: !root.expanded
          expanded: root.expanded
          onExpandRequested: root.expandRequested()
        }
      }

      Rectangle {
        visible: root.expanded && root.items.attentionCount > 0 && root.items.activeCount > 0
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      Repeater {
        model: root.expanded ? root.modelFor(root.items.activeItems) : []

        delegate: TrayItemButton {
          required property var modelData
          nativeMenu: root.nativeMenu
          item: modelData
          attention: false
          peekButton: false
          expanded: root.expanded
        }
      }

      Rectangle {
        visible: root.expanded && root.items.passiveCount > 0
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      TrayItemButton {
        visible: root.expanded && root.items.passiveCount > 0
        nativeMenu: root.nativeMenu
        item: null
        attention: false
        peekButton: false
        expanded: root.expanded
        placeholder: true
        iconName: root.showPassive ? "chevron-up" : "more-horizontal"
        onPrimaryTriggered: root.showPassive = !root.showPassive
      }

      Repeater {
        model: root.expanded && root.showPassive ? root.modelFor(root.items.passiveItems) : []

        delegate: TrayItemButton {
          required property var modelData
          nativeMenu: root.nativeMenu
          item: modelData
          attention: false
          peekButton: false
          expanded: root.expanded
        }
      }

      Ui.UiText {
        visible: root.expanded && !root.items.hasItems
        width: parent.width
        text: "No tray\nitems"
        size: Ui.UiText.Size.ExtraSmall
        tone: Ui.UiText.Tone.Subtle
        horizontalAlignment: Text.AlignHCenter
      }
    }
  }
}
