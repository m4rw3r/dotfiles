pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  property string title: ""
  property string iconSource: ""
  property real iconSize: Theme.controlSm
  property real horizontalPadding: Theme.insetSm
  property real verticalPadding: Theme.gapXs
  property real contentSpacing: Theme.gapSm
  property real titleWidthCap: 440

  implicitWidth: card.implicitWidth
  implicitHeight: card.implicitHeight

  Ui.UiSurface {
    id: card

    implicitWidth: cardContent.implicitWidth + root.horizontalPadding * 2
    implicitHeight: cardContent.implicitHeight + root.verticalPadding * 2
    color: Qt.rgba(Theme.panelOverlay.r, Theme.panelOverlay.g, Theme.panelOverlay.b, 0.9)
    radius: Theme.radiusMd
    border.width: Theme.stroke
    border.color: Theme.borderSubtle

    Row {
      id: cardContent

      anchors.centerIn: parent
      spacing: root.contentSpacing

      IconImage {
        width: root.iconSize
        height: root.iconSize
        source: root.iconSource
        asynchronous: true
      }

      Ui.UiText {
        width: Math.min(implicitWidth, root.titleWidthCap)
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
