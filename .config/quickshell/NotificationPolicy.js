.pragma library

function boundedText(value, limit) {
    const maximumLength = Math.max(0, Number(limit) || 0);
    const source = String(value || "");
    const normalized = (maximumLength > 0 ? source.slice(0, maximumLength) : source).replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
    return maximumLength > 0 && normalized.length > maximumLength ? normalized.slice(0, maximumLength).trim() : normalized;
}

function safeImageSource(value, maximumLength) {
    const source = String(value || "").trim();
    const limit = Math.max(0, Number(maximumLength) || 0);
    if (source === "" || (limit > 0 && source.length > limit))
        return "";
    if (source.startsWith("image://icon/"))
        return "";
    return source.startsWith("image://") || source.startsWith("file:") ? source : "";
}

function deadlines(receivedAt, expireTimeout, critical, transient, defaultTimeoutMs, minimumToastMs, maximumToastMs) {
    const now = Math.max(0, Number(receivedAt) || 0);
    const timeout = Number(expireTimeout);
    const fallback = Math.max(1, Math.round(Number(defaultTimeoutMs) || 1));
    const minimumToast = Math.max(1, Math.round(Number(minimumToastMs) || 1));
    const maximumToast = Math.max(minimumToast, Math.round(Number(maximumToastMs) || minimumToast));

    if (Number.isFinite(timeout) && timeout > 0) {
        const protocolTimeout = Math.max(1, Math.round(timeout));
        const toastTimeout = Math.max(minimumToast, Math.min(maximumToast, protocolTimeout));
        return {
            toastExpiresAt: critical ? 0 : now + toastTimeout,
            notificationExpiresAt: now + protocolTimeout
        };
    }

    if (timeout === 0) {
        return {
            toastExpiresAt: critical || transient ? 0 : now + fallback,
            notificationExpiresAt: 0
        };
    }

    return {
        toastExpiresAt: critical ? 0 : now + fallback,
        notificationExpiresAt: critical ? 0 : now + fallback
    };
}
