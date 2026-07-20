import QtQuick
import QtTest
import "../features/launcher/policies/LauncherSearchPolicy.js" as LauncherSearchPolicy

TestCase {
    name: "LauncherSearchPolicy"

    function entry(values) {
        const source = values || {};
        return {
            id: source.id || "",
            name: source.name || "",
            genericName: source.genericName || "",
            comment: source.comment || "",
            keywords: source.keywords || [],
            icon: source.icon || ""
        };
    }

    function record(values) {
        const source = values || {};
        return {
            entry: source.entry || {},
            sourceIndex: source.sourceIndex || 0,
            score: source.score || 0,
            textScore: source.textScore || 0,
            boost: source.boost || 0,
            usage: source.usage || 0,
            lastLaunchSerial: source.lastLaunchSerial || 0,
            sortKey: source.sortKey || "same"
        };
    }

    function fullSortPrefix(fixtures, limit) {
        return fixtures.slice().sort(LauncherSearchPolicy.compareRanked).slice(0, Math.max(0, limit));
    }

    function test_normalizationAndQueryParsing() {
        compare(LauncherSearchPolicy.normalizeText("Crème BRÛLÉE"), "creme brulee");
        compare(LauncherSearchPolicy.searchWords("  Foo-bar_baz! ").join("|"), "foo|bar|baz");
        compare(LauncherSearchPolicy.searchAcronym("Visual Studio Code"), "vsc");

        let parsed = LauncherSearchPolicy.parseQuery("  !Crème  ");
        verify(parsed.includeHidden);
        compare(parsed.text, "creme");

        parsed = LauncherSearchPolicy.parseQuery("!!btop");
        verify(parsed.includeHidden);
        compare(parsed.text, "!btop");

        parsed = LauncherSearchPolicy.parseQuery(" terminal ");
        verify(!parsed.includeHidden);
        compare(parsed.text, "terminal");
    }

    function test_exactScoring() {
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "alpha" }), 0), "alpha", ["alpha"]), 620);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ genericName: "alpha" }), 0), "alpha", ["alpha"]), 460);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ keywords: ["alpha"] }), 0), "alpha", ["alpha"]), 380);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ id: "alpha" }), 0), "alpha", ["alpha"]), 320);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ comment: "alpha" }), 0), "alpha", ["alpha"]), 240);

        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "alpha beta" }), 0), "alpha", ["alpha"]), 590);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "alpha beta" }), 0), "beta", ["beta"]), 560);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "Visual Studio Code" }), 0), "vsc", ["vsc"]), 550);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "firefox" }), 0), "frx", ["frx"]), 545);
        compare(LauncherSearchPolicy.scoreEntryText(LauncherSearchPolicy.buildEntryRecord(entry({ name: "alpha" }), 0), "zzz", ["zzz"]), -1);

        const multiToken = LauncherSearchPolicy.buildEntryRecord(entry({ name: "alpha beta" }), 0);
        compare(LauncherSearchPolicy.scoreEntryText(multiToken, "alpha beta", ["alpha", "beta"]), 1150);
        compare(LauncherSearchPolicy.scoreEntryText(multiToken, "alpha missing", ["alpha", "missing"]), -1);
        compare(LauncherSearchPolicy.scoreEntryText(multiToken, "", []), 0);
    }

    function test_curationMatchKeys() {
        const desktopEntry = entry({
            id: "Org.Example.App.desktop",
            name: "Example App",
            genericName: "Example Tool",
            comment: "Hidden comment",
            icon: "example-icon"
        });
        const cached = LauncherSearchPolicy.buildEntryRecord(desktopEntry, 7);

        compare(cached.key, "id:org.example.app.desktop");
        compare(cached.sourceIndex, 7);
        verify(cached.entry === desktopEntry);
        verify(LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup("org.example.app")));
        verify(LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup(["ID:ORG.EXAMPLE.APP.DESKTOP"])));
        verify(LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup(["Example App"])));
        verify(LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup(["Example Tool"])));
        verify(LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup(["example-icon"])));
        verify(!LauncherSearchPolicy.matchesCuration(cached, LauncherSearchPolicy.buildCurationLookup(["Hidden comment"])));

        const duplicate = LauncherSearchPolicy.buildEntryRecord(entry({ id: "org.example.app.desktop", name: "Replacement" }), 8);
        compare(duplicate.key, cached.key);
        const metadata = LauncherSearchPolicy.buildEntryRecord(entry({ name: "No ID", genericName: "Tool", comment: "Comment", icon: "icon" }), 9);
        compare(metadata.key, "meta:no id|tool|comment|icon");
        verify(LauncherSearchPolicy.matchesCuration(metadata, LauncherSearchPolicy.buildCurationLookup(metadata.key)));

        const mutableCuration = ["alpha"];
        let snapshot = LauncherSearchPolicy.snapshotCurationList(mutableCuration);
        verify(LauncherSearchPolicy.curationListMatchesSnapshot(mutableCuration, snapshot));
        mutableCuration.push("beta");
        verify(!LauncherSearchPolicy.curationListMatchesSnapshot(mutableCuration, snapshot));
        snapshot = LauncherSearchPolicy.snapshotCurationList(mutableCuration);
        mutableCuration[0] = "changed";
        verify(!LauncherSearchPolicy.curationListMatchesSnapshot(mutableCuration, snapshot));
        verify(LauncherSearchPolicy.curationListMatchesSnapshot("scalar", ["scalar"]));
        verify(LauncherSearchPolicy.curationListMatchesSnapshot(null, []));
    }

    function test_rankComparator() {
        verify(LauncherSearchPolicy.compareRanked(record({ score: 2 }), record({ score: 1 })) < 0);
        verify(LauncherSearchPolicy.compareRanked(record({ textScore: 2 }), record({ textScore: 1 })) < 0);
        verify(LauncherSearchPolicy.compareRanked(record({ boost: 2 }), record({ boost: 1 })) < 0);
        verify(LauncherSearchPolicy.compareRanked(record({ usage: 2 }), record({ usage: 1 })) < 0);
        verify(LauncherSearchPolicy.compareRanked(record({ lastLaunchSerial: 2 }), record({ lastLaunchSerial: 1 })) < 0);
        verify(LauncherSearchPolicy.compareRanked(record({ sortKey: "alpha" }), record({ sortKey: "beta" })) < 0);

        const firstTie = record({ entry: { id: 1 }, sourceIndex: 3 });
        const secondTie = record({ entry: { id: 2 }, sourceIndex: 4 });
        compare(LauncherSearchPolicy.compareRanked(firstTie, secondTie), 0);
        const ties = [firstTie, secondTie];
        ties.sort(LauncherSearchPolicy.compareRanked);
        verify(ties[0] === firstTie);
        verify(ties[1] === secondTie);
    }

    function test_fullSortPrefixOracle() {
        const scoreWinner = record({ entry: { id: "score" }, score: 101 });
        const textWinner = record({ entry: { id: "text" }, score: 100, textScore: 11 });
        const boostWinner = record({ entry: { id: "boost" }, score: 100, textScore: 10, boost: 9 });
        const usageWinner = record({ entry: { id: "usage" }, score: 100, textScore: 10, boost: 8, usage: 7 });
        const serialWinner = record({ entry: { id: "serial" }, score: 100, textScore: 10, boost: 8, usage: 6, lastLaunchSerial: 5 });
        const alphaFirst = record({ entry: { id: "alpha-first" }, score: 100, textScore: 10, boost: 8, usage: 6, lastLaunchSerial: 4, sortKey: "alpha-a" });
        const alphaSecond = record({ entry: { id: "alpha-second" }, score: 100, textScore: 10, boost: 8, usage: 6, lastLaunchSerial: 4, sortKey: "alpha-b" });
        const beta = record({ entry: { id: "beta" }, score: 100, textScore: 10, boost: 8, usage: 6, lastLaunchSerial: 4, sortKey: "beta" });
        const fixtures = [beta, alphaFirst, usageWinner, scoreWinner, alphaSecond, serialWinner, boostWinner, textWinner];
        const expected = [scoreWinner, textWinner, boostWinner, usageWinner, serialWinner, alphaFirst, alphaSecond, beta];

        const sorted = fullSortPrefix(fixtures, fixtures.length);
        compare(sorted.length, expected.length);
        for (let index = 0; index < expected.length; index += 1) {
            verify(sorted[index] === expected[index], `${index}: ${sorted[index].entry.id} !== ${expected[index].entry.id}`);
        }
        compare(fullSortPrefix(fixtures, -1).length, 0);
        compare(fullSortPrefix(fixtures, 0).length, 0);
        verify(fullSortPrefix(fixtures, 1)[0] === scoreWinner);
        compare(fullSortPrefix(fixtures, 3).length, 3);
        compare(fullSortPrefix(fixtures, 100).length, fixtures.length);

        let randomState = 17;
        const randomFixtures = [];
        for (let index = 0; index < 64; index += 1) {
            randomState = randomState * 48271 % 2147483647;
            randomFixtures.push(record({
                entry: { id: index },
                sourceIndex: index,
                score: randomState % 7,
                textScore: Math.floor(randomState / 7) % 5,
                boost: Math.floor(randomState / 35) % 3,
                usage: Math.floor(randomState / 105) % 4,
                lastLaunchSerial: Math.floor(randomState / 420) % 6,
                sortKey: `key-${randomState % 9}`
            }));
        }

        const randomSorted = fullSortPrefix(randomFixtures, randomFixtures.length);
        for (let index = 1; index < randomSorted.length; index += 1) {
            verify(LauncherSearchPolicy.compareRanked(randomSorted[index - 1], randomSorted[index]) <= 0);
        }
        const limits = [0, 1, 17, 64, 80];
        for (let index = 0; index < limits.length; index += 1) {
            const prefix = fullSortPrefix(randomFixtures, limits[index]);
            compare(prefix.length, Math.min(randomFixtures.length, limits[index]));
            for (let itemIndex = 0; itemIndex < prefix.length; itemIndex += 1) {
                verify(prefix[itemIndex] === randomSorted[itemIndex]);
            }
        }

        const firstEntry = {};
        const secondEntry = {};
        verify(LauncherSearchPolicy.sameEntryList([firstEntry, secondEntry], [firstEntry, secondEntry]));
        verify(!LauncherSearchPolicy.sameEntryList([firstEntry, secondEntry], [secondEntry, firstEntry]));
        verify(!LauncherSearchPolicy.sameEntryList([firstEntry], [firstEntry, secondEntry]));
    }
}
