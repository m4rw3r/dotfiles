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
  property bool monitorPending: false
  property int prematurePendingFalseCount: 0

  function init() {
    started = [];
    completionResults = [];
    failed = [];
    superseded = [];
    monitorPending = false;
    prematurePendingFalseCount = 0;

    const component = Qt.createComponent(Qt.resolvedUrl("../core/processes/TrackedCommand.qml"), Component.PreferSynchronous);
    if (component.status !== Component.Ready) {
      skip(`Quickshell QML plugins are unavailable to qmltestrunner: ${component.errorString()}`);
      return;
    }

    command = component.createObject(testCase);
    verify(command !== null, component.errorString());
    command.started.connect(generation => testCase.started.push(generation));
    command.completed.connect((generation, exitCode, exitStatus, stdoutText, stderrText) => {
      testCase.completionResults.push({ generation, exitCode, stdoutText, stderrText });
    });
    command.startFailed.connect(generation => testCase.failed.push(generation));
    command.superseded.connect(generation => testCase.superseded.push(generation));
    command.pendingChanged.connect(function () {
      if (testCase.monitorPending && !command.pending)
        testCase.prematurePendingFalseCount += 1;
    });
  }

  function cleanup() {
    if (!command)
      return;
    tryVerify(() => !command.pending, 3000);
    monitorPending = false;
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
    monitorPending = true;
    const second = command.execute(["/bin/sh", "-c", "printf latest"]);
    verify(command.pending);
    tryVerify(() => superseded.length === 1, 3000);
    compare(superseded, [first]);
    verify(command.pending);
    tryVerify(() => completionResults.length === 1, 3000);
    monitorPending = false;
    compare(completionResults[0].generation, second);
    compare(completionResults[0].stdoutText, "latest");
    compare(prematurePendingFalseCount, 0);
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
}
