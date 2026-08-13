import QtQuick
import QtTest

TestCase {
  id: testCase
  name: "TrackedCommand"

  property var command: null
  property var started: []
  property var completionResults: []
  property var failed: []
  property var superseded: []
  property var pendingStates: []
  property int replacementGeneration: -1
  property bool replacementCallReturned: true
  property int prematureReplacementStartCount: 0
  required property Component subjectComponent

  function init() {
    started = [];
    completionResults = [];
    failed = [];
    superseded = [];
    pendingStates = [];
    replacementGeneration = -1;
    replacementCallReturned = true;
    prematureReplacementStartCount = 0;

    command = subjectComponent.createObject(testCase);
    verify(command !== null, subjectComponent.errorString());
    command.started.connect(generation => {
      testCase.started.push(generation);
      if (generation === testCase.replacementGeneration && !testCase.replacementCallReturned)
        testCase.prematureReplacementStartCount += 1;
    });
    command.completed.connect((generation, exitCode, exitStatus, stdoutText, stderrText) => {
      testCase.completionResults.push({ generation, exitCode, stdoutText, stderrText });
    });
    command.startFailed.connect(generation => testCase.failed.push(generation));
    command.superseded.connect(generation => testCase.superseded.push(generation));
    command.pendingChanged.connect(() => testCase.pendingStates.push(command.pending));
  }

  function cleanup() {
    if (!command)
      return;
    tryVerify(() => !command.pending, 3000);
    command.destroy();
    command = null;
  }

  function test_outputMatchesGeneration() {
    const generation = command.execute(["/bin/sh", "-c", "printf stdout; printf stderr >&2"]);
    tryVerify(() => completionResults.length === 1, 3000);
    compare(completionResults[0].generation, generation);
    compare(completionResults[0].exitCode, 0);
    compare(completionResults[0].stdoutText, "stdout");
    compare(completionResults[0].stderrText, "stderr");
    compare(failed, []);
    compare(superseded, []);
  }

  function test_sameTurnReplacementRunsLatest() {
    const first = command.execute(["/bin/sh", "-c", "printf first"]);
    const second = command.execute(["/bin/sh", "-c", "printf second"]);
    compare(superseded, [first]);
    tryVerify(() => completionResults.length === 1, 3000);
    compare(completionResults[0].generation, second);
    compare(completionResults[0].stdoutText, "second");
    compare(started, [second]);
  }

  function test_runningReplacementKeepsPending() {
    const first = command.execute(["/bin/sh", "-c", "sleep 1; printf stale"]);
    tryVerify(() => started.length === 1, 3000);
    compare(started[0], first);
    const replacementStateStart = pendingStates.length;
    replacementGeneration = first + 1;
    replacementCallReturned = false;
    const second = command.execute(["/bin/sh", "-c", "printf latest"]);
    replacementCallReturned = true;
    compare(second, replacementGeneration);
    verify(command.pending);
    tryVerify(() => superseded.length === 1, 3000);
    compare(superseded, [first]);
    tryVerify(() => completionResults.length === 1, 3000);
    compare(completionResults[0].generation, second);
    compare(completionResults[0].stdoutText, "latest");
    compare(prematureReplacementStartCount, 0);
    compare(pendingStates.slice(replacementStateStart), [false]);
  }

  function test_invalidCommandFailsOnce() {
    const generation = command.execute([]);
    verify(command.pending);
    tryVerify(() => failed.length === 1, 3000);
    wait(1);
    compare(failed, [generation]);
    compare(completionResults, []);
    compare(superseded, []);
    verify(!command.pending);
  }

  function test_guardRejectsBeforeProcessStart() {
    const generation = command.executeGuarded(["/bin/sh", "-c", "printf should-not-run"], () => false);
    verify(command.pending);
    tryVerify(() => failed.length === 1, 3000);
    compare(failed, [generation]);
    compare(started, []);
    compare(completionResults, []);
    verify(!command.pending);
  }

  function test_throwingGuardFailsWithoutWedging() {
    const generation = command.executeGuarded(["/bin/sh", "-c", "printf should-not-run"], () => {
      throw new Error("guard failure");
    });
    tryVerify(() => failed.length === 1, 3000);
    compare(failed, [generation]);
    compare(started, []);
    verify(!command.pending);

    const replacement = command.execute(["/bin/sh", "-c", "printf recovered"]);
    tryVerify(() => completionResults.length === 1, 3000);
    compare(completionResults[0].generation, replacement);
    compare(completionResults[0].stdoutText, "recovered");
  }
}
