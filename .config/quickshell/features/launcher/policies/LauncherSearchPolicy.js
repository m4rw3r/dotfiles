.pragma library

function normalizeText(value) {
    const text = String(value || "").toLowerCase();
    if (!text.normalize)
        return text;

    try {
        return text.normalize("NFKD").replace(/[\u0300-\u036f]/g, "");
    } catch (error) {
        return text;
    }
}

function searchWords(value) {
    const parts = normalizeText(value).split(/[^a-z0-9]+/);
    const words = [];
    for (let index = 0; index < parts.length; index += 1) {
        if (parts[index] !== "")
            words.push(parts[index]);
    }
    return words;
}

function searchAcronym(value) {
    const words = searchWords(value);
    let acronym = "";
    for (let index = 0; index < words.length; index += 1) {
        acronym += words[index].charAt(0);
    }
    return acronym;
}

function parseQuery(rawQuery) {
    const normalizedQuery = normalizeText(rawQuery).trim();
    if (normalizedQuery.startsWith("!")) {
        return {
            includeHidden: true,
            text: normalizedQuery.substring(1).trim()
        };
    }

    return {
        includeHidden: false,
        text: normalizedQuery
    };
}

function keywordsText(entry) {
    if (!entry.keywords)
        return "";
    if (entry.keywords.join)
        return entry.keywords.join(" ");
    return String(entry.keywords);
}

function addMatchKey(keys, value) {
    const key = normalizeText(value).trim();
    if (key !== "" && keys.indexOf(key) === -1)
        keys.push(key);
}

function addDesktopIdMatchKeys(keys, value) {
    const id = normalizeText(value).trim();
    if (id === "")
        return;

    addMatchKey(keys, id);
    addMatchKey(keys, `id:${id}`);
    if (id.endsWith(".desktop")) {
        const withoutSuffix = id.substring(0, id.length - 8);
        addMatchKey(keys, withoutSuffix);
        addMatchKey(keys, `id:${withoutSuffix}`);
    } else {
        addMatchKey(keys, `${id}.desktop`);
        addMatchKey(keys, `id:${id}.desktop`);
    }
}

function buildEntryRecord(entry, sourceIndex) {
    const normalizedName = normalizeText(entry.name).trim();
    const normalizedId = normalizeText(entry.id).trim();
    const normalizedGenericName = normalizeText(entry.genericName).trim();
    const normalizedComment = normalizeText(entry.comment).trim();
    const normalizedKeywords = normalizeText(keywordsText(entry)).trim();
    const normalizedIcon = normalizeText(entry.icon).trim();
    const key = normalizedId !== ""
        ? `id:${normalizedId}`
        : `meta:${normalizedName}|${normalizedGenericName}|${normalizedComment}|${normalizedIcon}`;
    const matchKeys = [];

    addDesktopIdMatchKeys(matchKeys, normalizedId);
    addMatchKey(matchKeys, key);
    addMatchKey(matchKeys, normalizedName);
    addMatchKey(matchKeys, normalizedGenericName);
    addMatchKey(matchKeys, normalizedIcon);

    return {
        entry,
        sourceIndex,
        key,
        matchKeys,
        normalizedName,
        normalizedId,
        normalizedGenericName,
        normalizedComment,
        normalizedKeywords,
        normalizedIcon,
        fields: [
            { text: normalizedName, acronym: searchAcronym(normalizedName), baseScore: 500 },
            { text: normalizedGenericName, acronym: searchAcronym(normalizedGenericName), baseScore: 340 },
            { text: normalizedKeywords, acronym: searchAcronym(normalizedKeywords), baseScore: 260 },
            { text: normalizedId, acronym: searchAcronym(normalizedId), baseScore: 200 },
            { text: normalizedComment, acronym: searchAcronym(normalizedComment), baseScore: 120 }
        ],
        sortKey: normalizedName !== "" ? normalizedName : (normalizedId !== "" ? normalizedId : key),
        score: 0,
        textScore: 0,
        usage: 0,
        boost: 0,
        lastLaunchSerial: 0
    };
}

function buildCurationLookup(list) {
    const lookup = Object.create(null);
    if (!list)
        return lookup;

    const entries = Array.isArray(list) ? list : [list];
    for (let index = 0; index < entries.length; index += 1) {
        const key = normalizeText(entries[index]).trim();
        if (key !== "")
            lookup[key] = true;
    }
    return lookup;
}

