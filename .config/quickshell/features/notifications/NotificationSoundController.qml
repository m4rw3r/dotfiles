pragma ComponentBehavior: Bound

import QtQuick
import qs.core.processes as CoreProcesses

Item {

  required property string soundPath

  function play(): void {
    soundCommand.execute(["/usr/bin/pw-play", "--volume", "0.7", soundPath]);
  }

  CoreProcesses.TrackedCommand {
    id: soundCommand
  }
}
