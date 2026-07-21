.pragma library

function branchKind(group) {
    return group && group.entryCount === 1 ? "single" : "group";
}

function pruneBooleanState(state, validKeys) {
    const source = state || {};
    const allowed = validKeys || {};
    const result = {};
    const keys = Object.keys(source);

    for (let index = 0; index < keys.length; index += 1) {
        const key = keys[index];
        if (Object.prototype.hasOwnProperty.call(allowed, key) && typeof source[key] === "boolean")
            result[key] = source[key];
    }

    return result;
}

function booleanMapsEqual(left, right) {
    const leftMap = left || {};
    const rightMap = right || {};
    const leftKeys = Object.keys(leftMap);
    const rightKeys = Object.keys(rightMap);

    if (leftKeys.length !== rightKeys.length)
        return false;

    for (let index = 0; index < leftKeys.length; index += 1) {
        const key = leftKeys[index];
        if (typeof leftMap[key] !== "boolean"
            || !Object.prototype.hasOwnProperty.call(rightMap, key)
            || rightMap[key] !== leftMap[key])
            return false;
    }

    return true;
}
