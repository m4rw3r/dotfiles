pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "theme"
import "ui/primitives"
import "DelegateModelPolicy.js" as DelegateModelPolicy

FocusScope {
  id: root

  property string mode: "peek"
  property bool controlCenterOpen: false
  property bool forcedVisible: false
  property bool showPassive: false
  property bool delegateModelActive: true
  property var panelWindow: null
  property var stateController: null
  readonly property bool expanded: mode === "expanded"
  readonly property bool hasAnyItems: stateController ? stateController.hasItems : false
  readonly property int urgentCount: stateController ? stateController.attentionCount : 0
  readonly property int activeCount: stateController ? stateController.activeCount : 0
  readonly property int passiveCount: stateController ? stateController.passiveCount : 0
  readonly property bool hasAttention: stateController ? stateController.hasAttention : false
  readonly property bool showPlaceholder: !hasAnyItems || (forcedVisible && !hasAttention && !expanded)
  readonly property bool nativeMenuOpen: trayMenuAnchor.visible
  property bool nativeMenuClosePending: false
  property real offsetX: 0

  signal dismissRequested
  signal expandRequested

  implicitWidth: railSurface.implicitWidth
  implicitHeight: railSurface.implicitHeight

  Keys.onEscapePressed: {
    if (expanded)
      dismissRequested();
  }

  function openMenu(item, target) {
    if (!item || !item.hasMenu || !item.menu || !panelWindow || !panelWindow.visible || !panelWindow.contentItem || !target)
      return;

    closeNativeMenu();
    const point = target.mapToItem(panelWindow.contentItem, target.width, Math.round(target.height / 2));
    trayMenuAnchor.menu = item.menu;
    trayMenuAnchor.anchor.window = panelWindow;
    trayMenuAnchor.anchor.rect.x = Math.round(point.x);
    trayMenuAnchor.anchor.rect.y = Math.round(point.y);
    trayMenuAnchor.anchor.rect.width = 1;
    trayMenuAnchor.anchor.rect.height = 1;
    trayMenuAnchor.open();
  }

  function closeNativeMenu() {
    if (!trayMenuAnchor.visible) {
      nativeMenuClosePending = false;
      return;
    }

    nativeMenuClosePending = true;
    trayMenuAnchor.close();
  }

  function triggerIntro() {
    offsetX = controlCenterOpen ? 12 : 18;
    root.opacity = 0;
    introAnimation.restart();
  }

  function systemTrayValues() {
    const items = [];

    // qmllint disable missing-property
    const values = SystemTray.items.values;
    if (values) {
      for (let i = 0; i < values.length; i += 1) {
        const item = values[i];
        if (item)
          items.push(item);
      }
    } else {
      const count = Number(SystemTray.items.count || 0);
      for (let i = 0; i < count; i += 1) {
        const item = SystemTray.items.get(i);
        if (item)
          items.push(item);
      }
    }
    // qmllint enable missing-property

    return items;
  }

  function itemsWithStatus(status) {
    const revision = root.stateController ? root.stateController.revision : 0;
    // Keep this binding reactive to status-only changes observed by TrayStateController.
    void revision;

    if (!root.delegateModelActive)
      return DelegateModelPolicy.trayItemsWithStatus(false, null, status);

    return DelegateModelPolicy.trayItemsWithStatus(true, root.systemTrayValues(), status);
  }

  Component.onCompleted: triggerIntro()

  onModeChanged: {
    if (!expanded)
      showPassive = false;
    triggerIntro();
  }

  onControlCenterOpenChanged: triggerIntro()

  Connections {
    target: root.panelWindow
    ignoreUnknownSignals: true

    function onVisibleChanged() {
      if (root.panelWindow && root.panelWindow.visible)
        root.triggerIntro();
    }
  }

  QsMenuAnchor {
    id: trayMenuAnchor

    // qmllint disable missing-type
    anchor.adjustment: PopupAdjustment.All
    // qmllint enable missing-type

    onClosed: root.nativeMenuClosePending = false
    onVisibleChanged: {
      if (!visible)
        root.nativeMenuClosePending = false;
    }
  }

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

  transform: Translate {
    x: root.offsetX
  }

  component TrayItemButton: UiSurface {
    id: button

    required property var item
    required property bool attention
    required property bool peekButton
    property bool placeholder: false
    property bool holdTriggered: false
    property string iconName: ""
    readonly property bool showSecondaryArea: root.expanded && !button.placeholder && !button.peekButton && !!button.item && button.item.hasMenu
    readonly property int secondaryWidth: showSecondaryArea ? 28 : 0
    readonly property bool useTrayImage: !button.placeholder && button.iconName === "" && !!button.item

    signal primaryTriggered
    signal secondaryTriggered

    width: railColumn.width
    height: Theme.controlMd + Theme.gapXs
    radius: Theme.radiusMd
    tone: attention ? "accent" : "field"
    outlined: false
    pressed: primaryTouch.pressed || secondaryTouch.pressed
    opacity: item || placeholder ? 1 : 0.5
    border.width: Theme.stroke
    border.color: attention ? Theme.borderAccent : Theme.borderSubtle

    color: {
      if (attention)
        return pressed ? Theme.accentStrong : Theme.accent;
      return pressed ? Theme.fieldPressed : Theme.field;
    }

    function triggerPrimary(buttonCode) {
      if (button.peekButton) {
        root.expandRequested();
        return;
      }

      if (button.placeholder || !button.item) {
        button.primaryTriggered();
        return;
      }

      if (buttonCode === Qt.RightButton && button.item.hasMenu) {
        root.openMenu(button.item, button.showSecondaryArea ? secondarySlot : button);
        return;
      }

      if (button.item.onlyMenu) {
        if (button.item.hasMenu)
          root.openMenu(button.item, button.showSecondaryArea ? secondarySlot : button);
        return;
      }

      button.item.activate();
    }

    function triggerSecondary() {
      if (button.placeholder || !button.item) {
        button.secondaryTriggered();
        return;
      }

      if (button.item.hasMenu) {
        root.openMenu(button.item, secondarySlot);
        return;
      }

      if (!button.item.onlyMenu)
        button.item.activate();
    }

    Rectangle {
      visible: button.showSecondaryArea
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.right: parent.right
      width: button.secondaryWidth
      radius: Theme.radiusMd
      color: secondaryTouch.pressed ? (button.attention ? Theme.accentStrong : Theme.fieldAlt) : "transparent"
    }

    Rectangle {
      visible: button.showSecondaryArea
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.right: parent.right
      anchors.rightMargin: button.secondaryWidth
      width: Theme.stroke
      color: button.attention ? Theme.borderAccent : Theme.borderSubtle
    }

    Item {
      id: primarySlot

      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.rightMargin: button.secondaryWidth
    }

    Item {
      id: secondarySlot

      visible: button.showSecondaryArea
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.right: parent.right
      width: button.secondaryWidth
    }

    UiIcon {
      visible: !button.useTrayImage
      anchors.centerIn: primarySlot
      width: Theme.iconGlyphMd
      height: Theme.iconGlyphMd
      name: button.iconName !== "" ? button.iconName : (button.placeholder ? (root.expanded ? "panel-right-open" : "panel-right") : String(button.item.icon || "panel-right"))
      strokeColor: button.attention ? Theme.textOnAccent : Theme.text
    }

    ResolvedIconImage {
      visible: button.useTrayImage
      anchors.centerIn: primarySlot
      implicitSize: Theme.iconGlyphMd
      asynchronous: true
      mipmap: true
      icon: button.item ? String(button.item.icon || "") : ""
      desktopEntry: button.item ? String(button.item.id || "") : ""
      appName: button.item ? String(button.item.title || "") : ""
      fallback: "application-x-executable"
    }

    UiIcon {
      visible: button.showSecondaryArea
      anchors.centerIn: secondarySlot
      width: Theme.iconGlyphSm
      height: Theme.iconGlyphSm
      name: "more-horizontal"
      strokeColor: button.attention ? Theme.textOnAccent : Theme.textMuted
    }

    Rectangle {
      visible: button.attention
      width: 10
      height: 10
      radius: 5
      color: Theme.textOnAccent
      anchors.top: parent.top
      anchors.right: parent.right
      anchors.topMargin: Theme.nudge
      anchors.rightMargin: Theme.nudge
    }

    MouseArea {
      id: primaryTouch

      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.rightMargin: button.secondaryWidth
      enabled: button.placeholder || !!button.item
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      pressAndHoldInterval: 300

      onPressed: mouse => {
        button.holdTriggered = false;
        if (!button.item || button.peekButton)
          return;
        if (mouse.button === Qt.RightButton && button.item.hasMenu) {
          button.holdTriggered = true;
          root.openMenu(button.item, button.showSecondaryArea ? secondarySlot : button);
          mouse.accepted = true;
        }
      }

      onPressAndHold: {
        if (!button.item || button.peekButton || !button.item.hasMenu)
          return;
        button.holdTriggered = true;
        root.openMenu(button.item, button.showSecondaryArea ? secondarySlot : button);
      }

      onClicked: mouse => {
        if (button.holdTriggered)
          return;
        button.triggerPrimary(mouse.button);
      }
    }

    MouseArea {
      id: secondaryTouch

      visible: button.showSecondaryArea
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.right: parent.right
      width: button.secondaryWidth
      enabled: button.showSecondaryArea
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onPressed: mouse => {
        if (mouse.button === Qt.RightButton) {
          button.holdTriggered = true;
          button.triggerSecondary();
          mouse.accepted = true;
          return;
        }

        button.holdTriggered = false;
      }
      onClicked: {
        if (button.holdTriggered)
          return;
        button.triggerSecondary();
      }
    }
  }

  UiSurface {
    id: railSurface

    width: implicitWidth
    implicitWidth: root.expanded ? 104 : 60
    implicitHeight: railColumn.implicitHeight + Theme.insetSm * 2
    tone: "panelOverlay"
    outlined: false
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
        item: null
        attention: root.hasAttention
        peekButton: !root.expanded
        placeholder: true
      }

      TrayItemButton {
        visible: root.expanded
        item: null
        attention: false
        peekButton: false
        placeholder: true
        iconName: "x"
        onPrimaryTriggered: root.dismissRequested()
      }

      Rectangle {
        visible: root.expanded && (root.hasAnyItems || root.passiveCount > 0)
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      Repeater {
        model: root.itemsWithStatus(Status.NeedsAttention)

        delegate: TrayItemButton {
          required property var modelData

          item: modelData
          attention: true
          peekButton: !root.expanded
        }
      }

      Rectangle {
        visible: root.expanded && root.urgentCount > 0 && root.activeCount > 0
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      Repeater {
        model: root.expanded ? root.itemsWithStatus(Status.Active) : []

        delegate: TrayItemButton {
          required property var modelData

          item: modelData
          attention: false
          peekButton: false
        }
      }

      Rectangle {
        visible: root.expanded && root.passiveCount > 0
        width: parent.width
        height: 1
        color: Theme.divider
        opacity: 0.55
      }

      TrayItemButton {
        visible: root.expanded && root.passiveCount > 0
        item: null
        attention: false
        peekButton: false
        placeholder: true
        iconName: root.showPassive ? "chevron-up" : "more-horizontal"
        onPrimaryTriggered: root.showPassive = !root.showPassive
      }

      Repeater {
        model: root.expanded && root.showPassive ? root.itemsWithStatus(Status.Passive) : []

        delegate: TrayItemButton {
          required property var modelData

          item: modelData
          attention: false
          peekButton: false
        }
      }

      UiText {
        visible: root.expanded && !root.hasAnyItems
        width: parent.width
        text: "No tray\nitems"
        size: "xs"
        tone: "subtle"
        horizontalAlignment: Text.AlignHCenter
      }
    }
  }
}
