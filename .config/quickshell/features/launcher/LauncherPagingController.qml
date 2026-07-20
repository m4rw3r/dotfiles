pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  property var results: []
  property int columns: 4
  property int rows: 3
  readonly property int pageSize: Math.max(1, columns * rows)
  readonly property int pageCount: Math.max(1, Math.ceil(results.length / pageSize))
  readonly property int page: internalPage
  readonly property int selectedIndex: internalSelectedIndex
  readonly property bool hasResults: results.length > 0
  readonly property var selectedEntry: hasResults && internalSelectedIndex < results.length ? results[internalSelectedIndex] : null

  property int internalPage: 0
  property int internalSelectedIndex: 0

  signal focusSearchRequested()

  function pageItemCount(targetPage: int): int {
    const start = targetPage * pageSize;
    return Math.max(0, Math.min(pageSize, results.length - start));
  }

  function rowItemCount(targetPage: int, row: int): int {
    const count = pageItemCount(targetPage);
    const rowStart = row * columns;
    if (rowStart >= count)
      return 0;
    return Math.min(columns, count - rowStart);
  }

  function clampRow(targetPage: int, row: int): int {
    const count = pageItemCount(targetPage);
    if (count <= 0)
      return 0;
    return Math.max(0, Math.min(row, Math.ceil(count / columns) - 1));
  }

  function clampPage(targetPage: int): int {
    return Math.max(0, Math.min(Math.trunc(Number(targetPage) || 0), pageCount - 1));
  }

  function reset(): void {
    internalSelectedIndex = 0;
    internalPage = 0;
  }

  function clampSelection(): void {
    if (!hasResults) {
      reset();
      return;
    }

    internalSelectedIndex = Math.max(0, Math.min(internalSelectedIndex, results.length - 1));
    internalPage = clampPage(Math.floor(internalSelectedIndex / pageSize));
  }

  function select(index: int): void {
    internalSelectedIndex = Math.trunc(Number(index) || 0);
    clampSelection();
  }

  function setPage(targetPage: int): void {
    const nextPage = clampPage(targetPage);
    internalPage = nextPage;
    if (!hasResults) {
      internalSelectedIndex = 0;
      return;
    }

    const pageStart = nextPage * pageSize;
    const pageEnd = Math.min(results.length - 1, pageStart + pageSize - 1);
    if (internalSelectedIndex < pageStart || internalSelectedIndex > pageEnd)
      internalSelectedIndex = pageStart;
  }

  function moveBy(delta: int): void {
    if (hasResults)
      select(internalSelectedIndex + delta);
  }

  function moveHorizontal(direction: int): void {
    if (!hasResults || direction === 0)
      return;

    const currentPage = Math.floor(internalSelectedIndex / pageSize);
    const pageOffset = internalSelectedIndex - currentPage * pageSize;
    const row = Math.floor(pageOffset / columns);
    const column = pageOffset % columns;

    if (direction > 0) {
      const currentRowCount = rowItemCount(currentPage, row);
      if (column < currentRowCount - 1) {
        select(internalSelectedIndex + 1);
        return;
      }
      if (currentPage >= pageCount - 1)
        return;

      const targetPage = currentPage + 1;
      const targetRow = clampRow(targetPage, row);
      select(targetPage * pageSize + targetRow * columns);
      return;
    }

    if (column > 0) {
      select(internalSelectedIndex - 1);
      return;
    }
    if (currentPage <= 0)
      return;

    const targetPage = currentPage - 1;
    const targetRow = clampRow(targetPage, row);
    const targetColumn = Math.max(0, rowItemCount(targetPage, targetRow) - 1);
    select(targetPage * pageSize + targetRow * columns + targetColumn);
  }

  function moveVertical(direction: int): void {
    if (!hasResults || direction === 0)
      return;

    const currentPage = Math.floor(internalSelectedIndex / pageSize);
    const pageOffset = internalSelectedIndex - currentPage * pageSize;
    const row = Math.floor(pageOffset / columns);
    const column = pageOffset % columns;

    if (direction < 0) {
      if (row <= 0) {
        focusSearchRequested();
        return;
      }
      const targetRow = row - 1;
      const targetColumn = Math.min(column, rowItemCount(currentPage, targetRow) - 1);
      select(currentPage * pageSize + targetRow * columns + targetColumn);
      return;
    }

    const targetRow = row + 1;
    const targetRowCount = rowItemCount(currentPage, targetRow);
    if (targetRowCount > 0)
      select(currentPage * pageSize + targetRow * columns + Math.min(column, targetRowCount - 1));
  }

  onResultsChanged: clampSelection()
  onColumnsChanged: clampSelection()
  onRowsChanged: clampSelection()
}
