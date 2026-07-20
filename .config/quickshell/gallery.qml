pragma ComponentBehavior: Bound

import Quickshell
import qs.features.gallery as GalleryFeature

ShellRoot {
  GalleryFeature.WidgetGalleryWindow {
    // qmllint disable missing-property
    onCloseRequested: Qt.quit()
    // qmllint enable missing-property
  }
}
