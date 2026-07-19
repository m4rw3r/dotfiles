pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

PopupWindow {
  id: root

  default property alias content: contentHost.data

  property bool open: false
  property string section: ""
  property Item anchorItem: null
  property real anchorOffsetX: 0
  property real anchorOffsetY: 0
  property real anchorRectWidth: anchorItem ? anchorItem.width : 1
  property real anchorRectHeight: anchorItem ? anchorItem.height : 1
  property int popupWidth: contentHost.implicitWidth
  property int popupHeight: contentHost.implicitHeight

  signal dismissed(string section)

  grabFocus: true
  color: "transparent"
  implicitWidth: popupWidth
  implicitHeight: popupHeight

  function syncVisible() {
    visible = open && anchorItem !== null;
  }

  Component.onCompleted: syncVisible()
  onOpenChanged: syncVisible()
  onAnchorItemChanged: syncVisible()

  onVisibleChanged: {
    if (visible) {
      Qt.callLater(function () {
        if (root.visible && root.open)
          contentHost.forceActiveFocus();
      });
      return;
    }

    if (open)
      dismissed(section);
  }

  anchor.item: root.anchorItem
  anchor.rect.x: Math.round(root.anchorOffsetX)
  anchor.rect.y: Math.round(root.anchorOffsetY)
  anchor.rect.width: Math.max(1, Math.round(root.anchorRectWidth))
  anchor.rect.height: Math.max(1, Math.round(root.anchorRectHeight))
  // qmllint disable missing-type
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Bottom | Edges.Right
  anchor.adjustment: PopupAdjustment.Slide
  // qmllint enable missing-type

  Item {
    id: contentHost

    anchors.fill: parent
    implicitWidth: childrenRect.x + childrenRect.width
    implicitHeight: childrenRect.y + childrenRect.height
    focus: true

    Keys.onEscapePressed: root.dismissed(root.section)
  }
}
