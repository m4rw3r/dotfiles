pragma ComponentBehavior: Bound

import QtQml

QtObject {
  readonly property var expandedGroups: internalExpandedGroups

  property var internalExpandedGroups: ({})

  function setExpandedGroups(state: var): void {
    internalExpandedGroups = Object.assign({}, state || {});
  }
}
