import QtQuick
import Quickshell
import qs.theme
import qs.ui.primitives as Ui

Item {
  id: root

  property date currentDateTime: new Date()
  readonly property string timeText: Qt.formatDateTime(currentDateTime, "hh:mm")
  readonly property string dateText: Qt.formatDateTime(currentDateTime, "yyyy-MM-dd")
  readonly property int horizontalInset: Theme.gapXs

  implicitHeight: Theme.controlMd + Theme.gapXs

  function scheduleRefresh() {
    const now = new Date();
    const delayMs = 60000 - (now.getSeconds() * 1000 + now.getMilliseconds());
    refreshTimer.interval = Math.max(1, delayMs);
    refreshTimer.restart();
  }

  function refreshClock() {
    currentDateTime = new Date();
    scheduleRefresh();
  }

  function copyDate() {
    Quickshell.clipboardText = dateText;
    dateCopyFlashAnimation.restart();
  }

  function copyDateTime() {
    Quickshell.clipboardText = new Date().toISOString().replace(/\.\d{3}Z$/, "Z");
    timeCopyFlashAnimation.restart();
  }

  Component.onCompleted: refreshClock()

  Timer {
    id: refreshTimer

    repeat: false
    onTriggered: root.refreshClock()
  }

  SequentialAnimation {
    id: timeCopyFlashAnimation

    NumberAnimation { target: timeLabel; property: "opacity"; to: 0.25; duration: Theme.motionFast }
    NumberAnimation { target: timeLabel; property: "opacity"; to: 1; duration: Theme.motionFast }
  }

  SequentialAnimation {
    id: dateCopyFlashAnimation

    NumberAnimation { target: dateLabel; property: "opacity"; to: 0.25; duration: Theme.motionFast }
    NumberAnimation { target: dateLabel; property: "opacity"; to: 1; duration: Theme.motionFast }
  }

  Ui.UiText {
    id: timeLabel

    anchors.left: parent.left
    anchors.leftMargin: root.horizontalInset
    anchors.verticalCenter: parent.verticalCenter
    text: root.timeText
    size: Ui.UiText.Size.ExtraLarge
    tone: Ui.UiText.Tone.Primary
    font.weight: Font.DemiBold

    TapHandler {
      cursorShape: Qt.PointingHandCursor
      onTapped: root.copyDateTime()
    }
  }

  Ui.UiText {
    id: dateLabel

    anchors.right: parent.right
    anchors.rightMargin: root.horizontalInset
    anchors.verticalCenter: timeLabel.verticalCenter
    text: root.dateText
    size: Ui.UiText.Size.Small
    tone: Ui.UiText.Tone.Subtle
    font.weight: Font.DemiBold

    TapHandler {
      cursorShape: Qt.PointingHandCursor
      onTapped: root.copyDate()
    }
  }
}
