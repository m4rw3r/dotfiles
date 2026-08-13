import QtQuick
import QtTest
import "../features/controlcenter/policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy

TestCase {
    name: "NotificationHistoryPolicy"

    function test_branchKind_data() {
        return [
            { tag: "null", group: null, expected: "group" },
            { tag: "single", group: { entryCount: 1 }, expected: "single" },
            { tag: "multiple", group: { entryCount: 2 }, expected: "group" }
        ];
    }

    function test_branchKind(data) {
        compare(NotificationHistoryPolicy.branchKind(data.group), data.expected);
    }

    function test_primaryAndSecondaryActions() {
        const primary = { index: 0, primary: true, text: "Open" };
        const firstSecondary = { index: 1, primary: false, text: "Archive" };
        const secondSecondary = { index: 2, primary: false, text: "Mute" };
        const actions = [firstSecondary, primary, secondSecondary];

        verify(NotificationHistoryPolicy.hasPrimaryAction(actions));
        compare(NotificationHistoryPolicy.secondaryActions(actions), [firstSecondary, secondSecondary]);
        verify(!NotificationHistoryPolicy.hasPrimaryAction([firstSecondary]));
        compare(NotificationHistoryPolicy.secondaryActions(null), []);
        compare(actions, [firstSecondary, primary, secondSecondary]);
    }

    function test_groupPayloadsEqual() {
        const firstEntry = { uid: 1 };
        const secondEntry = { uid: 2 };
        const original = {
            key: "app:test",
            label: "Test",
            latestEntry: firstEntry,
            entries: [firstEntry, secondEntry],
            entryCount: 2,
            unreadCount: 1,
            criticalUnreadCount: 0
        };
        const equivalent = Object.assign({}, original, { entries: [firstEntry, secondEntry] });

        verify(NotificationHistoryPolicy.groupPayloadsEqual(original, original));
        verify(NotificationHistoryPolicy.groupPayloadsEqual(original, equivalent));
        verify(!NotificationHistoryPolicy.groupPayloadsEqual(original, Object.assign({}, equivalent, {
            entries: [firstEntry, { uid: 2 }]
        })));
        verify(!NotificationHistoryPolicy.groupPayloadsEqual(original, Object.assign({}, equivalent, {
            entries: [secondEntry, firstEntry]
        })));
        verify(!NotificationHistoryPolicy.groupPayloadsEqual(original, Object.assign({}, equivalent, {
            label: "Changed"
        })));
        verify(!NotificationHistoryPolicy.groupPayloadsEqual(original, Object.assign({}, equivalent, {
            futureField: true
        })));
        verify(!NotificationHistoryPolicy.groupPayloadsEqual(original, null));
        compare(original.entries.length, 2);
        verify(original.entries[0] === firstEntry);
        verify(equivalent.entries[1] === secondEntry);
    }

    function test_pruneBooleanState() {
        const state = { retained: true, removed: false, "42": false, invalid: "true" };
        const validKeys = { retained: true, "42": true, invalid: true };
        const stateSnapshot = JSON.stringify(state);
        const validKeysSnapshot = JSON.stringify(validKeys);

        const result = NotificationHistoryPolicy.pruneBooleanState(state, validKeys);

        compare(Object.keys(result).length, 2);
        compare(result.retained, true);
        compare(result["42"], false);
        verify(!Object.prototype.hasOwnProperty.call(result, "removed"));
        verify(!Object.prototype.hasOwnProperty.call(result, "invalid"));
        compare(JSON.stringify(state), stateSnapshot);
        compare(JSON.stringify(validKeys), validKeysSnapshot);
        verify(result !== state);
    }

    function test_booleanMapsEqual() {
        const first = { alpha: true, "7": false };
        const reordered = { "7": false, alpha: true };

        verify(NotificationHistoryPolicy.booleanMapsEqual(first, reordered));
        verify(!NotificationHistoryPolicy.booleanMapsEqual(first, { alpha: false, "7": false }));
        verify(!NotificationHistoryPolicy.booleanMapsEqual(first, { alpha: true }));
        verify(!NotificationHistoryPolicy.booleanMapsEqual({ alpha: "true" }, { alpha: "true" }));
        verify(NotificationHistoryPolicy.booleanMapsEqual(null, {}));
    }
}
