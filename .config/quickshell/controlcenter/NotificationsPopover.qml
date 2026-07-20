pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQml
import Quickshell.Services.Notifications
import "../NotificationHistoryPolicy.js" as NotificationHistoryPolicy
import "../theme"
import "../ui/primitives"
import "../ui/controls" as Controls
import "../ui/patterns" as Patterns

Patterns.HeroSheetPopover {
  id: popover

  required property var controller
  readonly property var notificationCenter: controller ? controller.notificationCenter : null
  property var historyGroups: []
  property real lastStableHistoryContentY: 0
  property real pendingHistoryContentY: 0
  property bool historyContentYRestoreScheduled: false
  property int historyModelGeneration: 0
  property int pendingHistoryRestoreGeneration: 0

  visible: controller ? controller.notificationsOpen : false
  iconName: popover.controller && popover.controller.notificationsCriticalUnread ? "bell-ring" : "bell"
  title: "Notifications"
  subtitle: popover.controller && popover.controller.unreadNotificationCount > 0 && notificationCenter ? notificationCenter.unreadCountLabel() : "You're all caught up."

  onVisibleChanged: {
    if (visible) {
      replaceHistoryGroupsPreservingContentY();
      return;
    }

    historyModelGeneration += 1;
    historyContentYRestoreScheduled = false;
  }
  onNotificationCenterChanged: {
    if (visible)
      replaceHistoryGroupsPreservingContentY();
  }

  function withAlpha(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, alpha);
  }

  function replaceHistoryGroupsPreservingContentY() {
    if (!visible)
      return;

    if (!historyContentYRestoreScheduled)
      pendingHistoryContentY = lastStableHistoryContentY;

    historyModelGeneration += 1;
    pendingHistoryRestoreGeneration = historyModelGeneration;
    historyContentYRestoreScheduled = true;
    historyGroups = notificationCenter ? notificationCenter.groupedEntries : [];
    Qt.callLater(restoreHistoryContentY, pendingHistoryRestoreGeneration, false);
  }

  function restoreHistoryContentY(generation, retried) {
    if (generation !== historyModelGeneration
        || generation !== pendingHistoryRestoreGeneration
        || !historyContentYRestoreScheduled
        || !visible)
      return;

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
    size: "xs"
    tone: "muted"
    font.weight: Font.DemiBold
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
    readonly property var actions: popover.notificationCenter ? popover.notificationCenter.actionDescriptors(entry) : []
    readonly property var directActions: actions.slice(0, 2)
    readonly property var overflowActions: actions.slice(2)
    readonly property string primaryActionLabel: popover.notificationCenter ? popover.notificationCenter.primaryActionLabel(entry) : ""
    readonly property string appLabel: popover.notificationCenter ? popover.notificationCenter.appLabel(entry) : "Notification"
    readonly property string summaryLabel: popover.notificationCenter ? popover.notificationCenter.summaryLabel(entry) : ""
    readonly property string bodyLabel: popover.notificationCenter ? popover.notificationCenter.bodyLabel(entry) : ""
    readonly property bool hasFocusTarget: popover.notificationCenter ? popover.notificationCenter.entryHasFocusTarget(entry) : false
    readonly property bool hasBody: bodyLabel !== ""
    readonly property bool hasPrimaryAction: actions.length > 0
    readonly property bool rowClickable: hasFocusTarget || hasPrimaryAction
    property bool dividerVisible: false
    property int frameHorizontalPadding: Theme.gapSm
    readonly property bool actionsExpanded: !!(popover.controller && entry && popover.controller.isNotificationActionExpanded(entry.uid))
    readonly property real detailInset: showSourceBadge ? Theme.controlSm + Theme.gapSm : 0

    width: parent ? parent.width : implicitWidth
    implicitHeight: cardFrame.implicitHeight
    color: "transparent"
    outlined: false
    radius: Theme.radiusMd
    border.width: 0

    NotificationRowFrame {
      id: cardFrame

      width: parent.width
      critical: card.critical
      clickable: card.rowClickable
      horizontalPadding: card.frameHorizontalPadding
      onClicked: {
        if (popover.notificationCenter)
          popover.notificationCenter.activateEntry(card.entry);
      }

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
              size: "xs"
              tone: "muted"
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }

            UiText {
              id: ageLabel

              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: popover.notificationCenter ? popover.notificationCenter.ageLabel(card.entry) : ""
              size: "xs"
              tone: "subtle"
            }
          }

          UiText {
            width: parent.width
            text: card.summaryLabel
            size: "sm"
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
          variant: "minimal"
          iconName: "x"
          onClicked: {
            if (popover.controller)
              popover.controller.collapseNotificationAction(card.entry.uid);
            if (popover.notificationCenter)
              popover.notificationCenter.forgetEntry(card.entry);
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
          size: "xs"
          tone: "subtle"
          wrapMode: Text.WordWrap
          maximumLineCount: 3
          elide: Text.ElideRight
          textFormat: Text.PlainText
        }
      }

      Patterns.NotificationContentImage {
        visible: hasImage
        x: card.detailInset
        width: Math.max(0, parent.width - card.detailInset)
        imageSource: card.entry ? String(card.entry.image || "") : ""
        maximumHeight: 160
      }

      Item {
        visible: card.actions.length > 0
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
                if (popover.controller)
                  popover.controller.collapseNotificationAction(card.entry.uid);
                if (popover.notificationCenter)
                  popover.notificationCenter.invokeAction(card.entry, modelData.index);
              }
            }
          }

          Controls.Button {
            visible: card.overflowActions.length > 0
            width: actionColumn.width
            compact: true
            text: card.actionsExpanded ? "Less" : `More (${card.overflowActions.length})`
            onClicked: {
              if (popover.controller)
                popover.controller.toggleNotificationActionExpanded(card.entry.uid);
            }
          }

          Repeater {
            model: card.actionsExpanded ? card.overflowActions : []

            delegate: Controls.Button {
              required property var modelData

              width: actionColumn.width
              compact: true
              text: modelData.text
              onClicked: {
                if (popover.controller)
                  popover.controller.collapseNotificationAction(card.entry.uid);
                if (popover.notificationCenter)
                  popover.notificationCenter.invokeAction(card.entry, modelData.index);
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
    readonly property bool expanded: expandable && popover.controller && popover.controller.isNotificationGroupExpanded(group.key)
    readonly property var latestEntry: group ? group.latestEntry : null

    width: parent ? parent.width : implicitWidth
    spacing: Theme.gapXs

    NotificationRowFrame {
      id: groupHeader

      width: parent.width
      critical: !!(groupSection.group && groupSection.group.criticalUnreadCount > 0)
      clickable: groupSection.expandable && !!popover.controller
      onClicked: {
        if (popover.controller)
          popover.controller.toggleNotificationGroup(groupSection.group.key);
      }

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
          variant: "minimal"
          iconName: "x"
          onClicked: {
            if (popover.controller)
              popover.controller.clearNotificationGroup(groupSection.group.key);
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
            size: "xs"
            tone: groupSection.group && groupSection.group.criticalUnreadCount > 0 ? "accent" : "subtle"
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
              text: groupSection.group ? groupSection.group.appName : "Notifications"
              size: "xs"
              tone: "muted"
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }
          }

          UiText {
            width: parent.width
            text: popover.notificationCenter ? popover.notificationCenter.summaryLabel(groupSection.latestEntry) : ""
            size: "sm"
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
          model: groupSection.expanded && groupSection.group ? groupSection.group.entries : []

          delegate: NotificationInboxCard {
            required property int index
            required property var modelData
            entry: modelData
            showSourceBadge: false
            frameHorizontalPadding: 0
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
    target: popover.notificationCenter
    ignoreUnknownSignals: true

    function onRevisionChanged() {
      if (popover.visible)
        popover.replaceHistoryGroupsPreservingContentY();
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
      visible: popover.controller && popover.controller.notificationCount > 0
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
          : Math.min(popover.controller ? popover.controller.notificationViewportMaxHeight : Theme.controlMd * 6, Math.max(Theme.controlSm, contentHeight))
        clip: true
        model: popover.visible ? popover.historyGroups : []
        spacing: Theme.gapXs
        reuseItems: false
        cacheBuffer: height
        boundsBehavior: Flickable.StopAtBounds

        onContentYChanged: {
          if (popover.visible && !popover.historyContentYRestoreScheduled && Number.isFinite(contentY))
            popover.lastStableHistoryContentY = contentY;
        }

        ScrollBar.vertical: ScrollBar {
          policy: ScrollBar.AsNeeded
        }

        delegate: Loader {
          id: historyBranchLoader

          required property var modelData

          width: ListView.view.width
          height: item ? (item as Item).implicitHeight : 0
          sourceComponent: NotificationHistoryPolicy.branchKind(modelData) === "single"
            ? singleNotificationBranchComponent
            : groupedNotificationBranchComponent

          Binding {
            target: historyBranchLoader.item
            property: "sourceGroup"
            value: historyBranchLoader.modelData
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
          size: "sm"
          font.weight: Font.DemiBold
          horizontalAlignment: Text.AlignHCenter
        }

        UiText {
          width: parent.width
          text: "New messages will show up here."
          size: "xs"
          tone: "subtle"
          wrapMode: Text.WordWrap
          horizontalAlignment: Text.AlignHCenter
        }
      }

      Item {
        anchors.top: parent.top
        width: parent.width
        height: notificationListColumn.scrollIndicatorHeight
        visible: popover.controller && popover.controller.notificationCount > 0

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
        visible: popover.controller && popover.controller.notificationCount > 0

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
          id: notificationMoreIndicator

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
      visible: popover.controller && popover.controller.notificationCount > 0

      Controls.Divider {
        horizontalInset: Theme.controlSm / 2
      }

      Controls.PopoverMenuAction {
        width: parent.width
        title: "Clear All"
        onClicked: {
          if (popover.notificationCenter)
            popover.notificationCenter.clearEntries();
        }
      }
    }
  }
}
