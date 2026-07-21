import QtQuick
import QtTest

TestCase {
    id: testCase
    name: "TrackedProcess"

    property var startedGenerations: []
    property var exitedGenerations: []
    property var failedGenerations: []
    property var supersededGenerations: []
    property bool monitorPending: false
    property int prematurePendingFalseCount: 0
    property int replacementGeneration: -1
    property bool replacementCallReturned: true
    property int prematureReplacementStartCount: 0
    required property Component subjectComponent
    property var process: null

    function init() {
        startedGenerations = [];
        exitedGenerations = [];
        failedGenerations = [];
        supersededGenerations = [];
        monitorPending = false;
        prematurePendingFalseCount = 0;
        replacementGeneration = -1;
        replacementCallReturned = true;
        prematureReplacementStartCount = 0;

        process = subjectComponent.createObject(testCase);
        verify(process !== null, subjectComponent.errorString());
        process.started.connect(generation => {
            testCase.startedGenerations.push(generation);
            if (generation === testCase.replacementGeneration) {
                if (!testCase.replacementCallReturned)
                    testCase.prematureReplacementStartCount += 1;
                testCase.monitorPending = false;
            }
        });
        process.exited.connect((generation, exitCode) => testCase.exitedGenerations.push({ generation, exitCode }));
        process.startFailed.connect(generation => testCase.failedGenerations.push(generation));
        process.superseded.connect(generation => testCase.supersededGenerations.push(generation));
        process.pendingChanged.connect(function () {
            if (testCase.monitorPending && !process.pending)
                testCase.prematurePendingFalseCount += 1;
        });
        verify(!process.pending);
    }

    function cleanup() {
        if (!process)
            return;
        tryVerify(() => !process.pending, 3000);
        monitorPending = false;
        process.destroy();
        process = null;
    }

    function test_sameTurnReplacementRunsOnlyLatest() {
        const firstGeneration = process.exec(["/usr/bin/sleep", "0.2"]);
        verify(process.pending);
        const secondGeneration = process.exec(["/usr/bin/sleep", "0.02"]);
        verify(process.pending);

        compare(supersededGenerations, [firstGeneration]);
        compare(startedGenerations, []);
        tryVerify(() => exitedGenerations.length === 1, 3000);

        compare(startedGenerations, [secondGeneration]);
        compare(exitedGenerations[0].generation, secondGeneration);
        compare(exitedGenerations[0].exitCode, 0);
        compare(failedGenerations, []);
        verify(!process.pending);
    }

    function test_sameTurnFailedStartCompletesOnce() {
        const firstGeneration = process.exec(["/usr/bin/sleep", "0.2"]);
        verify(process.pending);
        const secondGeneration = process.exec(["/definitely/not/a/real/executable"]);
        verify(process.pending);

        compare(supersededGenerations, [firstGeneration]);
        tryVerify(() => failedGenerations.length === 1, 3000);
        wait(1);
        wait(1);

        compare(startedGenerations, []);
        compare(exitedGenerations, []);
        compare(failedGenerations, [secondGeneration]);
        compare(supersededGenerations, [firstGeneration]);
        verify(!process.pending);
    }

    function test_runningChildSettlesBeforeReplacement() {
        const firstGeneration = process.exec(["/usr/bin/sleep", "1"]);
        tryVerify(() => startedGenerations.length === 1, 3000);
        compare(startedGenerations, [firstGeneration]);

        monitorPending = true;
        replacementGeneration = firstGeneration + 1;
        replacementCallReturned = false;
        const returnedGeneration = process.exec(["/usr/bin/sleep", "0.02"]);
        replacementCallReturned = true;
        compare(returnedGeneration, replacementGeneration);
        verify(process.pending);

        tryVerify(() => supersededGenerations.length === 1, 3000);
        compare(supersededGenerations, [firstGeneration]);
        tryVerify(() => startedGenerations.length === 2, 3000);
        compare(startedGenerations[1], replacementGeneration);
        compare(prematureReplacementStartCount, 0);
        compare(prematurePendingFalseCount, 0);

        tryVerify(() => exitedGenerations.length === 1, 3000);
        compare(exitedGenerations[0].generation, replacementGeneration);
        compare(exitedGenerations[0].exitCode, 0);
        compare(failedGenerations, []);
        verify(!process.pending);
    }
}
