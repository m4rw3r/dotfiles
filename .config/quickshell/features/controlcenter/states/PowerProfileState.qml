pragma ComponentBehavior: Bound

import QtQml

QtObject {
  readonly property string error: internalError

  property string internalError: ""

  function setError(message: string): void {
    internalError = String(message || "");
  }
}
