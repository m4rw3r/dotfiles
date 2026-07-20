pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications
import qs.features.notifications.components as NotificationComponents
import qs.theme
import qs.ui.controls as Controls
import qs.ui.primitives as Ui

FocusScope {
    id: root

    required property NotificationCenter notificationCenter
    property bool suspended: false

    implicitWidth: toastColumn.implicitWidth
    implicitHeight: toastColumn.implicitHeight

    component ToastCard: Ui.UiSurface {
        id: card

        required property int toastUid
        required property NotificationCenter notificationCenter
        property bool suspended: false
        readonly property int centerRevision: notificationCenter ? notificationCenter.revision : 0
        readonly property var entry: {
            const revision = centerRevision;
            return notificationCenter ? notificationCenter.entryForUid(toastUid) : null;
        }
        readonly property bool critical: !!(entry && entry.urgency === NotificationUrgency.Critical)
        readonly property string primaryActionLabel: notificationCenter ? notificationCenter.primaryActionLabel(entry) : ""
        readonly property bool focusable: notificationCenter ? notificationCenter.entryHasFocusTarget(entry) : false
        readonly property int remainingMs: notificationCenter ? notificationCenter.toastRemainingMs(entry) : 0
        readonly property bool autoDismiss: !!entry && (Number(entry.toastExpiresAt || 0) > 0 || Number(entry.toastPausedRemainingMs || 0) > 0)
        readonly property bool actionable: focusable || primaryActionLabel !== ""

        function syncSuspension() {
            if (!notificationCenter || !autoDismiss || !entry)
                return;
            if (suspended)
                notificationCenter.pauseToast(toastUid);
            else
                notificationCenter.resumeToast(toastUid);
        }

        visible: !!entry
        width: parent ? parent.width : implicitWidth
        implicitHeight: toastContent.implicitHeight + Theme.insetLg
        tone: Ui.UiSurface.Tone.PanelOverlay
        outlined: false
        radius: Theme.radiusLg
        border.width: Theme.stroke
        border.color: critical ? Theme.accentStrong : Theme.borderStrong
        opacity: entry ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motionFast
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.rightMargin: dismissButton.width
            enabled: card.actionable
            onClicked: {
                if (card.notificationCenter)
                    card.notificationCenter.activateEntry(card.toastUid);
            }
        }

        transform: Translate {
            y: card.opacity < 1 ? -Theme.gapSm : 0
        }

        Column {
            id: toastContent

            width: parent.width - Theme.insetLg
            anchors.left: parent.left
            anchors.leftMargin: Theme.insetSm
            anchors.top: parent.top
            anchors.topMargin: Theme.insetSm
            spacing: Theme.gapSm

            Row {
                width: parent.width
                spacing: Theme.gapSm

                Item {
                    width: Theme.controlMd
                    height: Theme.controlMd

                    Ui.UiSurface {
                        anchors.fill: parent
                        tone: card.critical ? Ui.UiSurface.Tone.Accent : Ui.UiSurface.Tone.Field
                        radius: width / 2
                        outlined: false
                    }

                    Ui.UiIcon {
                        visible: !toastIcon.visible
                        anchors.centerIn: parent
                        width: Theme.iconGlyphMd
                        height: Theme.iconGlyphMd
                        name: card.critical ? "bell-ring" : "bell"
                        strokeColor: card.critical ? Theme.textOnAccent : Theme.text
                    }

                    Ui.ResolvedIconImage {
                        id: toastIcon

                        visible: source !== ""
                        anchors.centerIn: parent
                        implicitSize: Theme.iconGlyphMd
                        asynchronous: true
                        mipmap: true
                        icon: card.entry ? String(card.entry.appIcon || "") : ""
                        desktopEntry: card.entry ? String(card.entry.desktopEntry || "") : ""
                        appName: card.entry ? String(card.entry.appName || "") : ""
                    }
                }

                Column {
                    width: Math.max(0, parent.width - Theme.controlMd - dismissButton.implicitWidth - Theme.gapLg)
                    spacing: Theme.nudge

                    Row {
                        width: parent.width

                        Ui.UiText {
                            width: Math.max(0, parent.width - toastAge.implicitWidth - Theme.gapXs)
                            text: card.notificationCenter ? card.notificationCenter.appLabel(card.entry) : "Notification"
                            size: Ui.UiText.Size.ExtraSmall
                            tone: Ui.UiText.Tone.Muted
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Ui.UiText {
                            id: toastAge

                            text: card.notificationCenter ? card.notificationCenter.ageLabel(card.entry) : ""
                            size: Ui.UiText.Size.ExtraSmall
                            tone: Ui.UiText.Tone.Subtle
                        }
                    }

                    Ui.UiText {
                        width: parent.width
                        text: card.notificationCenter ? card.notificationCenter.summaryLabel(card.entry) : ""
                        size: Ui.UiText.Size.Small
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Ui.UiText {
                        visible: text !== ""
                        width: parent.width
                        text: card.notificationCenter ? card.notificationCenter.bodyLabel(card.entry) : ""
                        size: Ui.UiText.Size.ExtraSmall
                        tone: Ui.UiText.Tone.Subtle
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                Controls.IconButton {
                    id: dismissButton

                    variant: Controls.IconButton.Variant.Minimal
                    iconName: "x"
                    onClicked: {
                        if (card.notificationCenter)
                            card.notificationCenter.closeLive(card.toastUid);
                    }
                }
            }

            NotificationComponents.NotificationContentImage {
                width: parent.width
                imageSource: card.entry ? String(card.entry.image || "") : ""
                maximumHeight: 112
            }
        }

        Component.onCompleted: Qt.callLater(card.syncSuspension)
        onSuspendedChanged: Qt.callLater(card.syncSuspension)
    }

    Column {
        id: toastColumn

        width: Theme.popoverWidthSm + Theme.controlMd + Theme.gapLg
        spacing: Theme.gapSm

        Repeater {
            model: root.notificationCenter ? root.notificationCenter.toastUids : []

            delegate: ToastCard {
                required property var modelData

                toastUid: Number(modelData)
                notificationCenter: root.notificationCenter
                suspended: root.suspended
            }
        }
    }
}
