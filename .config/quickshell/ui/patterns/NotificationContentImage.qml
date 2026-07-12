import QtQuick
import "../../theme"

Rectangle {
  id: root

  property url imageSource: ""
  property real maximumHeight: 120

  readonly property bool hasImage: imageSource.toString() !== "" && contentImage.status !== Image.Error

  visible: hasImage
  implicitHeight: visible ? maximumHeight : 0
  radius: Theme.radiusSm
  color: Theme.field
  clip: true

  Image {
    id: contentImage

    anchors.fill: parent
    source: root.imageSource
    asynchronous: true
    cache: false
    fillMode: Image.PreserveAspectCrop
    sourceSize.width: 192
    sourceSize.height: 108
  }
}
