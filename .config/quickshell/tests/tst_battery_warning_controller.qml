import QtQuick
import QtTest
import "../features/battery" as BatteryFeature

TestCase {
  id: testCase
  name: "BatteryWarningController"

  property var controller: null

  Component {
    id: controllerComponent
    BatteryFeature.BatteryWarningController {}
  }

  SignalSpy {
    id: warnings
    target: testCase.controller
    signalName: "warningRequested"
  }

  SignalSpy {
    id: clears
    target: testCase.controller
    signalName: "clearRequested"
  }

  function init() {
    controller = controllerComponent.createObject(testCase);
    verify(controller !== null, controllerComponent.errorString());
    warnings.clear();
    clears.clear();
  }

  function cleanup() {
    controller.destroy();
    controller = null;
  }

  function setBattery(charge, onBattery = true, available = true) {
    controller.charge = charge;
    controller.onBattery = onBattery;
    controller.available = available;
    wait(1);
  }

  function test_healthyBatteryIsQuiet() {
    setBattery(0.80);
    compare(warnings.count, 0);
  }

  function test_lowBoundary() {
    setBattery(0.20);
    compare(warnings.count, 1);
    compare(Array.from(warnings.signalArguments[0]), [BatteryFeature.BatteryWarningController.Level.Low, 20]);
  }

  function test_criticalBoundarySkipsLowWarning() {
    setBattery(0.10);
    compare(warnings.count, 1);
    compare(Array.from(warnings.signalArguments[0]), [BatteryFeature.BatteryWarningController.Level.Critical, 10]);
  }

  function test_escalatesOncePerLevel() {
    setBattery(0.20);
    setBattery(0.19);
    setBattery(0.10);
    setBattery(0.09);
    compare(warnings.count, 2);
    compare(Array.from(warnings.signalArguments[1]), [BatteryFeature.BatteryWarningController.Level.Critical, 10]);
  }

  function test_thresholdJitterDoesNotRepeatWarnings() {
    setBattery(0.201);
    compare(warnings.count, 0);
    setBattery(0.199);
    setBattery(0.201);
    setBattery(0.199);
    compare(warnings.count, 1);
    setBattery(0.099);
    setBattery(0.101);
    setBattery(0.099);
    compare(warnings.count, 2);
  }

  function test_externalPowerClearsAndRearms() {
    setBattery(0.15);
    setBattery(0.15, false);
    compare(clears.count, 1);
    setBattery(0.15);
    compare(warnings.count, 2);
  }

  function test_chargingLowBatteryIsQuiet() {
    setBattery(0.05, false);
    compare(warnings.count, 0);
    compare(clears.count, 1);
  }

  function test_uninitializedZeroIsNotEmptyBattery() {
    setBattery(0, true, false);
    compare(warnings.count, 0);
    setBattery(0.80);
    compare(warnings.count, 0);
  }

  function test_startupBelowThreshold() {
    controller.destroy();
    controller = controllerComponent.createObject(testCase, {
      available: true,
      onBattery: true,
      charge: 0.08
    });
    verify(controller !== null, controllerComponent.errorString());
    tryCompare(warnings, "count", 1);
    compare(Array.from(warnings.signalArguments[0]), [BatteryFeature.BatteryWarningController.Level.Critical, 8]);
  }

  function test_missedThresholdAfterResume() {
    setBattery(0.50);
    setBattery(0.06);
    compare(warnings.count, 1);
    compare(Array.from(warnings.signalArguments[0]), [BatteryFeature.BatteryWarningController.Level.Critical, 6]);
  }

  function test_temporaryUnavailableSourceDoesNotRearm() {
    setBattery(0.15);
    setBattery(0, false, false);
    compare(clears.count, 0);
    setBattery(0.15);
    compare(warnings.count, 1);
    setBattery(0.09);
    compare(warnings.count, 2);
  }

  function test_invalidCharge_data() {
    return [
      { tag: "negative", charge: -0.01 },
      { tag: "overfull", charge: 1.01 },
      { tag: "nan", charge: NaN },
      { tag: "infinite", charge: Infinity }
    ];
  }

  function test_invalidCharge(data) {
    setBattery(data.charge);
    compare(warnings.count, 0);
    setBattery(0.15);
    compare(warnings.count, 1);
  }

  function test_coalescesSourceUpdates() {
    controller.available = true;
    controller.onBattery = true;
    controller.charge = 0;
    controller.charge = 0.80;
    wait(1);
    compare(warnings.count, 0);
  }
}
