pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQml
import Quickshell.Services.Notifications
import qs.features.controlcenter.components as Components
import qs.features.controlcenter.controllers as Controllers
import qs.features.notifications.components as NotificationComponents
import qs.theme
import qs.ui.controls as Controls
import qs.ui.primitives
import "../policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Components.ControlCenterPopover {
  id: popover

  required property Controllers.ControlCenterNotificationsController controller
  property real lastStableHistoryContentY: 0
  property real pendingHistoryContentY: 0
  property bool historyReconciliationScheduled: false
  property bool historyContentYRestoreScheduled: false
  property int historyModelGeneration: 0
  property int pendingHistoryRestoreGeneration: 0
  property real viewportMaxHeight: Theme.controlMd * 8

  visible: controller.open
  iconName: controller.hasCriticalUnread ? "bell-ring" : "bell"
  title: "Notifications"
  subtitle: controller.unreadCount > 0 ? controller.unreadCountLabel() : "You're all caught up."

  onVisibleChanged: {
    if (visible) {
      reconcileHistoryGroupsPreservingContentY();
      return;
    }

    historyReconciliationScheduled = false;
    historyModelGeneration += 1;
    historyContentYRestoreScheduled = false;
  }
  onControllerChanged: {
    if (visible)
      reconcileHistoryGroupsPreservingContentY();
  }

  function withAlpha(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, alpha);
  }

  function scheduleHistoryReconciliation() {
    if (!visible || historyReconciliationScheduled)
      return;
    historyReconciliationScheduled = true;
    Qt.callLater(runScheduledHistoryReconciliation);
  }

  function runScheduledHistoryReconciliation() {
    if (!historyReconciliationScheduled)
      return;
    historyReconciliationScheduled = false;
    reconcileHistoryGroupsPreservingContentY();
  }

  function cancelPendingHistoryRestore() {
    if (historyContentYRestoreScheduled) {
      historyModelGeneration += 1;
      historyContentYRestoreScheduled = false;
    }
    if (Number.isFinite(notificationViewport.contentY))
      lastStableHistoryContentY = notificationViewport.contentY;
  }

  function reconcileHistoryGroupsPreservingContentY() {
    if (!visible)
      return;

    if (notificationViewport.moving || notificationScrollBar.pressed) {
      cancelPendingHistoryRestore();
      historyModelController.reconcile(controller.groups);
      return;
    }

    const restorationAlreadyScheduled = historyContentYRestoreScheduled;
    if (!restorationAlreadyScheduled) {
      pendingHistoryContentY = lastStableHistoryContentY;
      historyContentYRestoreScheduled = true;
    }

    let changed = false;
    try {
      changed = historyModelController.reconcile(controller.groups);
    } catch (error) {
      if (!restorationAlreadyScheduled)
        historyContentYRestoreScheduled = false;
      throw error;
    }
    if (!changed) {
      if (!restorationAlreadyScheduled)
        historyContentYRestoreScheduled = false;
      return;
    }

    historyModelGeneration += 1;
    pendingHistoryRestoreGeneration = historyModelGeneration;
    Qt.callLater(restoreHistoryContentY, pendingHistoryRestoreGeneration, false);
  }

  function restoreHistoryContentY(generation, retried) {
    if (generation !== historyModelGeneration
        || generation !== pendingHistoryRestoreGeneration
        || !historyContentYRestoreScheduled
        || !visible)
      return;

    if (notificationViewport.moving || notificationScrollBar.pressed) {
      cancelPendingHistoryRestore();
      return;
    }

    const contentHeightBeforeLayout = notificationViewport.contentHeight;
    notificationViewport.forceLayout();

    const postLayoutContentHeight = notificationViewport.contentHeight;
    const viewHeight = notificationViewport.height;
    const layoutUnsettled = !Number.isFinite(postLayoutContentHeight)
      || postLayoutContentHeight < 0
      || (notificationViewport.count > 0 && postLayoutContentHeight === 0)
      || viewHeight <= 0
      || contentHeightBeforeLayout !== postLayoutContentHeight;

    if (layoutUnsettled && !retried) {
      Qt.callLater(restoreHistoryContentY, generation, true);
      return;
    }

    const minimumY = Number.isFinite(notificationViewport.originY) ? notificationViewport.originY : 0;
    const safeContentHeight = Number.isFinite(postLayoutContentHeight) && postLayoutContentHeight >= 0 ? postLayoutContentHeight : 0;
    const maximumY = Math.max(minimumY, minimumY + safeContentHeight - viewHeight);
    const clampedContentY = Math.max(minimumY, Math.min(pendingHistoryContentY, maximumY));
    notificationViewport.contentY = clampedContentY;
    lastStableHistoryContentY = clampedContentY;

    if (generation === historyModelGeneration && generation === pendingHistoryRestoreGeneration)
      historyContentYRestoreScheduled = false;
  }

  component NotificationSectionLabel: UiText {
    size: UiText.Size.ExtraSmall
    tone: UiText.Tone.Muted
    font.weight: Font.DemiBold
  }

  Controllers.NotificationHistoryModelController {
    id: historyModelController
  }

  component NotificationRowFrame: Item {
    id: frame

    property bool active: false
    property bool critical: false
    property bool clickable: true
    property int horizontalPadding: Theme.gapSm
    property int verticalPadding: Theme.insetSm
    default property alias content: frameColumn.data
    signal clicked

    width: parent ? parent.width : implicitWidth
    implicitWidth: 1
    implicitHeight: Math.max(Theme.controlSm, frameColumn.implicitHeight + verticalPadding * 2)
    opacity: enabled ? 1 : 0.6

    Rectangle {
      anchors.fill: parent
      radius: Theme.radiusMd
      color: frame.critical ? Theme.chip : (frame.active ? Theme.overlayActive : (frameTouch.pressed ? Theme.overlayPressed : "transparent"))
      border.width: frame.critical || frame.active ? Theme.stroke : 0
      border.color: frame.critical ? Theme.borderAccent : Theme.borderNormal
    }

    MouseArea {
      id: frameTouch

      anchors.fill: parent
      enabled: frame.enabled && frame.clickable
      hoverEnabled: true
      onClicked: frame.clicked()
    }

    Column {
      id: frameColumn

      width: parent.width - frame.horizontalPadding * 2
      anchors.left: parent.left
      anchors.leftMargin: frame.horizontalPadding
      anchors.top: parent.top
      anchors.topMargin: frame.verticalPadding
      spacing: Theme.gapXs
    }
  }

  component NotificationSourceBadge: Item {
    id: badge

    property var entry: null
    property bool critical: false
    property bool active: false

    width: Theme.controlSm
    height: Theme.controlSm

    Rectangle {
      anchors.fill: parent
      radius: width / 2
      color: badge.critical ? Theme.accent : (badge.active ? Theme.toggleOn : Theme.field)
      border.width: badge.critical || badge.active ? 0 : Theme.stroke
      border.color: Theme.borderSubtle
    }

    UiIcon {
      visible: !appIcon.visible
      anchors.centerIn: parent
      width: Theme.iconGlyphSm
      height: Theme.iconGlyphSm
      name: badge.critical ? "bell-ring" : "bell"
      strokeColor: badge.critical || badge.active ? Theme.textOnAccent : Theme.text
    }

    ResolvedIconImage {
      id: appIcon

      visible: source !== ""
      anchors.centerIn: parent
      implicitSize: Theme.iconGlyphSm
      asynchronous: true
      mipmap: true
      icon: badge.entry ? String(badge.entry.appIcon || "") : ""
      desktopEntry: badge.entry ? String(badge.entry.desktopEntry || "") : ""
      appName: badge.entry ? String(badge.entry.appName || "") : ""
    }
  }

  component NotificationInboxCard: UiSurface {
    id: card

    required property var entry
    property bool showSourceBadge: true
    readonly property bool unread: !!(entry && entry.unread)
    readonly property bool critical: !!(entry && entry.urgency === NotificationUrgency.Critical)
    readonly property var actions: popover.controller.actionDescriptors(entry)
    readonly property var secondaryActions: NotificationHistoryPolicy.secondaryActions(actions)
    readonly property var directActions: secondaryActions.slice(0, 2)
    readonly property var overflowActions: secondaryActions.slice(2)
    readonly property string appLabel: popover.controller.appLabel(entry)
    readonly property string summaryLabel: popover.controller.summaryLabel(entry)
    readonly property string bodyLabel: popover.controller.bodyLabel(entry)
    readonly property bool hasFocusTarget: popover.controller.entryHasFocusTarget(entry)
    readonly property bool hasBody: bodyLabel !== ""
    readonly property bool hasPrimaryAction: NotificationHistoryPolicy.hasPrimaryAction(actions)
    readonly property bool rowClickable: hasFocusTarget || hasPrimaryAction
    property bool dividerVisible: false
    readonly property bool actionsExpanded: !!(entry && popover.controller.isActionExpanded(entry.uid))
    readonly property real detailInset: showSourceBadge ? Theme.controlSm + Theme.gapSm : 0

    objectName: entry ? `notification-history-entry-${entry.uid}` : ""
    width: parent ? parent.width : implicitWidth
    implicitHeight: cardFrame.implicitHeight
    color: "transparent"
    radius: Theme.radiusMd

    NotificationRowFrame {
      id: cardFrame

      objectName: card.objectName ? `${card.objectName}-frame` : ""
      width: parent.width
      critical: card.critical
      clickable: card.rowClickable
      onClicked: popover.controller.activateEntry(card.entry.uid, card.entry.generation)

      Row {
        width: parent.width
        spacing: card.showSourceBadge ? Theme.gapSm : 0

        NotificationSourceBadge {
          id: cardBadge

          width: card.showSourceBadge ? Theme.controlSm : 0
          height: width
          visible: card.showSourceBadge
          entry: card.entry
          critical: card.critical
        }

        Column {
          width: Math.max(0, parent.width - closeButton.implicitWidth - (card.showSourceBadge ? cardBadge.width + Theme.gapSm * 2 : 0))
          spacing: Theme.nudge

          Item {
            width: parent.width
            height: Math.max(sourceLabel.implicitHeight, ageLabel.implicitHeight, sourceUnreadDot.visible ? sourceUnreadDot.height : 0)

            Rectangle {
              id: sourceUnreadDot

              visible: card.unread
              width: 8
              height: 8
              radius: 4
              color: card.critical ? Theme.accentStrong : Theme.toggleOn
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            UiText {
              id: sourceLabel

              anchors.left: sourceUnreadDot.visible ? sourceUnreadDot.right : parent.left
              anchors.leftMargin: sourceUnreadDot.visible ? Theme.gapXs : 0
              anchors.right: ageLabel.left
              anchors.rightMargin: Theme.gapXs
              anchors.verticalCenter: parent.verticalCenter
              text: card.appLabel
              size: UiText.Size.ExtraSmall
              tone: UiText.Tone.Muted
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }

            UiText {
              id: ageLabel

              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: popover.controller.ageLabel(card.entry)
              size: UiText.Size.ExtraSmall
              tone: UiText.Tone.Subtle
            }
          }

          UiText {
            width: parent.width
            text: card.summaryLabel
            size: UiText.Size.Small
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
        }

        Controls.IconButton {
          id: closeButton

          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: Theme.controlSm
          implicitHeight: Theme.controlSm
          variant: Controls.IconButton.Variant.Minimal
          iconName: "x"
          ToolTip.visible: closeButtonHover.hovered
          ToolTip.text: "Dismiss notification"
          ToolTip.delay: 500
          onClicked: {
            popover.controller.collapseAction(card.entry.uid);
            popover.controller.forgetEntry(card.entry.uid, card.entry.generation);
          }

          HoverHandler {
            id: closeButtonHover
          }
        }
      }

      Item {
        visible: card.hasBody
        width: parent.width
        height: card.hasBody ? bodyText.implicitHeight : 0

        UiText {
          id: bodyText

          anchors.left: parent.left
          anchors.leftMargin: card.detailInset
          anchors.right: parent.right
          text: card.bodyLabel
          size: UiText.Size.ExtraSmall
          tone: UiText.Tone.Subtle
          wrapMode: Text.WordWrap
          maximumLineCount: 3
          elide: Text.ElideRight
          textFormat: Text.PlainText
        }
      }

      NotificationComponents.NotificationContentImage {
        visible: hasImage
        x: card.detailInset
        width: Math.max(0, parent.width - card.detailInset)
        imageSource: card.entry ? String(card.entry.image || "") : ""
        maximumHeight: 160
      }

      Item {
        visible: card.secondaryActions.length > 0
        width: parent.width
        height: visible ? actionColumn.implicitHeight : 0

        Column {
          id: actionColumn

          x: card.detailInset
          width: Math.max(0, parent.width - card.detailInset)
          spacing: Theme.gapXs

          Repeater {
            model: card.directActions

            delegate: Controls.Button {
              required property var modelData

              width: actionColumn.width
              compact: true
              active: modelData.primary
              text: modelData.text
              onClicked: {
                popover.controller.collapseAction(card.entry.uid);
                popover.controller.invokeAction(card.entry.uid, card.entry.generation, modelData.index);
              }
            }
          }

          Controls.Button {
            visible: card.overflowActions.length > 0
            width: actionColumn.width
            compact: true
            text: card.actionsExpanded ? "Less" : `More (${card.overflowActions.length})`
            onClicked: popover.controller.toggleActionExpanded(card.entry.uid)
          }

          Repeater {
            model: card.actionsExpanded ? card.overflowActions : []

            delegate: Controls.Button {
              required property var modelData

              width: actionColumn.width
              compact: true
              text: modelData.text
              onClicked: {
                popover.controller.collapseAction(card.entry.uid);
                popover.controller.invokeAction(card.entry.uid, card.entry.generation, modelData.index);
              }
            }
          }
        }
      }

      Controls.Divider {
        visible: card.dividerVisible
        horizontalInset: 0
      }
    }
  }

  component NotificationGroupSection: Column {
    id: groupSection

    required property var group
    readonly property bool expandable: !!group && group.entryCount > 1
    readonly property bool expanded: expandable && popover.controller.isGroupExpanded(group.key)
    readonly property var latestEntry: group ? group.latestEntry : null

    width: parent ? parent.width : implicitWidth
    spacing: Theme.gapXs

    NotificationRowFrame {

      width: parent.width
      critical: !!(groupSection.group && groupSection.group.criticalUnreadCount > 0)
      clickable: groupSection.expandable
      onClicked: popover.controller.toggleGroup(groupSection.group.key)

      Item {
        width: parent.width
        height: Math.max(groupBadge.height, groupInfo.implicitHeight, groupTrailing.height, groupClearButton.implicitHeight)

        NotificationSourceBadge {
          id: groupBadge

          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          entry: groupSection.latestEntry
          critical: !!(groupSection.group && groupSection.group.criticalUnreadCount > 0)
        }

        Controls.IconButton {
          id: groupClearButton

          visible: groupSection.expandable
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          implicitWidth: Theme.controlSm
          implicitHeight: Theme.controlSm
          variant: Controls.IconButton.Variant.Minimal
          iconName: "trash-2"
          ToolTip.visible: groupClearButtonHover.hovered
          ToolTip.text: groupSection.group ? `Clear ${groupSection.group.entryCount} notifications` : "Clear notifications"
          ToolTip.delay: 500
          onClicked: popover.controller.clearGroup(groupSection.group.key)

          HoverHandler {
            id: groupClearButtonHover
          }
        }

        Item {
          id: groupTrailing

          anchors.right: groupClearButton.visible ? groupClearButton.left : parent.right
          anchors.rightMargin: groupClearButton.visible ? Theme.gapXs : 0
          anchors.verticalCenter: parent.verticalCenter
          width: groupMeta.implicitWidth + (groupChevron.visible ? groupChevron.width + Theme.gapXs : 0)
          height: Math.max(groupMeta.implicitHeight, groupChevron.height)

          UiText {
            id: groupMeta

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: {
              if (!groupSection.group)
                return "";
              if (groupSection.group.entryCount === 1)
                return "1 message";
              return `${groupSection.group.entryCount} messages`;
            }
            size: UiText.Size.ExtraSmall
            tone: groupSection.group && groupSection.group.criticalUnreadCount > 0 ? UiText.Tone.Accent : UiText.Tone.Subtle
          }

          UiIcon {
            id: groupChevron

            visible: groupSection.expandable
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.iconGlyphSm
            height: Theme.iconGlyphSm
            name: groupSection.expanded ? "chevron-down" : "chevron-right"
            strokeColor: Theme.textSubtle
          }
        }

        Column {
          id: groupInfo

          anchors.left: groupBadge.right
          anchors.leftMargin: Theme.gapSm
          anchors.right: groupTrailing.left
          anchors.rightMargin: Theme.gapSm
          anchors.verticalCenter: parent.verticalCenter
          spacing: Theme.nudge

          Item {
            width: parent.width
            height: Math.max(groupSourceLabel.implicitHeight, groupUnreadDot.visible ? groupUnreadDot.height : 0)

            Rectangle {
              id: groupUnreadDot

              visible: !!(groupSection.group && groupSection.group.unreadCount > 0)
              width: 8
              height: 8
              radius: 4
              color: groupSection.group && groupSection.group.criticalUnreadCount > 0 ? Theme.accentStrong : Theme.toggleOn
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
            }

            UiText {
              id: groupSourceLabel

              anchors.left: groupUnreadDot.visible ? groupUnreadDot.right : parent.left
              anchors.leftMargin: groupUnreadDot.visible ? Theme.gapXs : 0
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: groupSection.group ? groupSection.group.label : "Notifications"
              size: UiText.Size.ExtraSmall
              tone: UiText.Tone.Muted
              font.weight: Font.DemiBold
              elide: Text.ElideRight
              textFormat: Text.PlainText
            }
          }

          UiText {
            width: parent.width
            text: popover.controller.summaryLabel(groupSection.latestEntry)
            size: UiText.Size.Small
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }
        }
      }
    }

    Item {
      width: parent.width
      height: groupSection.expanded ? groupCards.implicitHeight : 0
      clip: true

      Behavior on height {
        NumberAnimation {
          duration: Theme.motionBase
          easing.type: Easing.OutCubic
        }
      }

      Column {
        id: groupCards

        width: parent.width
        spacing: 0

        Repeater {
          model: groupSection.expanded && groupSection.group ? groupSection.group.entries.length : 0

          delegate: NotificationInboxCard {
            required property int index
            entry: groupSection.group ? groupSection.group.entries[index] : null
            showSourceBadge: false
            dividerVisible: groupSection.group ? index < groupSection.group.entries.length - 1 : false
          }
        }
      }
    }
  }

  Component {
    id: singleNotificationBranchComponent

    NotificationInboxCard {
      property var sourceGroup: null
      entry: sourceGroup ? sourceGroup.latestEntry : null
    }
  }

  Component {
    id: groupedNotificationBranchComponent

    NotificationGroupSection {
      property var sourceGroup: null
      group: sourceGroup || null
    }
  }

  Connections {
    target: popover.controller

    function onRevisionChanged() {
      if (popover.visible)
        popover.scheduleHistoryReconciliation();
    }
  }

  Column {
    id: notificationListColumn

    width: parent.width
    spacing: Theme.gapSm

    readonly property real scrollIndicatorHeight: Theme.controlSm
    readonly property bool notificationListOverflowing: notificationViewport.contentHeight > notificationViewport.height + 1
    readonly property bool notificationListHasMoreAbove: notificationListOverflowing && notificationViewport.contentY > notificationViewport.originY + 1
    readonly property bool notificationListHasMoreBelow: notificationListOverflowing && notificationViewport.contentY + notificationViewport.height < notificationViewport.originY + notificationViewport.contentHeight - 1

    NotificationSectionLabel {
      visible: popover.controller.notificationCount > 0
      width: parent.width
      text: "Recent"
    }

    Item {
      width: parent.width
      height: notificationViewport.height

      ListView {
        id: notificationViewport

        width: parent.width
        height: count === 0
          ? emptyNotificationsState.implicitHeight
          : Math.min(popover.viewportMaxHeight, Math.max(Theme.controlSm, contentHeight))
        clip: true
        model: popover.visible ? historyModelController.model : null
        spacing: Theme.gapXs
        currentIndex: -1
        reuseItems: false
        cacheBuffer: height
        boundsBehavior: Flickable.StopAtBounds

        onContentYChanged: {
          if (popover.visible && !popover.historyContentYRestoreScheduled && Number.isFinite(contentY))
            popover.lastStableHistoryContentY = contentY;
        }
        onMovementStarted: {
          popover.cancelPendingHistoryRestore();
        }

        ScrollBar.vertical: ScrollBar {
          id: notificationScrollBar

          policy: ScrollBar.AsNeeded
          onPressedChanged: {
            if (pressed)
              popover.cancelPendingHistoryRestore();
          }
        }

        delegate: Loader {
          id: historyBranchLoader

          required property string groupKey
          readonly property var sourceGroup: historyModelController.groupForKey(groupKey)

          width: ListView.view.width
          height: item ? (item as Item).implicitHeight : 0
          sourceComponent: NotificationHistoryPolicy.branchKind(sourceGroup) === "single"
            ? singleNotificationBranchComponent
            : groupedNotificationBranchComponent

          Binding {
            target: historyBranchLoader.item
            property: "sourceGroup"
            value: historyBranchLoader.sourceGroup
            when: historyBranchLoader.item !== null
          }
        }
      }

      Column {
        id: emptyNotificationsState

        visible: notificationViewport.count === 0
        width: parent.width
        spacing: Theme.gapXs

        UiText {
          width: parent.width
          text: "No notifications"
          size: UiText.Size.Small
          font.weight: Font.DemiBold
          horizontalAlignment: Text.AlignHCenter
        }

        UiText {
          width: parent.width
          text: "New messages will show up here."
          size: UiText.Size.ExtraSmall
          tone: UiText.Tone.Subtle
          wrapMode: Text.WordWrap
          horizontalAlignment: Text.AlignHCenter
        }
      }

      Item {
        anchors.top: parent.top
        width: parent.width
        height: notificationListColumn.scrollIndicatorHeight
        visible: popover.controller.notificationCount > 0

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          opacity: notificationListColumn.notificationListHasMoreAbove ? 1 : 0
          gradient: Gradient {
            GradientStop {
              position: 0.0
              color: popover.withAlpha(Theme.submenu, 1)
            }
            GradientStop {
              position: 1.0
              color: popover.withAlpha(Theme.submenu, 0)
            }
          }
        }

        UiIcon {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.top: parent.top
          width: Theme.iconGlyphSm
          height: Theme.iconGlyphSm
          name: "chevron-up"
          strokeColor: Theme.textSubtle
          opacity: notificationListColumn.notificationListHasMoreAbove ? 0.8 : 0
        }
      }

      Item {
        anchors.bottom: parent.bottom
        width: parent.width
        height: notificationListColumn.scrollIndicatorHeight
        visible: popover.controller.notificationCount > 0

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          opacity: notificationListColumn.notificationListHasMoreBelow ? 1 : 0
          gradient: Gradient {
            GradientStop {
              position: 0.0
              color: popover.withAlpha(Theme.submenu, 0)
            }
            GradientStop {
              position: 1.0
              color: popover.withAlpha(Theme.submenu, 1)
            }
          }
        }

        UiIcon {

          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          width: Theme.iconGlyphSm
          height: Theme.iconGlyphSm
          name: "chevron-down"
          strokeColor: Theme.textSubtle
          opacity: notificationListColumn.notificationListHasMoreBelow ? 0.8 : 0
        }
      }
    }

    Column {
      width: parent.width
      spacing: 4
      visible: popover.controller.notificationCount > 0

      Controls.Divider {
        horizontalInset: Theme.controlSm / 2
      }

      Controls.PopoverMenuAction {
        width: parent.width
        title: "Clear All"
        onClicked: popover.controller.clearEntries()
      }
    }
  }
}
