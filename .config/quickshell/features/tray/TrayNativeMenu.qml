pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Item {
  id: root

  required property QsWindow window
  readonly property bool open: menuAnchor.visible
  property bool activationEnabled: true
  property bool closePending: false

  function show(item: SystemTrayItem, anchorItem: Item): void {
    // qmllint disable unresolved-type
    if (!activationEnabled || !item || !item.hasMenu || !item.menu || !window || !window.visible || !window.contentItem || !anchorItem)
      return;

    close();
    const point = anchorItem.mapToItem(window.contentItem, anchorItem.width, Math.round(anchorItem.height / 2));
    menuAnchor.menu = item.menu;
    // qmllint enable unresolved-type
    menuAnchor.anchor.window = window;
    menuAnchor.anchor.rect.x = Math.round(point.x);
    menuAnchor.anchor.rect.y = Math.round(point.y);
    menuAnchor.anchor.rect.width = 1;
    menuAnchor.anchor.rect.height = 1;
    menuAnchor.open();
  }

  function close(): void {
    if (!menuAnchor.visible) {
      closePending = false;
      return;
    }
    closePending = true;
    menuAnchor.close();
  }

  QsMenuAnchor {
    id: menuAnchor

    // qmllint disable missing-type
    anchor.adjustment: PopupAdjustment.All
    // qmllint enable missing-type

    onClosed: root.closePending = false
    onVisibleChanged: {
      if (!visible)
        root.closePending = false;
    }
  }
}
