pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  property string title: ""
  property string iconSource: ""
  property real iconSize: Theme.iconGlyphMd
  property real horizontalPadding: Theme.gapXs
  property real verticalPadding: Theme.nudge
  property real contentSpacing: Theme.gapXs
  property real titleWidthCap: 360
  property real bgOpacity: 0.72
  property real fontWeight: Font.Medium
  property real fontSize: Ui.UiText.Size.Small

  implicitWidth: card.implicitWidth
  implicitHeight: card.implicitHeight

  Ui.UiSurface {
    id: card

    implicitWidth: cardContent.implicitWidth + root.horizontalPadding * 2
    implicitHeight: cardContent.implicitHeight + root.verticalPadding * 2
    color: Qt.rgba(Theme.panelOverlay.r, Theme.panelOverlay.g, Theme.panelOverlay.b, root.bgOpacity)
    radius: Theme.radiusSm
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
        size: root.fontSize
        font.weight: root.fontWeight
        maximumLineCount: 1
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
      }
    }
  }
}
