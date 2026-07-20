import QtQuick
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  enum ActiveStyle {
    Accent,
    Subtle,
    Indicator
  }

  property string iconName: "wifi"
  property string title: ""
  property string subtitle: ""
  property string actionText: ""
  property bool actionTextOnHover: true
  property string trailingIconName: ""
  property bool active: false
  property int activeStyle: MenuItem.ActiveStyle.Accent
  property bool dividerVisible: false
  property bool compact: false
  signal clicked()

  width: parent ? parent.width : implicitWidth
  implicitWidth: 1
  implicitHeight: Theme.controlMd
  opacity: enabled ? 1 : 0.45
  readonly property bool accentActive: active && activeStyle === MenuItem.ActiveStyle.Accent
  readonly property bool subtleActive: active && activeStyle === MenuItem.ActiveStyle.Subtle
  readonly property bool indicatorActive: active && activeStyle === MenuItem.ActiveStyle.Indicator

  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusSm
    color: root.accentActive ? Theme.toggleOn
      : (root.subtleActive ? Theme.field : (touchArea.pressed ? Theme.fieldAlt : "transparent"))
    border.width: root.accentActive || root.subtleActive ? Theme.stroke : 0
    border.color: root.accentActive ? Theme.borderStrong : Theme.borderSubtle
  }

  Row {
    anchors.fill: parent
    anchors.leftMargin: Theme.gapSm
    anchors.rightMargin: Theme.gapSm
    spacing: Theme.gapSm

    Item {
      width: root.iconName !== "" ? Theme.iconGlyphMd : 0
      height: parent.height
      Ui.UiIcon {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.iconName !== ""
        name: root.iconName
        strokeColor: root.accentActive ? Theme.textOnAccent : Theme.text
      }
    }

    Column {
      width: Math.max(0, parent.width - trailingSlot.width
        - (root.iconName !== "" ? Theme.iconGlyphMd + Theme.gapLg + Theme.nudge : Theme.gapLg - Theme.nudge))
      anchors.verticalCenter: parent.verticalCenter
      spacing: root.compact ? 0 : Theme.stroke

      Ui.UiText {
        text: root.title
        size: Ui.UiText.Size.Small
        tone: root.accentActive ? Ui.UiText.Tone.OnAccent : Ui.UiText.Tone.Primary
        font.weight: Font.DemiBold
        elide: Text.ElideRight
      }
      Ui.UiText {
        text: root.subtitle
        visible: !root.compact && text !== ""
        size: Ui.UiText.Size.ExtraSmall
        tone: root.accentActive ? Ui.UiText.Tone.OnAccent : Ui.UiText.Tone.Muted
        opacity: root.accentActive ? 0.9 : 0.96
        elide: Text.ElideRight
      }
    }

    Item {
      id: trailingSlot
      width: actionLabel.visible || trailingGlyph.visible ? Math.max(actionLabel.implicitWidth, trailingGlyph.implicitWidth) : 0
      height: parent.height

      Ui.UiText {
        id: actionLabel
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        text: root.actionText
        visible: text !== "" && (!root.actionTextOnHover || touchArea.containsMouse)
        size: Ui.UiText.Size.ExtraSmall
        tone: root.accentActive ? Ui.UiText.Tone.OnAccent : Ui.UiText.Tone.Muted
        font.weight: Font.DemiBold
      }
      Ui.UiIcon {
        id: trailingGlyph
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        name: root.trailingIconName
        visible: name !== ""
        strokeColor: root.accentActive ? Theme.textOnAccent : (root.indicatorActive ? Theme.accent : Theme.text)
      }
    }
  }

  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.leftMargin: Theme.gapMd
    anchors.rightMargin: Theme.gapMd
    height: Theme.stroke
    color: Theme.divider
    visible: root.dividerVisible && !root.accentActive && !root.subtleActive
  }

  MouseArea {
    id: touchArea
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    onClicked: root.clicked()
  }
}
