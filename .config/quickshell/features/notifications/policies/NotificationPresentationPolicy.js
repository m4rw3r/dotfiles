.pragma library

const notificationGroupPrefix = "x-quickshell-group:";

function appLabel(entry) {
    if (!entry)
        return "Notifications";
    if (entry.appName)
        return entry.appName;
    if (entry.desktopEntry)
        return entry.desktopEntry;
    return "Notification";
}

function notificationGroup(entry) {
    const category = entry && typeof entry.category === "string" ? entry.category : "";
    if (!category.startsWith(notificationGroupPrefix))
        return null;

    let metadata;
    try {
        metadata = JSON.parse(category.slice(notificationGroupPrefix.length));
    } catch (_) {
        return null;
    }

    if (!metadata || metadata.version !== 1 || typeof metadata.key !== "string"
            || typeof metadata.label !== "string")
        return null;

    const key = metadata.key.trim();
    const label = metadata.label.replace(/\s+/g, " ").trim();
    if (key === "" || key.length > 255 || label === "" || label.length > 255)
        return null;

    return {
        key: `notification-group:${key}`,
        label
    };
}

function groupLabel(entry) {
    const group = notificationGroup(entry);
    return group ? group.label : appLabel(entry);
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
    const group = notificationGroup(entry);
    if (group)
        return group.key;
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
                label: groupLabel(entry)
            });
        }

        const group = groups[groupIndex];
        group.entries.push(entry);
        group.entryCount += 1;
        if (entry && entry.unread)
            group.unreadCount += 1;
        if (entry && entry.unread && entry.urgency === criticalUrgency)
            group.criticalUnreadCount += 1;
    }
    return groups;
}

function actionDescriptors(entry) {
    return entry && entry.live && Array.isArray(entry.actions) ? entry.actions : [];
}

function primaryActionLabel(entry) {
    const action = primaryAction(entry);
    return action ? String(action.text || "") : "";
}

function primaryAction(entry) {
    const actions = actionDescriptors(entry);
    for (let index = 0; index < actions.length; index += 1) {
        if (actions[index] && actions[index].primary)
            return actions[index];
    }
    return null;
}

function entryHasFocusTarget(entry) {
    return !!entry && typeof entry.niriWindowId === "string" && entry.niriWindowId !== "";
}
