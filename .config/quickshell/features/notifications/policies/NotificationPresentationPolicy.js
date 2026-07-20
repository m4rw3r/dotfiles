.pragma library

function appLabel(entry) {
    if (!entry)
        return "Notifications";
    if (entry.appName)
        return entry.appName;
    if (entry.desktopEntry)
        return entry.desktopEntry;
    return "Notification";
}

function summaryLabel(entry) {
    if (!entry)
        return "No notifications";
    if (entry.summary)
        return entry.summary;
    if (entry.body)
        return entry.body;
    return appLabel(entry);
}

function bodyLabel(entry) {
    if (!entry || !entry.body || entry.body === entry.summary)
        return "";
    return entry.body;
}

function ageLabel(entry, now) {
    if (!entry || !entry.receivedAt)
        return "";
    const elapsedSeconds = Math.max(1, Math.floor((Number(now) - entry.receivedAt) / 1000));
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

function sourceKey(entry) {
    if (!entry)
        return "notifications";
    if (entry.desktopEntry)
        return `desktop:${entry.desktopEntry}`;
    if (entry.appName)
        return `app:${entry.appName}`;
    return `fallback:${entry.appIcon || ""}:${entry.summary || ""}`;
}

function countUnread(entries) {
    let count = 0;
    const source = entries || [];
    for (let index = 0; index < source.length; index += 1) {
        if (source[index] && source[index].unread)
            count += 1;
    }
    return count;
}

function countCriticalUnread(entries, criticalUrgency) {
    let count = 0;
    const source = entries || [];
    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        if (entry && entry.unread && entry.urgency === criticalUrgency)
            count += 1;
    }
    return count;
}

function firstUnread(entries) {
    const source = entries || [];
    for (let index = 0; index < source.length; index += 1) {
        if (source[index] && source[index].unread)
            return source[index];
    }
    return null;
}

function buildGroups(entries, criticalUrgency) {
    const groups = [];
    const indexByKey = {};
    const source = entries || [];
    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        const key = sourceKey(entry);
        let groupIndex = indexByKey[key];
        if (groupIndex === undefined) {
            groupIndex = groups.length;
            indexByKey[key] = groupIndex;
            groups.push({
                key,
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
        if (entry && entry.unread)
            group.unreadCount += 1;
        if (entry && entry.unread && entry.urgency === criticalUrgency)
            group.criticalUnreadCount += 1;
        if (entry && entry.live)
            group.liveCount += 1;
    }
    return groups;
}

function actionDescriptors(entry) {
    return entry && entry.live && Array.isArray(entry.actions) ? entry.actions : [];
}

function primaryActionLabel(entry) {
    return entry && entry.live ? String(entry.primaryActionLabel || "") : "";
}

function entryHasFocusTarget(entry) {
    return !!entry && Number(entry.niriWindowId || 0) > 0;
}
