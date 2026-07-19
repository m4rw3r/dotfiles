pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  default property alias content: contentHost.data

  required property Item hostItem
  property bool open: false
  property string section: ""
  property Item anchorItem: null
  property real anchorOffsetX: 0
  property real anchorOffsetY: 0
  property int popupWidth: contentHost.implicitWidth
  property int popupHeight: contentHost.implicitHeight
  property point popupPosition: Qt.point(0, 0)

  signal dismissed(string section)

  parent: hostItem
  anchors.fill: parent
  visible: open && anchorItem !== null

  function syncPosition() {
    if (anchorItem)
      popupPosition = anchorItem.mapToItem(hostItem, anchorOffsetX, anchorOffsetY);
  }

  onAnchorItemChanged: syncPosition()
  onAnchorOffsetXChanged: syncPosition()
  onAnchorOffsetYChanged: syncPosition()

  onVisibleChanged: {
    if (visible) {
      syncPosition();
      Qt.callLater(function () {
        if (root.visible && root.open) {
          root.syncPosition();
          popupContent.forceActiveFocus();
        }
      });
    }
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.dismissed(root.section)
  }

  Item {
    id: popupContent

    x: Math.max(0, Math.min(root.width - width, Math.round(root.popupPosition.x)))
    y: Math.max(0, Math.min(root.height - height, Math.round(root.popupPosition.y)))
    width: root.popupWidth
    height: root.popupHeight
    focus: root.visible

    MouseArea {
      anchors.fill: parent
    }

    Item {
      id: contentHost

      anchors.fill: parent
      implicitWidth: childrenRect.x + childrenRect.width
      implicitHeight: childrenRect.y + childrenRect.height
    }
  }
}
