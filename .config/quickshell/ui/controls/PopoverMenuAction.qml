import QtQuick
import qs.ui.primitives as Ui
import qs.theme

Item {
  id: root

  property string title: ""
  property string subtitle: ""
  property string actionText: ""
  property string trailingIconName: ""
  property color trailingIconColor: Theme.textMuted
  property bool active: false
  signal clicked

  width: parent ? parent.width : implicitWidth
  implicitWidth: 1
  implicitHeight: subtitle !== "" ? Theme.controlMd : Theme.controlSm
  opacity: enabled ? 1 : 0.5

  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusMd
    color: root.active ? Theme.overlayActive : (touchArea.pressed ? Theme.overlayPressed : "transparent")
    border.width: root.active ? Theme.stroke : 0
    border.color: Theme.borderNormal
  }

  Column {
    width: Math.max(0, parent.width - trailingSlot.width - Theme.controlMd)
    anchors.left: parent.left
    anchors.leftMargin: Theme.gapSm
    anchors.verticalCenter: parent.verticalCenter
    spacing: root.subtitle !== "" ? Theme.nudge : 0

    Ui.UiText {
      width: parent.width
      text: root.title
      size: Ui.UiText.Size.Medium
      font.weight: Font.Medium
      elide: Text.ElideRight
    }

    Ui.UiText {
      width: parent.width
      visible: text !== ""
      text: root.subtitle
      size: Ui.UiText.Size.ExtraSmall
      tone: Ui.UiText.Tone.Muted
      elide: Text.ElideRight
    }
  }

  Item {
    id: trailingSlot

    anchors.right: parent.right
    anchors.rightMargin: Theme.gapSm
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(actionLabel.visible ? actionLabel.implicitWidth : 0, trailingGlyph.visible ? trailingGlyph.implicitWidth : 0)
    height: parent.height

    Ui.UiText {
      id: actionLabel

      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      visible: text !== ""
      text: root.actionText
      size: Ui.UiText.Size.ExtraSmall
      tone: Ui.UiText.Tone.Muted
      font.weight: Font.DemiBold
    }

    Ui.UiIcon {
      id: trailingGlyph

      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      visible: name !== ""
      width: Theme.iconGlyphSm
      height: Theme.iconGlyphSm
      name: root.trailingIconName
      strokeColor: root.trailingIconColor
    }
  }

  MouseArea {
    id: touchArea

    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    onClicked: root.clicked()
  }
}
