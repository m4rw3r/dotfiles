pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.ui.primitives

Item {
  id: root

  required property LauncherPagingController paging
  readonly property var results: paging.results
  readonly property int page: paging.page
  readonly property int selectedIndex: paging.selectedIndex
  readonly property int columns: paging.columns
  readonly property int rows: paging.rows
  readonly property int tileHeight: Theme.controlMd * 2 + Theme.gapLg + Theme.gapXs
  readonly property int tileSpacing: Theme.gapSm
  readonly property int gridHeight: rows * tileHeight + Math.max(0, rows - 1) * tileSpacing
  readonly property int pageIndicatorHeight: Theme.gapXs + Theme.gapMd
  readonly property int arrowGutter: Theme.controlMd + Theme.gapLg + Theme.gapXs
  readonly property real tileWidth: Math.floor((pageFrame.width - (columns - 1) * tileSpacing) / columns)
  readonly property int pageSize: paging.pageSize
  readonly property int pageCount: paging.pageCount
  readonly property bool hasResults: paging.hasResults

  signal entryActivated(var entry)
  signal interactionStarted()
  signal focusGridRequested()

  width: parent ? parent.width : implicitWidth
  height: gridHeight + pageIndicatorHeight

  function pageItemCount(targetPage: int): int {
    return paging.pageItemCount(targetPage);
  }

  function clampPage(targetPage: int): int {
    return paging.clampPage(targetPage);
  }

  function syncPagePosition(targetPage, immediate) {
    const targetX = pageFrame.originX + clampPage(targetPage) * pageFrame.width;
    pageSnapAnimation.stop();

    if (immediate || !visible || Math.abs(pageFrame.contentX - targetX) < 0.5) {
      pageFrame.contentX = targetX;
      return;
    }

    pageSnapAnimation.from = pageFrame.contentX;
    pageSnapAnimation.to = targetX;
    pageSnapAnimation.start();
  }

  onPageCountChanged: syncPagePosition(page, !visible)
  onPageChanged: syncPagePosition(page, !visible)

  ListView {
    id: pageFrame

    property int dragStartPage: 0

    function applyDragTranslation(translationX) {
      const startX = originX + dragStartPage * width;
      const maximumX = originX + (root.pageCount - 1) * width;
      contentX = Math.max(originX, Math.min(maximumX, startX - translationX));
    }

    height: root.gridHeight
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: root.arrowGutter
    anchors.rightMargin: root.arrowGutter
    clip: true
    orientation: ListView.Horizontal
    model: root.pageCount
    currentIndex: -1
    cacheBuffer: Math.max(0, width)
    reuseItems: true
    interactive: false
    boundsBehavior: Flickable.StopAtBounds

    NumberAnimation {
      id: pageSnapAnimation

      target: pageFrame
      property: "contentX"
      duration: Theme.motionFast
      easing.type: Easing.OutCubic
    }

    DragHandler {
      target: null
      enabled: root.pageCount > 1
      acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Mouse | PointerDevice.TouchPad
      xAxis.enabled: true
      yAxis.enabled: false
      grabPermissions: PointerHandler.CanTakeOverFromAnything

      onTranslationChanged: {
        if (active)
          pageFrame.applyDragTranslation(translation.x);
      }

      onActiveChanged: {
        if (active) {
          pageSnapAnimation.stop();
          pageFrame.dragStartPage = root.page;
          root.syncPagePosition(root.page, true);
          pageFrame.applyDragTranslation(translation.x);
          root.interactionStarted();
          return;
        }

        const startX = pageFrame.originX + pageFrame.dragStartPage * pageFrame.width;
        const delta = pageFrame.contentX - startX;
        const threshold = Math.max(Theme.controlMd * 2 + Theme.gapLg + Theme.gapXs, pageFrame.width * 0.22);
        let targetPage = pageFrame.dragStartPage;
        if (Math.abs(delta) >= threshold)
          targetPage += delta > 0 ? 1 : -1;

        targetPage = root.clampPage(targetPage);
        root.paging.setPage(targetPage);
        root.syncPagePosition(targetPage, false);
        root.focusGridRequested();
      }
    }

    onWidthChanged: root.syncPagePosition(root.page, true)
    Component.onCompleted: root.syncPagePosition(root.page, true)

    delegate: Item {
      id: pageItem

      required property int index
      readonly property int pageBase: index * root.pageSize
      readonly property int pageItemCount: root.pageItemCount(index)

      width: ListView.view.width
      height: ListView.view.height

      Grid {
        columns: root.columns
        rows: root.rows
        width: root.columns * root.tileWidth + Math.max(0, root.columns - 1) * root.tileSpacing
        height: root.gridHeight
        rowSpacing: root.tileSpacing
        columnSpacing: root.tileSpacing
        anchors.centerIn: parent

        Repeater {
          model: pageItem.pageItemCount

          delegate: LauncherResultTile {
            required property int index

            width: root.tileWidth
            height: root.tileHeight
            absoluteIndex: pageItem.pageBase + index
            entry: root.results[absoluteIndex]
            selected: root.selectedIndex === absoluteIndex
            onPressed: function (index) {
              root.interactionStarted();
              root.paging.select(index);
            }
            onActivated: function (entry) {
              root.entryActivated(entry);
            }
          }
        }
      }
    }
  }

  Item {
    id: pageDots
    width: pageFrame.width
    height: Theme.gapMd
    anchors.top: pageFrame.bottom
    anchors.topMargin: Theme.gapXs
    anchors.horizontalCenter: pageFrame.horizontalCenter
    visible: root.pageCount > 1

    Row {
      anchors.centerIn: parent
      spacing: 2

      Repeater {
        model: root.pageCount

        delegate: Item {
          id: pageDotDelegate

          required property int index

          width: Theme.gapLg
          height: pageDots.height

          Rectangle {
            anchors.centerIn: parent
            width: pageDotDelegate.index === root.page ? 18 : 7
            height: 7
            radius: height / 2
            color: pageDotDelegate.index === root.page ? Theme.accentStrong : Qt.rgba(Theme.textSubtle.r, Theme.textSubtle.g, Theme.textSubtle.b, 0.38)

            Behavior on width {
              NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
              }
            }

            Behavior on color {
              ColorAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
              }
            }
          }

          MouseArea {
            anchors.fill: parent
            onClicked: {
              root.interactionStarted();
              root.paging.setPage(pageDotDelegate.index);
              root.focusGridRequested();
            }
          }
        }
      }
    }
  }

  Item {
    id: prevPageButton
    width: 64
    height: root.tileHeight
    x: pageFrame.x - width - 6
    y: Math.round(pageFrame.y + (pageFrame.height - height) / 2)
    z: 2
    visible: root.pageCount > 1
    opacity: root.page > 0 ? 0.95 : 0.28

    UiText {
      anchors.centerIn: parent
      text: "<"
      color: Theme.text
      font.pixelSize: 32
      font.weight: Font.DemiBold
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.page > 0
      onClicked: root.paging.setPage(root.page - 1)
    }
  }

  Item {
    id: nextPageButton
    width: 64
    height: root.tileHeight
    x: pageFrame.x + pageFrame.width + 6
    y: Math.round(pageFrame.y + (pageFrame.height - height) / 2)
    z: 2
    visible: root.pageCount > 1
    opacity: root.page < root.pageCount - 1 ? 0.95 : 0.28

    UiText {
      anchors.centerIn: parent
      text: ">"
      color: Theme.text
      font.pixelSize: 32
      font.weight: Font.DemiBold
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.page < root.pageCount - 1
      onClicked: root.paging.setPage(root.page + 1)
    }
  }

  UiText {
    anchors.centerIn: pageFrame
    visible: !root.hasResults
    text: "No matching applications"
    tone: UiText.Tone.Subtle
    size: UiText.Size.ExtraLarge
  }
}
