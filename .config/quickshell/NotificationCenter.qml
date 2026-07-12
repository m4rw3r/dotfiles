pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell.Io
import Quickshell.Services.Notifications
import "NotificationPolicy.js" as NotificationPolicy

Item {
    id: root

    property var entries: []
    property var toastUids: []
    property int revision: 0
    property int nextUid: 1
    property int pendingFocusUid: -1
    property int pendingFocusWindowId: 0
    property int queuedFocusUid: -1
    property int queuedFocusWindowId: 0
    property bool focusLookupBusy: false
    property int focusActionUid: -1
    property int focusActionWindowId: 0
    property var notificationWatchers: ({})
    property var pendingEntrySyncs: ({})
    property bool entrySyncScheduled: false
    property int maxToasts: 3
    property int maxHistoryEntries: 80
    property int maxLiveNotifications: 80
    property int maxActions: 12
    readonly property var groupedEntries: buildGroups(entries)
    readonly property int unreadCount: countUnread(entries)
    readonly property int criticalUnreadCount: countCriticalUnread(entries)
    readonly property bool hasUnread: unreadCount > 0
    readonly property bool hasCriticalUnread: criticalUnreadCount > 0
    readonly property var latestEntry: entries.length > 0 ? entries[0] : null
    readonly property var latestUnreadEntry: firstUnread(entries)
    readonly property var footerEntry: hasUnread ? latestUnreadEntry : latestEntry
    readonly property int trackedCount: entries.length
    readonly property real defaultToastTimeoutMs: 6500
    readonly property int minimumToastTimeoutMs: 3500
    readonly property int maximumToastTimeoutMs: 12000
    readonly property int maximumAppNameLength: 128
    readonly property int maximumDesktopEntryLength: 256
    readonly property int maximumSummaryLength: 512
    readonly property int maximumBodyLength: 4096
    readonly property int maximumActionLabelLength: 20
    readonly property int maximumImageSourceLength: 2048
    readonly property url notificationSoundSource: "file:///usr/share/sounds/freedesktop/stereo/message.oga"

    Component {
        id: notificationWatcherComponent

        Connections {
            id: watcher

            required property int uid
            required property var controller
            required property var notification

            target: notification
            ignoreUnknownSignals: true

            function queueSync() {
                controller.queueEntrySync(uid);
            }

            function onExpireTimeoutChanged() { queueSync(); }
            function onAppNameChanged() { queueSync(); }
            function onAppIconChanged() { queueSync(); }
            function onSummaryChanged() { queueSync(); }
            function onBodyChanged() { queueSync(); }
            function onUrgencyChanged() { queueSync(); }
            function onActionsChanged() { queueSync(); }
            function onHasActionIconsChanged() { queueSync(); }
            function onResidentChanged() { queueSync(); }
            function onTransientChanged() { queueSync(); }
            function onDesktopEntryChanged() { queueSync(); }
            function onImageChanged() { queueSync(); }
            function onHintsChanged() { queueSync(); }
            function onClosed() {
                controller.removeNotificationWatcher(uid);
                controller.markClosed(uid);
            }
        }
    }

    function cleanText(text, maximumLength) {
        return NotificationPolicy.boundedText(text, maximumLength === undefined ? maximumBodyLength : maximumLength);
    }

    function integerHint(hints, name) {
        if (!hints || name === "")
            return 0;

        const value = Number(hints[name]);
        if (!Number.isInteger(value) || value <= 0)
            return 0;
        return value;
    }

    function windowListContainsId(text, windowId) {
        if (windowId <= 0)
            return false;

        try {
            const windows = JSON.parse(String(text || "[]"));
            for (let index = 0; index < windows.length; index += 1) {
                const window = windows[index];
                if (Number(window && window.id) === windowId)
                    return true;
            }
        } catch (error) {
            return false;
        }

        return false;
    }

    function appLabel(entry) {
        if (!entry)
            return "Notifications";
        if (entry.appName !== "")
            return entry.appName;
        if (entry.desktopEntry !== "")
            return entry.desktopEntry;
        return "Notification";
    }

    function summaryLabel(entry) {
        if (!entry)
            return "No notifications";
        if (entry.summary !== "")
            return entry.summary;
        if (entry.body !== "")
            return entry.body;
        return appLabel(entry);
    }

    function bodyLabel(entry) {
        if (!entry)
            return "";
        if (entry.body === "" || entry.body === entry.summary)
            return "";
        return entry.body;
    }

    function ageLabel(entry) {
        if (!entry || !entry.receivedAt)
            return "";

        const elapsedSeconds = Math.max(1, Math.floor((Date.now() - entry.receivedAt) / 1000));
        if (elapsedSeconds < 60)
            return `${elapsedSeconds}s`;

        const elapsedMinutes = Math.floor(elapsedSeconds / 60);
        if (elapsedMinutes < 60)
            return `${elapsedMinutes}m`;

        const elapsedHours = Math.floor(elapsedMinutes / 60);
        if (elapsedHours < 24)
            return `${elapsedHours}h`;

        return `${Math.floor(elapsedHours / 24)}d`;
    }

    function unreadCountLabel() {
        if (unreadCount <= 0)
            return "";
        if (unreadCount === 1)
            return "1 unread";
        return `${unreadCount} unread`;
    }

    function trackedCountLabel() {
        if (trackedCount <= 0)
            return "";
        if (trackedCount === 1)
            return "1 item";
        return `${trackedCount} items`;
    }

    function sourceKey(entry) {
        if (!entry)
            return "notifications";

        const desktopEntry = cleanText(entry.desktopEntry);
        if (desktopEntry !== "")
            return `desktop:${desktopEntry}`;

        const appName = cleanText(entry.appName);
        if (appName !== "")
            return `app:${appName}`;

        return `fallback:${cleanText(entry.appIcon)}:${cleanText(entry.summary)}`;
    }

    function buildGroups(list) {
        const groups = [];
        const indexByKey = {};

        for (let index = 0; index < list.length; index += 1) {
            const entry = list[index];
            const key = sourceKey(entry);
            let groupIndex = indexByKey[key];

            if (groupIndex === undefined) {
                groupIndex = groups.length;
                indexByKey[key] = groupIndex;
                groups.push({
                    key: key,
                    latestEntry: entry,
                    entries: [],
                    entryCount: 0,
                    unreadCount: 0,
                    criticalUnreadCount: 0,
                    liveCount: 0,
                    appName: appLabel(entry),
                    appIcon: entry ? String(entry.appIcon || "") : ""
                });
            }

            const group = groups[groupIndex];
            group.entries.push(entry);
            group.entryCount += 1;
            if (entry.unread)
                group.unreadCount += 1;
            if (entry.unread && entry.urgency === NotificationUrgency.Critical)
                group.criticalUnreadCount += 1;
            if (entry.live)
                group.liveCount += 1;
        }

        return groups;
    }

    function primaryAction(entry) {
        const actions = entry && entry.notification && entry.live ? entry.notification.actions : null;
        if (!actions || actions.length <= 0)
            return null;

        for (let index = 0; index < actions.length; index += 1) {
            if (String(actions[index].identifier || "") === "default")
                return actions[index];
        }

        return actions[0];
    }

    function actionDescriptors(entry) {
        const actions = entry && entry.notification && entry.live ? entry.notification.actions : null;
        if (!actions)
            return [];

        const descriptors = [];
        const count = Math.min(actions.length, maxActions);
        const primary = primaryAction(entry);
        for (let index = 0; index < count; index += 1) {
            const action = actions[index];
            const text = cleanText(action.text, maximumActionLabelLength);
            descriptors.push({
                index: index,
                primary: action === primary,
                text: text === "" ? "Open" : text
            });
        }
        return descriptors;
    }

    function primaryActionLabel(entry) {
        const action = primaryAction(entry);
        if (!action)
            return "";

        const text = cleanText(action.text);
        if (text === "")
            return "Open";
        return text.length > 14 ? "Open" : text;
    }

    function toastTimeoutMs(entry) {
        if (!entry)
            return 0;
        if (Number(entry.toastPausedRemainingMs || 0) > 0)
            return Number(entry.toastPausedRemainingMs);
        if (Number(entry.toastExpiresAt || 0) <= 0)
            return 0;
        return Math.max(0, Number(entry.toastExpiresAt) - Date.now());
    }

    function toastRemainingMs(entry) {
        if (!entry)
            return 0;
        if (Number(entry.toastPausedRemainingMs || 0) > 0)
            return Number(entry.toastPausedRemainingMs);
        if (!entry.toastExpiresAt)
            return 0;
        return Math.max(0, entry.toastExpiresAt - Date.now());
    }

    function entryForUid(uid) {
        for (let index = 0; index < entries.length; index += 1) {
            if (entries[index].uid === uid)
                return entries[index];
        }

        return null;
    }

    function entryHasFocusTarget(entryOrUid) {
        const entry = typeof entryOrUid === "number" ? entryForUid(entryOrUid) : entryOrUid;
        return !!entry && Number(entry.niriWindowId || 0) > 0;
    }

    function setEntries(nextEntries) {
        entries = nextEntries;
        revision += 1;
        Qt.callLater(root.scheduleDeadlines);
    }

    function setToastUids(nextToastUids) {
        toastUids = nextToastUids;
        revision += 1;
    }

    function releaseLiveNotification(entry, reason) {
        if (!entry || !entry.notification || !entry.live)
            return;

        const notification = entry.notification;
        removeNotificationWatcher(entry.uid);
        entry.notification = null;
        entry.live = false;

        if (reason === "dismiss")
            notification.dismiss();
        else if (reason === "expire")
            notification.expire();
    }

    function releaseLiveNotifications(list, reason) {
        for (let index = 0; index < list.length; index += 1) {
            releaseLiveNotification(list[index], reason);
        }
    }

    function connectNotificationWatcher(uid, notification) {
        if (!notification)
            return;

        const watcher = notificationWatcherComponent.createObject(root, {
            uid: uid,
            controller: root,
            notification: notification
        });
        if (!watcher)
            return;

        const nextWatchers = Object.assign({}, notificationWatchers);
        nextWatchers[uid] = watcher;
        notificationWatchers = nextWatchers;
    }

    function removeNotificationWatcher(uid) {
        const watcher = notificationWatchers[uid];
        if (!watcher)
            return;

        const nextWatchers = Object.assign({}, notificationWatchers);
        delete nextWatchers[uid];
        notificationWatchers = nextWatchers;
        delete pendingEntrySyncs[uid];
        watcher.destroy();
    }

    function queueEntrySync(uid) {
        if (!notificationWatchers[uid])
            return;
        pendingEntrySyncs[uid] = true;
        if (entrySyncScheduled)
            return;
        entrySyncScheduled = true;
        Qt.callLater(root.flushPendingEntrySyncs);
    }

    function flushPendingEntrySyncs() {
        entrySyncScheduled = false;
        const uids = Object.keys(pendingEntrySyncs);
        pendingEntrySyncs = {};

        for (let index = 0; index < uids.length; index += 1)
            syncEntry(Number(uids[index]));
    }

    function syncEntry(uid) {
        const existing = entryForUid(uid);
        if (!existing || !existing.live || !existing.notification)
            return;

        const nextEntries = entries.slice();
        for (let index = 0; index < nextEntries.length; index += 1) {
            if (nextEntries[index].uid !== uid)
                continue;
            nextEntries[index] = snapshot(existing.notification, uid, existing);
            setEntries(nextEntries);
            enforceLiveLimit();
            pruneHistory();
            return;
        }
    }

    function enforceLiveLimit() {
        const liveEntries = entries.filter(entry => entry && entry.live && entry.notification);
        let excess = liveEntries.length - maxLiveNotifications;
        if (excess <= 0)
            return;

        const candidates = liveEntries.slice().reverse().filter(entry => entry.urgency !== NotificationUrgency.Critical)
            .concat(liveEntries.slice().reverse().filter(entry => entry.urgency === NotificationUrgency.Critical));
        for (let index = 0; index < candidates.length && excess > 0; index += 1) {
            expireNotification(candidates[index].uid);
            excess -= 1;
        }
    }

    function pruneHistory() {
        const visibleToastUids = {};
        const keptUids = {};
        const nextEntries = [];
        const prunedEntries = [];
        let persistentCount = 0;

        for (let index = 0; index < toastUids.length; index += 1) {
            visibleToastUids[toastUids[index]] = true;
        }

        for (let index = 0; index < entries.length; index += 1) {
            const entry = entries[index];
            const visibleToast = !!visibleToastUids[entry.uid];
            const keepPersistent = !entry.transient && persistentCount < maxHistoryEntries;

            if (visibleToast || keepPersistent) {
                nextEntries.push(entry);
                keptUids[entry.uid] = true;
                if (!entry.transient && !visibleToast)
                    persistentCount += 1;
            } else {
                prunedEntries.push(entry);
            }
        }

        if (prunedEntries.length === 0)
            return;

        releaseLiveNotifications(prunedEntries, "expire");
        setEntries(nextEntries);

        const nextToastUids = toastUids.filter(uid => !!keptUids[uid]);
        if (nextToastUids.length !== toastUids.length)
            setToastUids(nextToastUids);
    }

    function startEntryFocusLookup(uid, windowId) {
        pendingFocusUid = uid;
        pendingFocusWindowId = windowId;
        focusLookupBusy = true;
        notificationWindowLookupProcess.exec(["niri", "msg", "-j", "windows"]);
    }

    function requestEntryFocus(uid, windowId) {
        if (uid < 0 || windowId <= 0)
            return;

        if (focusLookupBusy || focusActionUid >= 0) {
            queuedFocusUid = uid;
            queuedFocusWindowId = windowId;
            return;
        }

        startEntryFocusLookup(uid, windowId);
    }

    function finishEntryFocusRequest() {
        if (queuedFocusUid < 0 || queuedFocusWindowId <= 0)
            return;

        const nextUid = queuedFocusUid;
        const nextWindowId = queuedFocusWindowId;
        queuedFocusUid = -1;
        queuedFocusWindowId = 0;
        startEntryFocusLookup(nextUid, nextWindowId);
    }

    function pauseToast(uid) {
        const entry = entryForUid(uid);
        if (!entry || Number(entry.toastExpiresAt || 0) <= 0 || Number(entry.toastPausedRemainingMs || 0) > 0)
            return;

        const nextEntries = entries.slice();
        for (let index = 0; index < nextEntries.length; index += 1) {
            if (nextEntries[index].uid !== uid)
                continue;
            nextEntries[index] = Object.assign({}, nextEntries[index], {
                toastPausedRemainingMs: Math.max(1, toastRemainingMs(entry)),
                toastExpiresAt: 0
            });
            setEntries(nextEntries);
            return;
        }
    }

    function resumeToast(uid) {
        const entry = entryForUid(uid);
        const remainingMs = Number(entry && entry.toastPausedRemainingMs || 0);
        if (!entry || remainingMs <= 0)
            return;

        const nextEntries = entries.slice();
        for (let index = 0; index < nextEntries.length; index += 1) {
            if (nextEntries[index].uid !== uid)
                continue;
            nextEntries[index] = Object.assign({}, nextEntries[index], {
                toastPausedRemainingMs: 0,
                toastExpiresAt: Date.now() + remainingMs
            });
            setEntries(nextEntries);
            return;
        }
    }

    function countUnread(list) {
        let count = 0;

        for (let index = 0; index < list.length; index += 1) {
            if (list[index].unread)
                count += 1;
        }

        return count;
    }

    function countCriticalUnread(list) {
        let count = 0;

        for (let index = 0; index < list.length; index += 1) {
            const entry = list[index];
            if (entry.unread && entry.urgency === NotificationUrgency.Critical)
                count += 1;
        }

        return count;
    }

    function firstUnread(list) {
        for (let index = 0; index < list.length; index += 1) {
            if (list[index].unread)
                return list[index];
        }

        return null;
    }

    function snapshot(notification, uid, existing) {
        const updatedAt = Date.now();
        const receivedAt = existing ? existing.receivedAt : updatedAt;
        const expireTimeout = Number(notification.expireTimeout || 0);
        const transient = !!notification.transient;
        const critical = notification.urgency === NotificationUrgency.Critical;
        const deadlines = NotificationPolicy.deadlines(updatedAt, expireTimeout, critical, transient, defaultToastTimeoutMs, minimumToastTimeoutMs, maximumToastTimeoutMs);
        const toastPaused = existing && Number(existing.toastPausedRemainingMs || 0) > 0;
        const toastPausedRemainingMs = toastPaused && deadlines.toastExpiresAt > 0 ? Math.max(1, deadlines.toastExpiresAt - updatedAt) : 0;

        return {
            uid: uid,
            id: notification.id,
            notification: notification,
            live: true,
            unread: existing ? existing.unread : !notification.lastGeneration,
            transient: transient,
            resident: notification.resident,
            urgency: notification.urgency,
            appName: cleanText(notification.appName, maximumAppNameLength),
            desktopEntry: cleanText(notification.desktopEntry, maximumDesktopEntryLength),
            appIcon: String(notification.appIcon || ""),
            summary: cleanText(notification.summary, maximumSummaryLength),
            body: cleanText(notification.body, maximumBodyLength),
            image: NotificationPolicy.safeImageSource(notification.image, maximumImageSourceLength),
            niriWindowId: integerHint(notification.hints, "x-niri-window-id"),
            receivedAt: receivedAt,
            updatedAt: updatedAt,
            expireTimeout: expireTimeout,
            toastExpiresAt: toastPaused ? 0 : deadlines.toastExpiresAt,
            notificationExpiresAt: deadlines.notificationExpiresAt,
            toastPausedRemainingMs: toastPausedRemainingMs,
            lastGeneration: notification.lastGeneration
        };
    }

    function trackNotification(notification) {
        if (!notification)
            return;

        notification.tracked = true;

        const uid = nextUid;
        nextUid += 1;

        const entry = snapshot(notification, uid, null);
        const nextEntries = entries.slice();
        nextEntries.unshift(entry);
        setEntries(nextEntries);
        connectNotificationWatcher(uid, notification);

        if (!notification.lastGeneration)
            queueToast(uid);

        enforceLiveLimit();
        pruneHistory();
    }

    function queueToast(uid) {
        const nextToastUids = toastUids.filter(existingUid => existingUid !== uid);
        nextToastUids.unshift(uid);
        const evictedUids = nextToastUids.length > maxToasts ? nextToastUids.slice(maxToasts) : [];
        if (nextToastUids.length > maxToasts)
            nextToastUids.length = maxToasts;
        setToastUids(nextToastUids);

        for (let index = 0; index < evictedUids.length; index += 1) {
            const evictedEntry = entryForUid(evictedUids[index]);
            if (evictedEntry && evictedEntry.transient)
                expireNotification(evictedEntry.uid);
        }

        playToastSound();
    }

    function scheduleDeadlines() {
        const now = Date.now();
        let nextExpiresAt = 0;
        const visibleToastUids = {};
        for (let index = 0; index < toastUids.length; index += 1)
            visibleToastUids[toastUids[index]] = true;

        for (let index = 0; index < entries.length; index += 1) {
            const entry = entries[index];
            if (!entry || !entry.live)
                continue;

            const toastExpiresAt = visibleToastUids[entry.uid] ? Number(entry.toastExpiresAt || 0) : 0;
            const notificationExpiresAt = Number(entry.notificationExpiresAt || 0);
            const entryExpiresAt = toastExpiresAt > 0 && notificationExpiresAt > 0 ? Math.min(toastExpiresAt, notificationExpiresAt) : Math.max(toastExpiresAt, notificationExpiresAt);
            if (entryExpiresAt <= 0)
                continue;
            if (entryExpiresAt <= now) {
                nextExpiresAt = now + 1;
                break;
            }
            if (nextExpiresAt <= 0 || entryExpiresAt < nextExpiresAt)
                nextExpiresAt = entryExpiresAt;
        }

        if (nextExpiresAt <= 0) {
            notificationExpiryTimer.stop();
            return;
        }

        notificationExpiryTimer.interval = Math.max(1, nextExpiresAt - now);
        notificationExpiryTimer.restart();
    }

    function processDueDeadlines() {
        const now = Date.now();
        const dueToastUids = [];
        const dueNotificationUids = [];
        const visibleToastUids = {};
        for (let index = 0; index < toastUids.length; index += 1)
            visibleToastUids[toastUids[index]] = true;

        for (let index = 0; index < entries.length; index += 1) {
            const entry = entries[index];
            if (!entry || !entry.live)
                continue;
            const toastExpiresAt = Number(entry.toastExpiresAt || 0);
            const notificationExpiresAt = Number(entry.notificationExpiresAt || 0);
            if (visibleToastUids[entry.uid] && toastExpiresAt > 0 && toastExpiresAt <= now)
                dueToastUids.push(entry.uid);
            if (notificationExpiresAt > 0 && notificationExpiresAt <= now)
                dueNotificationUids.push(entry.uid);
        }

        for (let index = 0; index < dueToastUids.length; index += 1)
            dismissToast(dueToastUids[index]);
        for (let index = 0; index < dueNotificationUids.length; index += 1)
            expireNotification(dueNotificationUids[index]);

        scheduleDeadlines();
    }

    function playToastSound() {
        if (notificationSoundPlayer.mediaStatus === MediaPlayer.InvalidMedia)
            return;
        if (notificationSoundPlayer.playbackState === MediaPlayer.PlayingState)
            notificationSoundPlayer.stop();
        notificationSoundPlayer.position = 0;
        notificationSoundPlayer.play();
    }

    function dismissToast(uid, shouldPrune) {
        const nextToastUids = toastUids.filter(existingUid => existingUid !== uid);
        if (nextToastUids.length !== toastUids.length) {
            setToastUids(nextToastUids);
            if (shouldPrune === undefined || shouldPrune)
                pruneHistory();
        }
    }

    function expireNotification(uid) {
        const entry = entryForUid(uid);
        dismissToast(uid, false);
        if (!entry) {
            pruneHistory();
            return;
        }

        releaseLiveNotification(entry, "expire");
        markClosed(uid);
    }

    function markClosed(uid) {
        removeNotificationWatcher(uid);
        dismissToast(uid, false);

        const nextEntries = entries.slice();
        let updated = false;

        for (let index = 0; index < nextEntries.length; index += 1) {
            if (nextEntries[index].uid !== uid)
                continue;
            nextEntries[index] = Object.assign({}, nextEntries[index], {
                notification: null,
                live: false
            });
            updated = true;
            break;
        }

        if (updated)
            setEntries(nextEntries);

        pruneHistory();
    }

    function markRead(entryOrUid) {
        const uid = typeof entryOrUid === "number" ? entryOrUid : (entryOrUid ? entryOrUid.uid : -1);
        if (uid < 0)
            return;

        const nextEntries = entries.slice();
        let updated = false;

        for (let index = 0; index < nextEntries.length; index += 1) {
            if (nextEntries[index].uid !== uid || !nextEntries[index].unread)
                continue;
            nextEntries[index] = Object.assign({}, nextEntries[index], {
                unread: false
            });
            updated = true;
            break;
        }

        if (updated)
            setEntries(nextEntries);
    }

    function markAllRead() {
        if (!hasUnread)
            return;

        const nextEntries = [];
        for (let index = 0; index < entries.length; index += 1) {
            const entry = entries[index];
            nextEntries.push(entry.unread ? Object.assign({}, entry, {
                unread: false
            }) : entry);
        }

        setEntries(nextEntries);
    }

    function invokePrimaryAction(entryOrUid) {
        const entry = typeof entryOrUid === "number" ? entryForUid(entryOrUid) : entryOrUid;
        const action = primaryAction(entry);
        if (!action)
            return;

        markRead(entry.uid);
        dismissToast(entry.uid, false);
        action.invoke();
        pruneHistory();
    }

    function invokeAction(entryOrUid, actionIndex) {
        const entry = typeof entryOrUid === "number" ? entryForUid(entryOrUid) : entryOrUid;
        const actions = entry && entry.notification && entry.live ? entry.notification.actions : null;
        const index = Number(actionIndex);
        if (!actions || !Number.isInteger(index) || index < 0 || index >= actions.length || index >= maxActions)
            return;

        markRead(entry.uid);
        dismissToast(entry.uid, false);
        actions[index].invoke();
        pruneHistory();
    }

    function activateEntry(entryOrUid) {
        const entry = typeof entryOrUid === "number" ? entryForUid(entryOrUid) : entryOrUid;
        if (!entry)
            return;

        if (entryHasFocusTarget(entry)) {
            requestEntryFocus(entry.uid, Number(entry.niriWindowId || 0));
            return;
        }

        invokePrimaryAction(entry);
    }

    function closeLive(entryOrUid) {
        const entry = typeof entryOrUid === "number" ? entryForUid(entryOrUid) : entryOrUid;
        if (!entry)
            return;

        dismissToast(entry.uid, false);
        releaseLiveNotification(entry, "dismiss");
        markClosed(entry.uid);
    }

    function forgetEntry(entryOrUid) {
        const uid = typeof entryOrUid === "number" ? entryOrUid : (entryOrUid ? entryOrUid.uid : -1);
        if (uid < 0)
            return;

        const entry = entryForUid(uid);
        dismissToast(uid, false);
        releaseLiveNotification(entry, "dismiss");
        setEntries(entries.filter(existing => existing.uid !== uid));
    }

    function forgetGroup(groupOrKey) {
        const groupKey = typeof groupOrKey === "string" ? groupOrKey : (groupOrKey && groupOrKey.key ? String(groupOrKey.key) : "");
        if (groupKey === "")
            return;

        const removedEntries = [];
        const removedUids = [];
        const nextEntries = [];

        for (let index = 0; index < entries.length; index += 1) {
            const entry = entries[index];
            if (sourceKey(entry) !== groupKey) {
                nextEntries.push(entry);
                continue;
            }

            removedUids.push(entry.uid);
            removedEntries.push(entry);
        }

        if (removedUids.length === 0)
            return;

        setEntries(nextEntries);
        setToastUids(toastUids.filter(existingUid => removedUids.indexOf(existingUid) < 0));
        releaseLiveNotifications(removedEntries, "dismiss");
    }

    function clearEntries() {
        const removedEntries = entries.slice();

        setEntries([]);
        setToastUids([]);
        releaseLiveNotifications(removedEntries, "dismiss");
    }

    NotificationServer {
        id: notificationServer

        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        keepOnReload: true

        onNotification: function (notification) {
            root.trackNotification(notification);
        }
    }

    Timer {
        id: notificationExpiryTimer

        repeat: false
        onTriggered: root.processDueDeadlines()
    }

    StdioCollector {
        id: notificationWindowLookupStdout

        waitForEnd: true
    }

    Process {
        id: notificationWindowLookupProcess

        stdout: notificationWindowLookupStdout

        Component.onCompleted: exited.connect(function (exitCode) {
            const focusUid = root.pendingFocusUid;
            const focusWindowId = root.pendingFocusWindowId;
            const focusEntry = root.entryForUid(focusUid);

            root.pendingFocusUid = -1;
            root.pendingFocusWindowId = 0;
            root.focusLookupBusy = false;

            const canFocus = exitCode === 0 && !!focusEntry && Number(focusEntry.niriWindowId || 0) === focusWindowId && root.windowListContainsId(notificationWindowLookupStdout.text, focusWindowId);

            if (canFocus) {
                root.focusActionUid = focusUid;
                root.focusActionWindowId = focusWindowId;
                notificationFocusProcess.exec(["niri", "msg", "action", "focus-window", "--id", `${focusWindowId}`]);
            } else if (root.primaryAction(focusEntry)) {
                root.invokePrimaryAction(focusEntry);
                root.finishEntryFocusRequest();
            } else {
                root.finishEntryFocusRequest();
            }
        })
    }

    Process {
        id: notificationFocusProcess

        Component.onCompleted: exited.connect(function (exitCode) {
            const focusUid = root.focusActionUid;
            const focusWindowId = root.focusActionWindowId;
            const focusEntry = root.entryForUid(focusUid);

            root.focusActionUid = -1;
            root.focusActionWindowId = 0;

            const focusSucceeded = exitCode === 0 && !!focusEntry && Number(focusEntry.niriWindowId || 0) === focusWindowId;
            if (focusSucceeded) {
                root.markRead(focusUid);
                root.dismissToast(focusUid);
            } else if (root.primaryAction(focusEntry)) {
                root.invokePrimaryAction(focusEntry);
            }

            root.finishEntryFocusRequest();
        })
    }

    AudioOutput {
        id: notificationSoundOutput

        volume: 0.7
    }

    MediaPlayer {
        id: notificationSoundPlayer

        source: root.notificationSoundSource
        audioOutput: notificationSoundOutput
    }
}
