.pragma library

function updateByUid(entries, uid, updater) {
    const source = entries || [];
    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        if (!entry || entry.uid !== uid)
            continue;

        const replacement = updater(entry);
        if (replacement === null || replacement === undefined || replacement === entry)
            return { entries: source, updated: false };

        const updatedEntries = source.slice();
        updatedEntries[index] = replacement;
        return { entries: updatedEntries, updated: true };
    }

    return { entries: source, updated: false };
}

function durableImageSource(source) {
    const value = String(source || "");
    return value.startsWith("file:") ? value : "";
}

function closeEntry(entry) {
    if (!entry || typeof entry !== "object" || Array.isArray(entry))
        throw new TypeError("closeEntry requires a plain notification record");
    const prototype = Object.getPrototypeOf(entry);
    if (prototype !== Object.prototype && prototype !== null)
        throw new TypeError("closeEntry requires a plain notification record");

    return Object.assign({}, entry, {
        live: false,
        image: durableImageSource(entry.image),
        actions: [],
        toastExpiresAt: 0,
        notificationExpiresAt: 0,
        toastPausedRemainingMs: 0
    });
}

function partitionForRetention(entries, toastUids, maxHistoryEntries) {
    const source = entries || [];
    const visible = {};
    const toastSource = toastUids || [];
    const persistentLimit = Math.max(0, Math.trunc(Number(maxHistoryEntries) || 0));
    const keptEntries = [];
    const prunedEntries = [];
    let persistentCount = 0;

    for (let index = 0; index < toastSource.length; index += 1)
        visible[String(toastSource[index])] = true;

    for (let index = 0; index < source.length; index += 1) {
        const entry = source[index];
        if (!entry) {
            prunedEntries.push(entry);
            continue;
        }

        const visibleToast = !!visible[String(entry.uid)];
        const keepPersistent = (!entry.transient || entry.resident) && !visibleToast && persistentCount < persistentLimit;
        if (visibleToast || keepPersistent) {
            keptEntries.push(entry);
            if (keepPersistent)
                persistentCount += 1;
        } else {
            prunedEntries.push(entry);
        }
    }

    return {
        keptEntries,
        prunedEntries
    };
}

function removeUids(list, removedUids) {
    const source = list || [];
    const removed = {};
    const removedSource = removedUids || [];
    for (let index = 0; index < removedSource.length; index += 1)
        removed[String(removedSource[index])] = true;

    let changed = false;
    const result = [];
    for (let index = 0; index < source.length; index += 1) {
        const value = source[index];
        if (removed[String(value)]) {
            changed = true;
            continue;
        }
        result.push(value);
    }

    return changed ? result : source;
}
