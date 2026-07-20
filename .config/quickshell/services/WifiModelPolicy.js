.pragma library

function preferDisplayedCandidate(candidate, current) {
    return !current || candidate.signal > current.signal || (candidate.active && !current.active) || (candidate.known && !current.known);
}

function compareRows(left, right) {
    if (left.active !== right.active)
        return left.active ? -1 : 1;
    if (left.known !== right.known)
        return left.known ? -1 : 1;
    if (left.signal !== right.signal)
        return right.signal - left.signal;

    const byName = left.ssid.localeCompare(right.ssid);
    if (byName !== 0)
        return byName;
    return String(left.bssid || "").localeCompare(String(right.bssid || ""));
}

function rowsEquivalent(left, right) {
    return left === right || !!left && !!right
        && left.active === right.active
        && left.bssid === right.bssid
        && left.ssid === right.ssid
        && left.signal === right.signal
        && left.security === right.security
        && left.secure === right.secure
        && left.known === right.known
        && left.sourceNetwork === right.sourceNetwork
        && left.securityType === right.securityType
        && left.passwordRequired === right.passwordRequired
        && left.passwordConnectSupported === right.passwordConnectSupported
        && left.unsupportedSecurity === right.unsupportedSecurity;
}

function listsEquivalent(left, right) {
    if (left === right)
        return true;
    if (!left || !right || left.length !== right.length)
        return false;

    for (let index = 0; index < left.length; index += 1) {
        if (!rowsEquivalent(left[index], right[index]))
            return false;
    }
    return true;
}
