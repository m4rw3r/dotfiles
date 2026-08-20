pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.core.processes as CoreProcesses
import qs.features.controlcenter as ControlCenterFeature
import qs.features.notifications as NotificationsFeature
import qs.features.volume as VolumeFeature
import qs.features.windowosd as WindowOsdFeature

ShellRoot {
  id: root

  readonly property var specifications: [
    {
      source: Quickshell.shellPath("tests/integration/case_tracked_process.qml"),
      properties: { subjectComponent: trackedProcessSubject },
      testCount: 3
    },
    {
      source: Quickshell.shellPath("tests/integration/case_tracked_command.qml"),
      properties: { subjectComponent: trackedCommandSubject },
      testCount: 6
    },
    {
      source: Quickshell.shellPath("tests/integration/case_volume_overlay.qml"),
      properties: { subjectComponent: volumeOverlaySubject },
      testCount: 2
    },
    {
      source: Quickshell.shellPath("tests/integration/case_window_overlay_controller.qml"),
      properties: { subjectComponent: windowOverlayControllerSubject },
      testCount: 5
    },
    {
      source: Quickshell.shellPath("tests/integration/case_window_overlay.qml"),
      properties: { subjectComponent: windowOverlaySubject },
      testCount: 2
    },
    {
      source: Quickshell.shellPath("tests/integration/case_niri_overview_controller.qml"),
      properties: {
        subjectComponent: niriOverviewControllerSubject,
        socketHarness: niriSocketHarness
      },
      testCount: 9
    },
    {
      source: Quickshell.shellPath("tests/integration/case_control_center_presentation.qml"),
      properties: { subjectComponent: controlCenterPresentationSubject },
      testCount: 2
    },
    {
      source: Quickshell.shellPath("tests/integration/case_notification_activation_controller.qml"),
      properties: { subjectComponent: notificationActivationControllerSubject },
      testCount: 3
    },
    {
      source: Quickshell.shellPath("tests/integration/case_notification_repository.qml"),
      properties: { subjectComponent: notificationRepositorySubject },
      testCount: 8
    },
    {
      source: Quickshell.shellPath("tests/integration/case_notification_history_popover.qml"),
      properties: {},
      testCount: 1
    },
    { source: Quickshell.shellPath("tests/integration/case_theme_enums.qml"), properties: {}, testCount: 5 }
  ]
  readonly property int expectedTestCount: 46
  property int completedCaseCount: 0
  property int observedPassCount: 0
  property int observedFailCount: 0
  property int observedSkipCount: 0
  property bool reported: false

  function fail(message: string): void {
    if (reported)
      return;
    reported = true;
    console.error(`QS_INTEGRATION_RESULT: FAIL ${message}`);
    Qt.quit();
  }

  function report(): void {
    if (reported)
      return;

    const observedTestCount = observedPassCount + observedFailCount + observedSkipCount - specifications.length;
    const passed = completedCaseCount === specifications.length
      && observedTestCount === expectedTestCount
      && observedFailCount === 0
      && observedSkipCount === 0;
    reported = true;
    const status = passed ? "PASS" : "FAIL";
    console.warn(`QS_INTEGRATION_RESULT: ${status} tests=${observedTestCount} failures=${observedFailCount} skips=${observedSkipCount}`);
    Qt.quit();
  }

  function attachDiagnostics(testCase: var): void {
    const results = testCase.qtest_results;
    let previousFunction = "";
    let previousFailCount = 0;
    let previousSkipCount = 0;
    results.functionNameChanged.connect(function () {
      if (results.failCount > previousFailCount)
        console.error(`QS_INTEGRATION_CASE: FAIL ${testCase.name}::${previousFunction}`);
      if (results.skipCount > previousSkipCount)
        console.error(`QS_INTEGRATION_CASE: SKIP ${testCase.name}::${previousFunction}`);
      previousFailCount = results.failCount;
      previousSkipCount = results.skipCount;
      previousFunction = results.functionName;
    });
  }

  function loadTest(specification: var): void {
    const component = Qt.createComponent(specification.source, Component.PreferSynchronous);
    if (component.status !== Component.Ready) {
      fail(`unable to load ${specification.source}: ${component.errorString()}`);
      return;
    }

    const testCase = component.createObject(testHost, specification.properties);
    if (!testCase) {
      fail(`unable to create ${specification.source}: ${component.errorString()}`);
      return;
    }

    attachDiagnostics(testCase);
    testCase.completedChanged.connect(function () {
      if (!testCase.completed)
        return;

      const results = testCase.qtest_results;
      root.observedPassCount += Number(results.passCount);
      root.observedFailCount += Number(results.failCount) + (results.failed ? 1 : 0);
      root.observedSkipCount += Number(results.skipCount) + (results.skipped ? 1 : 0);
      root.completedCaseCount += 1;
      if (root.completedCaseCount === root.specifications.length)
        root.report();
    });
  }

  Component {
    id: trackedProcessSubject
    CoreProcesses.TrackedProcess {}
  }

  Component {
    id: trackedCommandSubject
    CoreProcesses.TrackedCommand {}
  }

  Component {
    id: volumeOverlaySubject
    VolumeFeature.VolumeOverlayContent {}
  }

  Component {
    id: windowOverlayControllerSubject
    WindowOsdFeature.WindowOverlayController {}
  }

  Component {
    id: windowOverlaySubject
    WindowOsdFeature.WindowOverlayContent {}
  }

  Component {
    id: niriOverviewControllerSubject
    WindowOsdFeature.NiriOverviewController {
      socketEnabled: false
    }
  }

  QtObject {
    id: niriSocketHarness

    readonly property string path: `/tmp/quickshell-niri-overview-test-${Quickshell.processId}.sock`
    property var client: null
    property string request: ""
    property int requestCount: 0

    function start(): void {
      niriSocketServer.active = true;
    }

    function stop(): void {
      niriSocketServer.active = false;
      client = null;
    }

    function reset(): void {
      stop();
      request = "";
      requestCount = 0;
    }

    function sendLine(line: string): bool {
      const socket = client;
      if (!socket || !socket.connected)
        return false;
      socket.write(`${line}\n`);
      socket.flush();
      return true;
    }
  }

  SocketServer {
    id: niriSocketServer

    path: niriSocketHarness.path
    handler: Socket {
      id: clientSocket

      parser: SplitParser {
        onRead: data => {
          niriSocketHarness.request = String(data).trim();
          niriSocketHarness.requestCount += 1;
        }
      }
      onConnectionStateChanged: {
        if (connected)
          niriSocketHarness.client = clientSocket;
        else if (niriSocketHarness.client === clientSocket)
          niriSocketHarness.client = null;
      }
    }
  }

  Component {
    id: controlCenterPresentationSubject
    ControlCenterFeature.ControlCenterPresentation {}
  }

  Component {
    id: notificationRepositorySubject

    NotificationsFeature.NotificationRepository {
      notificationServerEnabled: false
    }
  }

  Component {
    id: notificationActivationControllerSubject

    NotificationsFeature.NotificationActivationController {
      repository: NotificationsFeature.NotificationRepository {
        notificationServerEnabled: false
      }
    }
  }

  Component.onCompleted: {
    let declaredTestCount = 0;
    for (let index = 0; index < specifications.length; index += 1)
      declaredTestCount += Number(specifications[index].testCount);
    if (declaredTestCount !== expectedTestCount) {
      fail(`declared test count ${declaredTestCount} != ${expectedTestCount}`);
      return;
    }

    for (let index = 0; index < specifications.length; index += 1)
      loadTest(specifications[index]);
  }

  Window {
    visible: false
    width: 1
    height: 1

    Item {
      id: testHost
      anchors.fill: parent
    }
  }

  Timer {
    interval: 20000
    running: true
    onTriggered: root.fail(`timeout after ${root.completedCaseCount}/${root.specifications.length} cases`)
  }
}