function snapshotCurationList(list) {
    if (!list)
        return [];
    if (!Array.isArray(list))
        return [list];

    const snapshot = [];
    for (let index = 0; index < list.length; index += 1) {
        snapshot.push(list[index]);
    }
    return snapshot;
}

function curationListMatchesSnapshot(list, snapshot) {
    const expected = snapshot || [];
    if (!list)
        return expected.length === 0;
    if (!Array.isArray(list))
        return expected.length === 1 && expected[0] === list;
    if (list.length !== expected.length)
        return false;

    for (let index = 0; index < list.length; index += 1) {
        if (list[index] !== expected[index])
            return false;
    }
    return true;
}

function matchesCuration(record, lookup) {
    if (!record || !lookup)
        return false;

    for (let index = 0; index < record.matchKeys.length; index += 1) {
        if (lookup[record.matchKeys[index]] === true)
            return true;
    }
    return false;
}

function isAlphaNumeric(character) {
    if (!character || character.length === 0)
        return false;

    const code = character.charCodeAt(0);
    return (code >= 48 && code <= 57) || (code >= 97 && code <= 122);
}

function fuzzySubsequenceScore(candidateText, queryText) {
    if (queryText.length < 2 || candidateText === "" || queryText.length > candidateText.length)
        return -1;

    let position = 0;
    let firstMatch = -1;
    let previousMatch = -1;
    let consecutiveMatches = 0;
    let boundaryMatches = 0;
    let gapPenalty = 0;

    for (let index = 0; index < queryText.length; index += 1) {
        const found = candidateText.indexOf(queryText.charAt(index), position);
        if (found < 0)
            return -1;

        if (firstMatch < 0)
            firstMatch = found;
        if (found === previousMatch + 1)
            consecutiveMatches += 1;
        else if (previousMatch >= 0)
            gapPenalty += found - previousMatch - 1;
        if (found <= 0 || !isAlphaNumeric(candidateText.charAt(found - 1)))
            boundaryMatches += 1;

        previousMatch = found;
        position = found + 1;
    }

    const rawScore = 20 + queryText.length * 6 + consecutiveMatches * 9 + boundaryMatches * 9 - firstMatch * 3 - gapPenalty * 2;
    return Math.max(8, Math.min(45, rawScore));
}

function scoreField(field, queryText) {
    if (field.text === "" || queryText === "")
        return -1;
    if (field.text === queryText)
        return field.baseScore + 120;
    if (field.text.startsWith(queryText))
        return field.baseScore + 90;
    if (field.text.includes(queryText))
        return field.baseScore + 60;
    if (field.acronym !== "" && field.acronym.startsWith(queryText))
        return field.baseScore + 50;

    const fuzzyScore = fuzzySubsequenceScore(field.text, queryText);
    return fuzzyScore >= 0 ? field.baseScore + fuzzyScore : -1;
}

function scoreEntryToken(record, token) {
    let bestScore = -1;
    for (let index = 0; index < record.fields.length; index += 1) {
        const score = scoreField(record.fields[index], token);
        if (score > bestScore)
            bestScore = score;
    }
    return bestScore;
}

function scoreEntryText(record, normalizedQuery, queryWords) {
    const queryText = normalizedQuery || "";
    if (queryText === "")
        return 0;

    const words = queryWords || searchWords(queryText);
    if (words.length <= 1)
        return scoreEntryToken(record, queryText);

    let totalScore = 0;
    for (let index = 0; index < words.length; index += 1) {
        const tokenScore = scoreEntryToken(record, words[index]);
        if (tokenScore < 0)
            return -1;
        totalScore += tokenScore;
    }
    return totalScore;
}

function compareRanked(left, right) {
    if (right.score !== left.score)
        return right.score - left.score;
    if (right.textScore !== left.textScore)
        return right.textScore - left.textScore;
    if (right.boost !== left.boost)
        return right.boost - left.boost;
    if (right.usage !== left.usage)
        return right.usage - left.usage;
    if (right.lastLaunchSerial !== left.lastLaunchSerial)
        return right.lastLaunchSerial - left.lastLaunchSerial;
    return left.sortKey.localeCompare(right.sortKey);
}

function sameEntryList(left, right) {
    if (left === right)
        return true;
    if (!left || !right || left.length !== right.length)
        return false;

    for (let index = 0; index < left.length; index += 1) {
        if (left[index] !== right[index])
            return false;
    }
    return true;
}
