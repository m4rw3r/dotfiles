.pragma library

function visibleUidSet(toastUids) {
    const visible = {};
    const source = toastUids || [];
    for (let index = 0; index < source.length; index += 1)
        visible[String(source[index])] = true;
    return visible;
}

function nextDeadline(entries, toastUids, now) {
    const currentTime = Number(now) || 0;
    const visible = visibleUidSet(toastUids);
    const source = entries || [];
    let earliest = 0;

    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        if (!entry || !entry.live)
            continue;

        const toastDeadline = visible[String(entry.uid)] && Number(entry.toastPausedRemainingMs || 0) <= 0
            ? Number(entry.toastExpiresAt || 0)
            : 0;
        const notificationDeadline = Number(entry["notificationExpiresAt"] || 0);
        const deadlines = [toastDeadline, notificationDeadline];
        for (let deadlineIndex = 0; deadlineIndex < deadlines.length; deadlineIndex += 1) {
            const deadline = deadlines[deadlineIndex];
            if (!Number.isFinite(deadline) || deadline <= 0)
                continue;
            if (deadline <= currentTime)
                return currentTime + 1;
            if (earliest <= 0 || deadline < earliest)
                earliest = deadline;
        }
    }

    return earliest;
}

function dueDeadlines(entries, toastUids, now) {
    const currentTime = Number(now) || 0;
    const visible = visibleUidSet(toastUids);
    const source = entries || [];
    const toastDue = [];
    const notificationDue = [];

    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        if (!entry || !entry.live)
            continue;

        const toastDeadline = Number(entry.toastExpiresAt || 0);
        if (visible[String(entry.uid)]
                && Number(entry.toastPausedRemainingMs || 0) <= 0
                && toastDeadline > 0
                && toastDeadline <= currentTime)
            toastDue.push({ uid: entry.uid, generation: entry.generation, deadline: toastDeadline });

        const notificationDeadline = Number(entry["notificationExpiresAt"] || 0);
        if (notificationDeadline > 0 && notificationDeadline <= currentTime)
            notificationDue.push({ uid: entry.uid, generation: entry.generation, deadline: notificationDeadline });
    }

    return {
        toastDeadlines: toastDue,
        notificationDeadlines: notificationDue
    };
}
