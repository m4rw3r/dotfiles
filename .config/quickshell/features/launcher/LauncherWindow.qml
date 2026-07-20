pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.ui.primitives

// qmllint disable uncreatable-type
PanelWindow {
  id: launcherWindow

  required property Launcher controller
  required property ShellScreen targetScreen
  property bool lifecycleReady: false
  property bool screenHandoffReady: true
  property bool refocusSearch: false
  readonly property real keyboardInset: oskSession.keyboardInset

  screen: targetScreen
  visible: launcherWindow.controller.launcherOpen && screenHandoffReady
  anchors {
    left: true
    right: true
    top: true
    bottom: true
  }
  exclusionMode: ExclusionMode.Ignore
  aboveWindows: true
  color: "transparent"
  mask: Region {
    width: launcherWindow.width
    height: launcherWindow.height
  }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
  WlrLayershell.namespace: "quickshell-launcher"

  function withAlpha(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, alpha);
  }

  function focusSearch(fromTouch: bool): void {
    launcherWindow.controller.setActiveScreen(launcherWindow.targetScreen);
    if (!fromTouch)
      oskSession.clearTouchRequest();
    searchInput.forceActiveFocus();
    if (fromTouch)
      oskSession.requestFromTouch();
  }

  function moveSelectionBy(delta: int): void {
    launcherWindow.controller.pagingController.moveBy(delta);
  }

  function moveHorizontal(direction: int): void {
    launcherWindow.controller.pagingController.moveHorizontal(direction);
  }

  function moveVertical(direction: int): void {
    launcherWindow.controller.pagingController.moveVertical(direction);
  }

  function focusGrid() {
    launcherWindow.controller.setActiveScreen(launcherWindow.targetScreen);
    launcherContent.forceActiveFocus();
  }

  function syncQueryFromSearchInput() {
    launcherWindow.controller.launcherQuery = searchInput.text;
  }

  function editSearchFromGrid(event) {
    const modifiers = event.modifiers;
    const hasMetaModifier = modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
    if (hasMetaModifier)
      return false;

    if (event.key === Qt.Key_Backspace) {
      launcherWindow.focusSearch(false);
      if (searchInput.cursorPosition > 0) {
        searchInput.remove(searchInput.cursorPosition - 1, 1);
        launcherWindow.syncQueryFromSearchInput();
      }
      return true;
    }

    if (event.key === Qt.Key_Delete) {
      launcherWindow.focusSearch(false);
      if (searchInput.cursorPosition < searchInput.length) {
        searchInput.remove(searchInput.cursorPosition, 1);
        launcherWindow.syncQueryFromSearchInput();
      }
      return true;
    }

    if (!event.text || event.text.length === 0)
      return false;

    launcherWindow.focusSearch(false);
    searchInput.insert(searchInput.cursorPosition, event.text);
    launcherWindow.syncQueryFromSearchInput();
    return true;
  }

  function stopOsk(): void {
    oskSession.stop();
  }

  function scheduleInitialFocus() {
    Qt.callLater(launcherWindow.activateInitialFocus);
  }

  function publishOutputScreen(actualScreen) {
    launcherWindow.controller.setLauncherPresentationScreen(actualScreen);
  }

  function scheduleOutputNameSync() {
    Qt.callLater(launcherWindow.syncOutputName);
  }

  function finishScreenHandoff() {
    if (!lifecycleReady || !launcherWindow.controller.launcherOpen || targetScreen === null)
      return;
    screenHandoffReady = true;
    scheduleOutputNameSync();
    scheduleInitialFocus();
  }

  function syncOutputName() {
    if (!lifecycleReady)
      return;
    publishOutputScreen(screen);
  }

  function activateInitialFocus() {
    if (!lifecycleReady || !visible || !launcherWindow.controller.launcherOpen || targetScreen === null || screen === null)
      return;
    launcherWindow.controller.pagingController.setPage(launcherWindow.controller.launcherPage);
    launcherPager.syncPagePosition(launcherWindow.controller.launcherPage, true);
    launcherContent.forceActiveFocus();
  }

  function handleClosed() {
    // Quickshell emits closed while hiding the backing window for a screen handoff.
    if (lifecycleReady && launcherWindow.controller.launcherOpen && targetScreen !== null && screen !== targetScreen) {
      scheduleInitialFocus();
      return;
    }
    launcherWindow.controller.closeLauncher();
  }

  LauncherOskSession {
    id: oskSession

    inputMethod: launcherWindow.controller.inputMethod
    inputMethodVisible: launcherWindow.controller.inputMethodVisible
    inputMethodHeight: launcherWindow.controller.inputMethodHeight
    searchFocused: searchInput.activeFocus
    command: launcherWindow.controller.oskCommand
    fallbackDelayMs: launcherWindow.controller.oskFallbackDelayMs
    fallbackHeight: launcherWindow.controller.oskFallbackHeight
    onShowInputPanelRequested: launcherWindow.controller.showInputPanel()
    onHideInputPanelRequested: launcherWindow.controller.hideInputPanel()
  }

  Connections {
    target: launcherWindow.controller.pagingController
    function onFocusSearchRequested() {
      launcherWindow.focusSearch(false);
    }
  }

  UiScrim {
    anchors.fill: parent
  }

  MouseArea {
    anchors.fill: parent
    onClicked: launcherWindow.controller.closeLauncher()
  }

  Item {
    id: launcherContent
    width: Math.min(parent.width - 36, 980)
    height: launcherColumn.implicitHeight
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(Theme.gapMd, Math.round((parent.height - launcherWindow.keyboardInset - height) / 2))
    focus: launcherWindow.visible && !searchInput.activeFocus
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    Keys.priority: Keys.BeforeItem
    readonly property int backdropOuterInset: Theme.gapLg + Theme.gapXs
    readonly property int backdropCoreInset: Theme.gapXs
    readonly property int backdropRadius: Theme.radiusLg + Theme.gapSm
    readonly property int backdropBlurPadding: Theme.gapLg + Theme.gapSm

    Keys.onPressed: function (event) {
      if (!launcherWindow.visible || searchInput.activeFocus)
        return;

      if (event.key === Qt.Key_Escape) {
        launcherWindow.controller.closeLauncher();
        event.accepted = true;
        return;
      }

      if (launcherWindow.controller.hasLauncherResults) {
        switch (event.key) {
        case Qt.Key_Left:
          launcherWindow.moveHorizontal(-1);
          event.accepted = true;
          return;
        case Qt.Key_Right:
          launcherWindow.moveHorizontal(1);
          event.accepted = true;
          return;
        case Qt.Key_Up:
          launcherWindow.moveVertical(-1);
          event.accepted = true;
          return;
        case Qt.Key_Down:
          launcherWindow.moveVertical(1);
          event.accepted = true;
          return;
        case Qt.Key_PageUp:
          launcherWindow.moveSelectionBy(-launcherPager.pageSize);
          event.accepted = true;
          return;
        case Qt.Key_PageDown:
          launcherWindow.moveSelectionBy(launcherPager.pageSize);
          event.accepted = true;
          return;
        case Qt.Key_Home:
          launcherWindow.controller.setLauncherSelection(0);
          event.accepted = true;
          return;
        case Qt.Key_End:
          launcherWindow.controller.setLauncherSelection(launcherWindow.controller.launcherResults.length - 1);
          event.accepted = true;
          return;
        case Qt.Key_Enter:
        case Qt.Key_Return:
          launcherWindow.controller.launchEntry(launcherWindow.controller.selectedLauncherEntry);
          event.accepted = true;
          return;
        }
      }

      if (launcherWindow.editSearchFromGrid(event)) {
        event.accepted = true;
        return;
      }
    }

    Behavior on y {
      NumberAnimation {
        duration: Theme.motionBase
        easing.type: Easing.OutCubic
      }
    }

    MouseArea {
      anchors.fill: parent
    }

    Item {
      id: launcherBackdropSource
      anchors.fill: launcherColumn
      anchors.margins: -(launcherContent.backdropOuterInset + launcherContent.backdropBlurPadding)
      visible: false

      Rectangle {
        anchors.fill: parent
        anchors.margins: launcherContent.backdropBlurPadding + launcherContent.backdropOuterInset - launcherContent.backdropCoreInset
        radius: launcherContent.backdropRadius
        color: launcherWindow.withAlpha(Theme.panelOverlay, 0.52)
      }
    }

    Loader {
      anchors.fill: launcherBackdropSource
      active: launcherWindow.visible

      sourceComponent: Component {
        MultiEffect {
          anchors.fill: parent
          source: launcherBackdropSource
          autoPaddingEnabled: false
          blurEnabled: true
          blur: 1.0
          blurMax: 64
        }
      }
    }

    Rectangle {
      anchors.fill: launcherColumn
      anchors.margins: -launcherContent.backdropCoreInset
      radius: launcherContent.backdropRadius
      color: launcherWindow.withAlpha(Theme.panelOverlay, 0.9)
      border.width: 1
      border.color: launcherWindow.withAlpha(Theme.border, 0.65)
    }

    Column {
      id: launcherColumn
      anchors.fill: parent
      spacing: Theme.gapMd

      Item {
        width: parent.width
        height: Theme.controlMd + Theme.gapLg - Theme.nudge

        UiSurface {
          id: searchBar
          width: Math.max(0, launcherPager.tileWidth * 2 + launcherPager.tileSpacing)
          height: parent.height
          anchors.horizontalCenter: parent.horizontalCenter
          tone: UiSurface.Tone.Field
          outlined: true
          radius: Theme.radiusMd

          TextInput {
            id: searchInput
            anchors.fill: parent
            anchors.leftMargin: Theme.gapMd
            anchors.rightMargin: searchInput.text === "" ? Theme.gapMd : Theme.controlMd + Theme.gapXs
            verticalAlignment: TextInput.AlignVCenter
            font.family: Theme.fontFamily
            font.pixelSize: Theme.textXl
            color: Theme.text
            selectionColor: Theme.selection
            selectedTextColor: Theme.textOnAccent
            clip: true
            selectByMouse: true
            onTextEdited: {
              if (!activeFocus)
                launcherWindow.focusSearch(false);
              launcherWindow.controller.launcherQuery = searchInput.text;
            }
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: function (event) {
              if (event.key !== Qt.Key_Enter && event.key !== Qt.Key_Return)
                return;

              event.accepted = true;
              if (!launcherWindow.controller.selectedLauncherEntry)
                return;
              launcherWindow.controller.launchEntry(launcherWindow.controller.selectedLauncherEntry);
            }
            Keys.onEscapePressed: launcherWindow.controller.closeLauncher()
            Keys.onDownPressed: launcherWindow.focusGrid()
            onActiveFocusChanged: {
              if (activeFocus) {
                if (oskSession.requestedFromTouch)
                  oskSession.requestFromTouch();
              } else if (launcherWindow.refocusSearch) {
                Qt.callLater(function () {
                  launcherWindow.refocusSearch = false;
                  searchInput.forceActiveFocus();
                  if (oskSession.requestedFromTouch)
                    oskSession.requestFromTouch();
                });
                return;
              } else if (oskSession.requestedFromTouch || oskSession.running) {
                launcherWindow.stopOsk();
              }

              if (!activeFocus && launcherWindow.visible)
                launcherWindow.focusGrid();
            }

            TapHandler {
              acceptedDevices: PointerDevice.TouchScreen
              onTapped: launcherWindow.focusSearch(true)
            }

            Binding on text {
              when: !searchInput.activeFocus
              restoreMode: Binding.RestoreNone
              value: launcherWindow.controller.launcherQuery
            }
          }

          UiText {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Theme.gapMd
            visible: searchInput.text === "" && !searchInput.activeFocus
            text: "Search apps"
            tone: UiText.Tone.Subtle
            size: UiText.Size.Large
          }

          Item {
            id: clearButton
            width: Theme.controlSm
            height: Theme.controlSm
            anchors.right: parent.right
            anchors.rightMargin: Theme.gapSm
            anchors.verticalCenter: parent.verticalCenter
            visible: searchInput.text !== ""

            UiText {
              anchors.centerIn: parent
              text: "x"
              color: clearTouch.pressed ? Theme.textSubtle : Theme.textMuted
              size: UiText.Size.ExtraLarge
              font.weight: Font.DemiBold
            }

            MouseArea {
              id: clearTouch
              anchors.fill: parent
              onPressed: launcherWindow.refocusSearch = true
              onCanceled: launcherWindow.refocusSearch = false
              onClicked: {
                launcherWindow.controller.launcherQuery = "";
                searchInput.text = "";
                searchInput.cursorPosition = 0;
                searchInput.forceActiveFocus();
                launcherWindow.refocusSearch = false;
              }
            }
          }
        }
      }

      LauncherPager {
        id: launcherPager

        width: parent.width
        paging: launcherWindow.controller.pagingController
        onEntryActivated: entry => launcherWindow.controller.launchEntry(entry)
        onInteractionStarted: launcherWindow.controller.setActiveScreen(launcherWindow.targetScreen)
        onFocusGridRequested: launcherWindow.focusGrid()
      }
    }
  }

  onTargetScreenChanged: {
    if (!lifecycleReady)
      return;
    screenHandoffReady = false;
    publishOutputScreen(null);
    stopOsk();
    Qt.callLater(launcherWindow.finishScreenHandoff);
  }

  Component.onCompleted: {
    lifecycleReady = true;
    scheduleOutputNameSync();
    scheduleInitialFocus();
  }
  onScreenChanged: scheduleOutputNameSync()
  onWindowConnected: {
    scheduleOutputNameSync();
    scheduleInitialFocus();
  }
  Component.onDestruction: {
    stopOsk();
    publishOutputScreen(null);
  }
  onClosed: handleClosed()
}
// qmllint enable uncreatable-type
