pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

ShellRoot {
  WidgetGalleryWindow {
    onCloseRequested: Qt.quit()
  }
}
