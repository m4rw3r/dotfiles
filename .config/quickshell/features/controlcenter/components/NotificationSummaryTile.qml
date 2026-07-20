pragma ComponentBehavior: Bound

import QtQuick
import qs.features.controlcenter.controllers as Controllers
import qs.theme
import qs.ui.primitives as Ui
import qs.ui.patterns as Patterns

Item {
  id: footer

  required property Controllers.ControlCenterNotificationsController controller
  readonly property bool pressed: notificationFooterTouchArea.pressed
  readonly property color backgroundColor: pressed ? Theme.fieldPressed : Theme.field
  signal clicked()

  width: parent ? parent.width : implicitWidth
  implicitHeight: Theme.tileHeight

  Patterns.QuickTileFrame {
    anchors.fill: parent
    iconName: footer.controller.unreadCount > 0 ? "bell-dot" : "bell"
    title: ""
    backgroundColor: footer.backgroundColor
    borderColor: Theme.borderSubtle
    iconColor: Theme.text
    textTone: Ui.UiText.Tone.Primary
    trailingWidth: Theme.iconGlyphSm

    Ui.UiIcon {
      anchors.centerIn: parent
      width: Theme.iconGlyphSm
      height: Theme.iconGlyphSm
      name: "chevron-right"
      strokeColor: Theme.textSubtle
    }
  }

  Column {
    anchors.left: parent.left
    anchors.leftMargin: Theme.gapSm + Theme.iconGlyphSm + Theme.gapXs
    anchors.right: parent.right
    anchors.rightMargin: Theme.gapSm + Theme.iconGlyphSm + Theme.gapXs
    anchors.verticalCenter: parent.verticalCenter
    spacing: Theme.nudge

    Item {
      id: notificationSourceRow
      width: parent.width
      height: sourceLabel.implicitHeight
      z: 2

      Ui.UiText {
        id: sourceLabel
        anchors.left: parent.left
        anchors.right: unreadBadge.left
        anchors.rightMargin: unreadBadge.visible ? Theme.gapXs : 0
        anchors.verticalCenter: parent.verticalCenter
        text: footer.controller.footerEntry ? footer.controller.appLabel(footer.controller.footerEntry) : "Notifications"
        size: Ui.UiText.Size.ExtraSmall
        tone: footer.controller.notificationCount > 0 ? Ui.UiText.Tone.Primary : Ui.UiText.Tone.Muted
        font.weight: Font.DemiBold
        elide: Text.ElideRight
      }

      Rectangle {
        id: unreadBadge
        visible: footer.controller.unreadCount > 0
        width: visible ? Math.max(Theme.iconGlyphMd, unreadBadgeLabel.implicitWidth + Theme.gapSm) : 0
        height: visible ? Theme.iconGlyphMd : 0
        radius: height / 2
        color: footer.controller.hasCriticalUnread ? Theme.accent : Theme.toggleOn
        anchors.right: parent.right
        y: Math.round((footer.height - height) / 2) - 7

        Ui.UiText {
          id: unreadBadgeLabel
          anchors.centerIn: parent
          text: footer.controller.unreadCount > 99 ? "99+" : String(footer.controller.unreadCount)
          size: Ui.UiText.Size.ExtraSmall
          tone: Ui.UiText.Tone.OnAccent
          font.weight: Font.DemiBold
        }
      }
    }

    Item {
      id: notificationSummaryRow
      width: parent.width
      height: summaryLabel.implicitHeight
      z: 1

      Ui.UiText {
        id: summaryLabel
        width: parent.width
        text: footer.controller.footerEntry ? footer.controller.summaryLabel(footer.controller.footerEntry) : "No notifications"
        size: Ui.UiText.Size.Small
        tone: footer.controller.notificationCount > 0 ? Ui.UiText.Tone.Primary : Ui.UiText.Tone.Subtle
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }

      Item {
        visible: unreadBadge.visible
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: unreadBadge.width + Theme.controlMd
        clip: true
        z: 1

        Rectangle {
          anchors.centerIn: parent
          width: parent.height
          height: parent.width
          rotation: -90
          transformOrigin: Item.Center
          color: "transparent"
          gradient: Gradient {
            GradientStop {
              position: 0.0
              color: Qt.rgba(footer.backgroundColor.r, footer.backgroundColor.g, footer.backgroundColor.b, 0)
            }
            GradientStop {
              position: 1.0
              color: Qt.rgba(footer.backgroundColor.r, footer.backgroundColor.g, footer.backgroundColor.b, 1)
            }
          }
        }
      }
    }
  }

  Rectangle {
    visible: footer.controller.hasCriticalUnread
    width: 8
    height: 8
    radius: 4
    color: Theme.accentStrong
    x: Theme.gapSm + Theme.iconGlyphSm - width * 0.35
    y: Math.round((parent.height - Theme.iconGlyphSm) / 2) - height * 0.25
  }

  MouseArea {
    id: notificationFooterTouchArea
    anchors.fill: parent
    onClicked: footer.clicked()
  }
}
