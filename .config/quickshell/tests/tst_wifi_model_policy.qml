import QtQuick
import QtTest
import "../features/controlcenter/services/WifiModelPolicy.js" as WifiModelPolicy

TestCase {
    name: "WifiModelPolicy"

    function row(sourceNetwork, overrides) {
        const values = overrides || {};
        return {
            active: values.active === undefined ? false : values.active,
            ssid: values.ssid === undefined ? "Network" : values.ssid,
            signal: values.signal === undefined ? 50 : values.signal,
            security: values.security === undefined ? "WPA2-PSK" : values.security,
            known: values.known === undefined ? false : values.known,
            sourceNetwork,
            securityType: values.securityType === undefined ? 3 : values.securityType,
            passwordRequired: values.passwordRequired === undefined ? true : values.passwordRequired
        };
    }

    function test_preferDisplayedCandidate() {
        const source = {};
        const current = { sourceNetwork: source, signal: 60, active: true, known: true };

        verify(WifiModelPolicy.preferDisplayedCandidate(current, null));
        verify(WifiModelPolicy.preferDisplayedCandidate({ sourceNetwork: {}, signal: 70, active: false, known: false }, current));
        verify(WifiModelPolicy.preferDisplayedCandidate({ sourceNetwork: {}, signal: 30, active: true, known: false }, { sourceNetwork: {}, signal: 90, active: false, known: false }));
        verify(WifiModelPolicy.preferDisplayedCandidate({ sourceNetwork: {}, signal: 30, active: false, known: true }, { sourceNetwork: {}, signal: 90, active: false, known: false }));
        verify(!WifiModelPolicy.preferDisplayedCandidate({ sourceNetwork: {}, signal: 50, active: false, known: false }, current));
    }

    function test_compareRows() {
        const activeKnownStrongAlpha = row({}, { active: true, known: true, signal: 80, ssid: "Alpha" });
        const activeKnownStrongBeta = row({}, { active: true, known: true, signal: 80, ssid: "Beta" });
        const activeKnownWeak = row({}, { active: true, known: true, signal: 20, ssid: "Alpha" });
        const activeUnknown = row({}, { active: true, known: false, signal: 100, ssid: "Alpha" });
        const inactiveKnown = row({}, { active: false, known: true, signal: 100, ssid: "Alpha" });
        const rows = [inactiveKnown, activeUnknown, activeKnownWeak, activeKnownStrongBeta, activeKnownStrongAlpha];

        rows.sort(WifiModelPolicy.compareRows);

        verify(rows[0] === activeKnownStrongAlpha);
        verify(rows[1] === activeKnownStrongBeta);
        verify(rows[2] === activeKnownWeak);
        verify(rows[3] === activeUnknown);
        verify(rows[4] === inactiveKnown);

        const firstTie = row({}, { active: true, known: true, signal: 80, ssid: "Tie" });
        const secondTie = row({}, { active: true, known: true, signal: 80, ssid: "Tie" });
        compare(WifiModelPolicy.compareRows(firstTie, secondTie), 0);
        const ties = [firstTie, secondTie];
        ties.sort(WifiModelPolicy.compareRows);
        verify(ties[0] === firstTie);
        verify(ties[1] === secondTie);
    }

    function test_rowsEquivalent() {
        const sourceNetwork = {};
        const original = row(sourceNetwork);
        const equivalent = row(sourceNetwork);
        verify(WifiModelPolicy.rowsEquivalent(original, equivalent));

        const roles = ["active", "ssid", "signal", "security", "known", "securityType", "passwordRequired"];
        for (let index = 0; index < roles.length; index += 1) {
            const changed = row(sourceNetwork);
            const role = roles[index];
            changed[role] = typeof changed[role] === "boolean" ? !changed[role] : `${changed[role]}-changed`;
            verify(!WifiModelPolicy.rowsEquivalent(original, changed), role);
        }

        verify(!WifiModelPolicy.rowsEquivalent(original, row({})));
        verify(!WifiModelPolicy.rowsEquivalent(original, null));
    }

    function test_listsEquivalent() {
        const firstSource = {};
        const secondSource = {};
        const first = row(firstSource, { ssid: "Alpha" });
        const second = row(secondSource, { ssid: "Beta" });

        verify(WifiModelPolicy.listsEquivalent([first, second], [row(firstSource, { ssid: "Alpha" }), row(secondSource, { ssid: "Beta" })]));
        verify(!WifiModelPolicy.listsEquivalent([first, second], [second, first]));
        verify(!WifiModelPolicy.listsEquivalent([first], [first, second]));
        verify(!WifiModelPolicy.listsEquivalent([first], [row(firstSource, { ssid: "Changed" })]));
    }
}
