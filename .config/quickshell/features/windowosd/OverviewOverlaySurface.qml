pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme

Variants {
  id: variants

  required property NiriOverviewController controller
  property real overviewZoom: 0.5
  property real overviewWorkspaceGapRatio: 0.1
  model: Quickshell.screens

  // qmllint disable uncreatable-type
  PanelWindow {
    id: window

    required property ShellScreen modelData
    readonly property real overviewWorkspaceGap: modelData.height
      * variants.overviewWorkspaceGapRatio
      * variants.overviewZoom
    readonly property real cardBottomMargin: Math.max(
      Theme.gapLg,
      modelData.height * (1 - variants.overviewZoom) / 2
        - (card.implicitHeight + overviewWorkspaceGap) / 2
    )

    screen: modelData
    visible: modelData === variants.controller.targetScreen && variants.controller.showing
    anchors {
      left: true
      right: true
      bottom: true
    }
    implicitHeight: card.implicitHeight + cardBottomMargin
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: false
    color: "transparent"
    mask: Region {
      width: 0
      height: 0
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-overview-window-osd"

    WindowIdentityCard {
      id: card

      title: variants.controller.title
      iconSource: variants.controller.iconSource
      iconSize: Theme.iconGlyphLg
      verticalPadding: Theme.nudge
      contentSpacing: Theme.gapXs
      titleWidthCap: 400
      property real revealOffsetY: variants.controller.showing ? 0 : Theme.gapSm
      opacity: variants.controller.showing ? 1 : 0
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: window.cardBottomMargin

      transform: Translate {
        y: card.revealOffsetY
      }

      Behavior on opacity {
        NumberAnimation {
          duration: Theme.motionFast
          easing.type: Easing.OutCubic
        }
      }

      Behavior on revealOffsetY {
        NumberAnimation {
          duration: Theme.motionFast
          easing.type: Easing.OutCubic
        }
      }
    }
  }
  // qmllint enable uncreatable-type
}
