pragma ComponentBehavior: Bound

import QtQml
import qs.features.controlcenter.states as States

QtObject {
  readonly property States.NotificationHistoryState notificationHistory: States.NotificationHistoryState {}
  readonly property States.PowerProfileState powerProfile: States.PowerProfileState {}
  readonly property States.KeyboardControlState keyboard: States.KeyboardControlState {}
}
