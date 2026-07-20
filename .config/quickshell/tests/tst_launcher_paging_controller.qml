import QtQuick
import QtTest
import "../features/launcher" as LauncherFeature

TestCase {
  id: testCase
  name: "LauncherPagingController"

  LauncherFeature.LauncherPagingController {
    id: paging
    columns: 4
    rows: 3
  }

  SignalSpy {
    id: focusSpy
    target: paging
    signalName: "focusSearchRequested"
  }

  function fixtures(count) {
    const result = [];
    for (let index = 0; index < count; index += 1)
      result.push({ index, name: `Entry ${index}` });
    return result;
  }

  function init() {
    paging.results = [];
    paging.reset();
    focusSpy.clear();
  }

  function test_emptyAndResultShrink() {
    compare(paging.pageCount, 1);
    verify(!paging.hasResults);
    compare(paging.selectedEntry, null);
    paging.results = fixtures(20);
    paging.select(19);
    compare(paging.page, 1);
    paging.results = fixtures(3);
    compare(paging.selectedIndex, 2);
    compare(paging.page, 0);
  }

  function test_selectionClamping() {
    paging.results = fixtures(8);
    paging.select(-50);
    compare(paging.selectedIndex, 0);
    paging.select(500);
    compare(paging.selectedIndex, 7);
    compare(paging.selectedEntry.index, 7);
  }

  function test_setPageMovesSelection() {
    paging.results = fixtures(30);
    paging.select(4);
    paging.setPage(2);
    compare(paging.page, 2);
    compare(paging.selectedIndex, 24);
    paging.setPage(99);
    compare(paging.page, 2);
    paging.setPage(-1);
    compare(paging.page, 0);
    compare(paging.selectedIndex, 0);
  }

  function test_horizontalCrossPage() {
    paging.results = fixtures(30);
    paging.select(11);
    paging.moveHorizontal(1);
    compare(paging.selectedIndex, 20);
    compare(paging.page, 1);
    paging.moveHorizontal(-1);
    compare(paging.selectedIndex, 11);
    compare(paging.page, 0);
  }

  function test_unevenLastPageRows() {
    paging.results = fixtures(14);
    paging.select(11);
    paging.moveHorizontal(1);
    compare(paging.selectedIndex, 12);
    compare(paging.page, 1);
    paging.select(13);
    paging.moveVertical(1);
    compare(paging.selectedIndex, 13);
    paging.moveHorizontal(-1);
    compare(paging.selectedIndex, 12);
    paging.moveHorizontal(-1);
    compare(paging.selectedIndex, 3);
  }

  function test_verticalFocusBoundary() {
    paging.results = fixtures(12);
    paging.select(2);
    paging.moveVertical(-1);
    compare(focusSpy.count, 1);
    compare(paging.selectedIndex, 2);
    paging.moveVertical(1);
    compare(paging.selectedIndex, 6);
    paging.moveVertical(1);
    compare(paging.selectedIndex, 10);
  }
}
