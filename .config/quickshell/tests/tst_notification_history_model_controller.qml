pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../features/controlcenter/controllers" as Controllers

TestCase {
  id: testCase

  name: "NotificationHistoryModelController"
  when: windowShown
  width: 360
  height: 480

  function entry(uid, revision) {
    return {
      uid,
      revision: revision || 0
    };
  }

  function group(key, entries, values) {
    const sourceEntries = entries || [];
    return Object.assign({
      key,
      label: key.toUpperCase(),
      latestEntry: sourceEntries.length > 0 ? sourceEntries[0] : null,
      entries: sourceEntries,
      entryCount: sourceEntries.length,
      unreadCount: sourceEntries.length,
      criticalUnreadCount: 0
    }, values || {});
  }

  function equivalentGroup(source) {
    return Object.assign({}, source, { entries: source.entries.slice() });
  }

  function modelKeys() {
    const keys = [];
    for (let index = 0; index < subject.count; index += 1)
      keys.push(subject.keyAt(index));
    return keys;
  }

  function compareModelKeys(expected) {
    compare(modelKeys().join(","), expected.join(","));
  }

  function clearSpies() {
    rowsInsertedSpy.clear();
    rowsRemovedSpy.clear();
    rowsMovedSpy.clear();
    modelResetSpy.clear();
  }

  function settleView(expectedCount) {
    tryCompare(historyView, "count", expectedCount);
    historyView.forceLayout();
    wait(1);
  }

  function delegateForKey(key) {
    for (let index = 0; index < historyView.count; index += 1) {
      const delegate = historyView.itemAtIndex(index);
      if (delegate && delegate.objectName === key)
        return delegate;
    }
    return null;
  }

  function loadedItem(delegate) {
    const loader = delegate as Loader;
    return loader ? loader.item : null;
  }

  function init() {
    subject.clear();
    settleView(0);
    clearSpies();
  }

  function cleanup() {
    subject.clear();
    settleView(0);
    clearSpies();
  }

  function test_equivalentReconciliationIsNoOp() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    const c = group("c", [entry(3)]);

    verify(subject.reconcile([a, b, c]));
    settleView(3);
    const groupsByKey = subject.groupsByKey;
    const aDelegate = delegateForKey("a");
    const bDelegate = delegateForKey("b");
    const cDelegate = delegateForKey("c");
    const aItem = loadedItem(aDelegate);
    const bItem = loadedItem(bDelegate);
    const cItem = loadedItem(cDelegate);
    verify(aDelegate !== null && bDelegate !== null && cDelegate !== null);
    verify(aItem !== null && bItem !== null && cItem !== null);
    clearSpies();

    verify(!subject.reconcile([equivalentGroup(a), equivalentGroup(b), equivalentGroup(c)]));
    settleView(3);

    verify(subject.groupsByKey === groupsByKey);
    verify(subject.groupForKey("a") === a);
    verify(subject.groupForKey("b") === b);
    verify(subject.groupForKey("c") === c);
    verify(delegateForKey("a") === aDelegate);
    verify(delegateForKey("b") === bDelegate);
    verify(delegateForKey("c") === cDelegate);
    verify(loadedItem(aDelegate) === aItem);
    verify(loadedItem(bDelegate) === bItem);
    verify(loadedItem(cDelegate) === cItem);
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);
  }

  function test_changedPayloadUpdatesWithoutStructuralChange() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    subject.reconcile([a, b]);
    settleView(2);
    const aDelegate = delegateForKey("a");
    const bDelegate = delegateForKey("b");
    const bItem = loadedItem(bDelegate);
    clearSpies();

    const changedB = group("b", [entry(2, 1)]);
    verify(subject.reconcile([equivalentGroup(a), changedB]));
    settleView(2);

    verify(subject.groupForKey("a") === a);
    verify(subject.groupForKey("b") === changedB);
    verify(delegateForKey("a") === aDelegate);
    verify(delegateForKey("b") === bDelegate);
    verify(loadedItem(bDelegate) === bItem);
    compare(bItem.objectName, "1");
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);
  }

  function test_moveRetainsDelegatesAndPayloads() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    const c = group("c", [entry(3)]);
    subject.reconcile([a, b, c]);
    settleView(3);
    const delegates = {
      a: delegateForKey("a"),
      b: delegateForKey("b"),
      c: delegateForKey("c")
    };
    const loadedItems = {
      a: loadedItem(delegates.a),
      b: loadedItem(delegates.b),
      c: loadedItem(delegates.c)
    };
    clearSpies();

    verify(subject.reconcile([equivalentGroup(c), equivalentGroup(a), equivalentGroup(b)]));
    settleView(3);

    compareModelKeys(["c", "a", "b"]);
    verify(historyView.itemAtIndex(0) === delegates.c);
    verify(historyView.itemAtIndex(1) === delegates.a);
    verify(historyView.itemAtIndex(2) === delegates.b);
    verify(loadedItem(delegates.a) === loadedItems.a);
    verify(loadedItem(delegates.b) === loadedItems.b);
    verify(loadedItem(delegates.c) === loadedItems.c);
    verify(subject.groupForKey("a") === a);
    verify(subject.groupForKey("b") === b);
    verify(subject.groupForKey("c") === c);
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 1);
    compare(modelResetSpy.count, 0);
  }

  function test_changedAndMovedGroupRetainsDelegate() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    const c = group("c", [entry(3)]);
    subject.reconcile([a, b, c]);
    settleView(3);
    const bDelegate = delegateForKey("b");
    const bItem = loadedItem(bDelegate);
    clearSpies();

    const changedB = group("b", [entry(2, 1)]);
    verify(subject.reconcile([changedB, equivalentGroup(a), equivalentGroup(c)]));
    settleView(3);

    compareModelKeys(["b", "a", "c"]);
    verify(historyView.itemAtIndex(0) === bDelegate);
    verify(subject.groupForKey("b") === changedB);
    verify(loadedItem(bDelegate) === bItem);
    compare(bItem.objectName, "1");
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 1);
    compare(modelResetSpy.count, 0);
  }

  function test_branchChangeReplacesOnlyLoadedItem() {
    const firstEntry = entry(1);
    const a = group("a", [firstEntry]);
    subject.reconcile([a]);
    settleView(1);
    const aDelegate = delegateForKey("a");
    const singleItem = loadedItem(aDelegate);
    verify(singleItem !== null);
    clearSpies();

    const groupedA = group("a", [firstEntry, entry(2)]);
    verify(subject.reconcile([groupedA]));
    settleView(1);

    verify(delegateForKey("a") === aDelegate);
    verify(loadedItem(aDelegate) !== null);
    verify(loadedItem(aDelegate) !== singleItem);
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);
  }

  function test_mixedReconciliationUsesGranularOperations() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    const c = group("c", [entry(3)]);
    const d = group("d", [entry(4)]);
    subject.reconcile([a, b, c, d]);
    settleView(4);
    const aDelegate = delegateForKey("a");
    const cDelegate = delegateForKey("c");
    const dDelegate = delegateForKey("d");
    clearSpies();

    const e = group("e", [entry(5)]);
    verify(subject.reconcile([equivalentGroup(c), e, equivalentGroup(a), equivalentGroup(d)]));
    settleView(4);

    compareModelKeys(["c", "e", "a", "d"]);
    verify(delegateForKey("c") === cDelegate);
    verify(delegateForKey("a") === aDelegate);
    verify(delegateForKey("d") === dDelegate);
    verify(delegateForKey("e") !== null);
    verify(subject.groupForKey("b") === null);
    compare(rowsInsertedSpy.count, 1);
    compare(rowsRemovedSpy.count, 1);
    verify(rowsMovedSpy.count >= 1);
    compare(modelResetSpy.count, 0);
  }

  function test_frontInsertionAndClearRetainSurvivors() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    subject.reconcile([a, b]);
    settleView(2);
    const aDelegate = delegateForKey("a");
    const bDelegate = delegateForKey("b");
    clearSpies();

    const c = group("c", [entry(3)]);
    verify(subject.reconcile([c, equivalentGroup(a), equivalentGroup(b)]));
    settleView(3);

    compareModelKeys(["c", "a", "b"]);
    verify(delegateForKey("a") === aDelegate);
    verify(delegateForKey("b") === bDelegate);
    compare(rowsInsertedSpy.count, 1);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);

    clearSpies();
    subject.clear();
    settleView(0);

    compare(subject.count, 0);
    compare(Object.keys(subject.groupsByKey).length, 0);
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 3);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);
  }

  function test_invalidInputIsRejectedAtomically() {
    const a = group("a", [entry(1)]);
    const b = group("b", [entry(2)]);
    subject.reconcile([a, b]);
    settleView(2);
    const groupsByKey = subject.groupsByKey;
    clearSpies();

    let duplicateRejected = false;
    try {
      subject.reconcile([equivalentGroup(a), equivalentGroup(a)]);
    } catch (error) {
      duplicateRejected = String(error).includes("unique non-empty string keys");
    }
    verify(duplicateRejected);

    let malformedRejected = false;
    try {
      subject.reconcile([{ label: "Missing key" }]);
    } catch (error) {
      malformedRejected = String(error).includes("unique non-empty string keys");
    }
    verify(malformedRejected);

    let nonArrayRejected = false;
    try {
      subject.reconcile(null);
    } catch (error) {
      nonArrayRejected = String(error).includes("must be an array");
    }
    verify(nonArrayRejected);

    compareModelKeys(["a", "b"]);
    verify(subject.groupsByKey === groupsByKey);
    compare(rowsInsertedSpy.count, 0);
    compare(rowsRemovedSpy.count, 0);
    compare(rowsMovedSpy.count, 0);
    compare(modelResetSpy.count, 0);
  }

  function test_prototypeLikeKeyIsHandledNormally() {
    const prototypeGroup = group("__proto__", [entry(1)]);
    verify(subject.reconcile([prototypeGroup]));
    settleView(1);

    compareModelKeys(["__proto__"]);
    verify(subject.groupForKey("__proto__") === prototypeGroup);

    let duplicateRejected = false;
    try {
      subject.reconcile([prototypeGroup, equivalentGroup(prototypeGroup)]);
    } catch (error) {
      duplicateRejected = String(error).includes("unique non-empty string keys");
    }
    verify(duplicateRejected);
    compareModelKeys(["__proto__"]);
    verify(subject.groupForKey("__proto__") === prototypeGroup);
  }

  Controllers.NotificationHistoryModelController {
    id: subject
  }

  ListView {
    id: historyView

    width: parent.width
    height: parent.height
    model: subject.model
    interactive: false
    currentIndex: -1
    reuseItems: false

    delegate: Loader {
      id: historyDelegate

      required property string groupKey
      readonly property var sourceGroup: subject.groupForKey(groupKey)

      objectName: groupKey
      width: ListView.view.width
      height: 40
      sourceComponent: sourceGroup && sourceGroup.entryCount === 1
        ? singleBranchComponent
        : groupedBranchComponent

      Binding {
        target: historyDelegate.item
        property: "sourceGroup"
        value: historyDelegate.sourceGroup
        when: historyDelegate.item !== null
      }
    }
  }

  Component {
    id: singleBranchComponent

    Item {
      property var sourceGroup: null

      objectName: sourceGroup ? String(sourceGroup.latestEntry.revision) : ""
    }
  }

  Component {
    id: groupedBranchComponent

    Item {
      property var sourceGroup: null

      objectName: sourceGroup ? `group:${sourceGroup.latestEntry.revision}` : ""
    }
  }

  SignalSpy {
    id: rowsInsertedSpy

    target: subject.model
    signalName: "rowsInserted"
  }

  SignalSpy {
    id: rowsRemovedSpy

    target: subject.model
    signalName: "rowsRemoved"
  }

  SignalSpy {
    id: rowsMovedSpy

    target: subject.model
    signalName: "rowsMoved"
  }

  SignalSpy {
    id: modelResetSpy

    target: subject.model
    signalName: "modelReset"
  }
}
