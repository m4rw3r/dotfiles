.pragma library

function branchKind(group) {
    return group && group.entryCount === 1 ? "single" : "group";
}

function hasPrimaryAction(actions) {
    const source = Array.isArray(actions) ? actions : [];
    for (let index = 0; index < source.length; index += 1) {
        if (source[index] && source[index].primary)
            return true;
    }
    return false;
}

function secondaryActions(actions) {
    const source = Array.isArray(actions) ? actions : [];
    const result = [];
    for (let index = 0; index < source.length; index += 1) {
        const action = source[index];
        if (action && !action.primary)
            result.push(action);
    }
    return result;
}

function groupPayloadsEqual(left, right) {
    if (left === right)
        return true;
    if (!left || !right || typeof left !== "object" || typeof right !== "object")
        return false;

    const leftKeys = Object.keys(left);
    const rightKeys = Object.keys(right);
    if (leftKeys.length !== rightKeys.length)
        return false;

    for (let index = 0; index < leftKeys.length; index += 1) {
        const key = leftKeys[index];
        if (!Object.prototype.hasOwnProperty.call(right, key))
            return false;
        if (key !== "entries") {
            if (left[key] !== right[key])
                return false;
            continue;
        }

        const leftEntries = left.entries;
        const rightEntries = right.entries;
        if (!Array.isArray(leftEntries) || !Array.isArray(rightEntries)
                || leftEntries.length !== rightEntries.length)
            return false;
        for (let entryIndex = 0; entryIndex < leftEntries.length; entryIndex += 1) {
            if (leftEntries[entryIndex] !== rightEntries[entryIndex])
                return false;
        }
    }

    return true;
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
