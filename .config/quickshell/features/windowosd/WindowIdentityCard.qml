pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  property string title: ""
  property string iconSource: ""

  implicitWidth: card.implicitWidth
  implicitHeight: card.implicitHeight

  Ui.UiSurface {
    id: card

    implicitWidth: cardContent.implicitWidth + Theme.insetSm * 2
    implicitHeight: cardContent.implicitHeight + Theme.gapXs * 2
    color: Qt.rgba(Theme.panelOverlay.r, Theme.panelOverlay.g, Theme.panelOverlay.b, 0.9)
    radius: Theme.radiusMd
    border.width: Theme.stroke
    border.color: Theme.borderSubtle

    Row {
      id: cardContent

      anchors.centerIn: parent
      spacing: Theme.gapSm

      IconImage {
        width: Theme.controlSm
        height: Theme.controlSm
        source: root.iconSource
        asynchronous: true
      }

      Ui.UiText {
        width: Math.min(implicitWidth, 440)
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        size: Ui.UiText.Size.Medium
        font.weight: Font.DemiBold
        maximumLineCount: 1
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
      }
    }
  }
}
