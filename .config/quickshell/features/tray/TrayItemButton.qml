pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import qs.theme
import qs.ui.primitives as Ui

Ui.UiSurface {
  id: button

  required property TrayNativeMenu nativeMenu
  required property SystemTrayItem item
  required property bool attention
  required property bool peekButton
  required property bool expanded
  property bool placeholder: false
  property bool holdTriggered: false
  property string iconName: ""
  readonly property bool showSecondaryArea: expanded && !placeholder && !peekButton && !!item && item.hasMenu
  readonly property int secondaryWidth: showSecondaryArea ? 28 : 0
  readonly property bool useTrayImage: !placeholder && iconName === "" && !!item

  signal primaryTriggered()
  signal secondaryTriggered()
  signal expandRequested()

  width: parent ? parent.width : Theme.controlMd
  height: Theme.controlMd + Theme.gapXs
  radius: Theme.radiusMd
  tone: attention ? Ui.UiSurface.Tone.Accent : Ui.UiSurface.Tone.Field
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

  function triggerPrimary(buttonCode: int): void {
    if (peekButton) {
      expandRequested();
      return;
    }
    if (placeholder || !item) {
      primaryTriggered();
      return;
    }
    if (buttonCode === Qt.RightButton && item.hasMenu) {
      nativeMenu.show(item, showSecondaryArea ? secondarySlot : button);
      return;
    }
    if (item.onlyMenu) {
      if (item.hasMenu)
        nativeMenu.show(item, showSecondaryArea ? secondarySlot : button);
      return;
    }
    item.activate();
  }

  function triggerSecondary(): void {
    if (placeholder || !item) {
      secondaryTriggered();
      return;
    }
    if (item.hasMenu) {
      nativeMenu.show(item, secondarySlot);
      return;
    }
    if (!item.onlyMenu)
      item.activate();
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

  Ui.UiIcon {
    visible: !button.useTrayImage
    anchors.centerIn: primarySlot
    width: Theme.iconGlyphMd
    height: Theme.iconGlyphMd
    name: button.iconName !== "" ? button.iconName : (button.placeholder ? (button.expanded ? "panel-right-open" : "panel-right") : String(button.item.icon || "panel-right"))
    strokeColor: button.attention ? Theme.textOnAccent : Theme.text
  }

  Ui.ResolvedIconImage {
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

  Ui.UiIcon {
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
        button.nativeMenu.show(button.item, button.showSecondaryArea ? secondarySlot : button);
        mouse.accepted = true;
      }
    }
    onPressAndHold: {
      if (!button.item || button.peekButton || !button.item.hasMenu)
        return;
      button.holdTriggered = true;
      button.nativeMenu.show(button.item, button.showSecondaryArea ? secondarySlot : button);
    }
    onClicked: mouse => {
      if (!button.holdTriggered)
        button.triggerPrimary(mouse.button);
      button.holdTriggered = false;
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
      } else {
        button.holdTriggered = false;
      }
    }
    onClicked: {
      if (!button.holdTriggered)
        button.triggerSecondary();
      button.holdTriggered = false;
    }
  }
}
