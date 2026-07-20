import QtQuick
import QtTest
import "../features/notifications/policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy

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
