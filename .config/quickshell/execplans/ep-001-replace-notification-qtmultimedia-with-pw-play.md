# Replace notification QtMultimedia playback with pw-play

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

Maintain this document in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the `$HOME` dotfiles work tree. The repository uses `git --git-dir=$HOME/.cfg/ --work-tree=$HOME` rather than an ordinary `.git` directory. Do not restart Quickshell: `.config/quickshell/AGENTS.md` states that it is already running, and clean-start measurements must wait for the next natural login or service start.

## Purpose / Big Picture

Notification sounds currently cause the persistent Quickshell process to import QtMultimedia and retain its multimedia backend and decoder libraries. After this change, each new notification starts the installed `/usr/bin/pw-play` command as a short-lived Quickshell `Process`, preserving the current 70 percent volume and restart-on-overlap behavior while removing all QML use of QtMultimedia.

A user can see and hear the result by sending a normal desktop notification. The notification still displays and plays `/usr/share/sounds/freedesktop/stereo/message.oga`, rapid notifications restart the cue rather than layering players, and replacements do not replay it. After the next natural Quickshell start, the Quickshell process itself no longer maps `libQt6Multimedia.so` or `libQt6MultimediaQuick.so`.

## Progress

- [x] (2026-07-14T18:31Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, `.config/opencode/skills/execplans/SKILL.md`, `.config/quickshell/NotificationCenter.qml`, notification tests, memory notes, Quickshell `Process` documentation, and the installed `pw-play` interface.
- [x] (2026-07-14T18:31Z) Confirmed `/usr/bin/pw-play`, `/usr/bin/notify-send`, and `/usr/share/sounds/freedesktop/stereo/message.oga` exist on this machine.
- [x] (2026-07-14T18:31Z) Incorporated review corrections for implementation ordering, serialized README edits, entry-relative test totals, safe mapping assertions, and separate versus combined natural-start attribution.
- [x] (2026-07-17T13:54Z) Recorded the execution-entry test baseline of 12 passes and zero failures and a contextual pre-change snapshot of the already-running Quickshell process without restarting it.
- [x] (2026-07-17T13:54Z) Replaced `QtMultimedia`, `AudioOutput`, and `MediaPlayer` with one Quickshell `Process` that executes `/usr/bin/pw-play --volume 0.7`.
- [x] (2026-07-17T13:54Z) Updated `.config/quickshell/README.md` with the short-lived, replaceable `pw-play` behavior.
- [x] (2026-07-17T13:55Z) Ran `qmllint` successfully, confirmed the forbidden QML references are absent, and retained the 12-pass, zero-failure QML test baseline.
- [x] (2026-07-17T13:57Z) Validated normal, replacement, and rapid notification process behavior against the live auto-reloaded configuration; Quickshell remained active and its journal was empty during the test window.
- [ ] At the next natural Quickshell start, execute the clean-start mapping and memory protocol and record the evidence here.

## Surprises & Discoveries

- Observation: Quickshell `Process.exec(arguments)` already stops any currently running child before starting the new command.
  Evidence: the Quickshell 0.3.0 `Process` API defines `exec()` as equivalent to setting `running` false, changing the command, and setting `running` true. No separate stop or signal call is needed to reproduce `MediaPlayer.stop()`, position reset, and `play()`.

- Observation: the installed `pw-play` supports a stream volume from zero to one.
  Evidence: `pw-play --help` reports `--volume Stream volume 0-1.0 (default 1.000)`.

- Observation: the current process has the expected multimedia cost and decoder warning.
  Evidence: `/proc/2056/maps` contains `libQt6Multimedia.so.6.11.1`, `libQt6MultimediaQuick.so.6.11.1`, `libavcodec.so.62`, `libvorbis.so`, and `libsndfile.so`; `systemctl --user status quickshell.service` shows repeated Vorbis timestamp warnings after notification playback.

- Observation: the existing notification policy tests do not instantiate `.config/quickshell/NotificationCenter.qml`.
  Evidence: `qmltestrunner -input .config/quickshell/tests -import .config/quickshell` currently passes 12 tests in `NotificationPolicy`; behavioral sound testing must therefore exercise the live notification server.

- Observation: live reload accepted the `Process` implementation without restarting Quickshell, and each sound invocation used the intended absolute command and arguments.
  Evidence: the service journal reported `Reloading configuration...` followed by `Configuration Loaded`; the normal notification exposed child PID 36912 as `/usr/bin/pw-play --volume 0.7 /usr/share/sounds/freedesktop/stereo/message.oga`.

- Observation: replacement updates did not start a sound process, while rapid new notifications replaced rather than overlapped children.
  Evidence: the initial replacement-test generation exposed PID 37060, polling for one second after its `--replace-id` update found no `pw-play` child, and the rapid burst exposed successive sole child PIDs 37355, 37369, and 37383 with each preceding PID already exited.

## Decision Log

- Decision: invoke `/usr/bin/pw-play` directly rather than through a shell.
  Rationale: Quickshell accepts an argument array, so shell quoting and expansion are unnecessary. The absolute executable path is correct for this controlled Gentoo machine and does not depend on the user service's `PATH`.
  Date/Author: 2026-07-14, OpenCode.

- Decision: pass `["/usr/bin/pw-play", "--volume", "0.7", notificationSoundPath]`.
  Rationale: this preserves the current `AudioOutput.volume: 0.7` and uses the filesystem path expected by `pw-play`, rather than the `file:` URL expected by `MediaPlayer`.
  Date/Author: 2026-07-14, OpenCode.

- Decision: use one persistent `Process` object named `notificationSoundProcess`.
  Rationale: each call to `exec()` replaces an in-flight player, matching the current newest-notification restart semantics and preventing overlapping sound processes.
  Date/Author: 2026-07-14, OpenCode.

- Decision: do not use `startDetached()`.
  Rationale: a detached player could outlive a configuration reload and cannot be replaced through the same `Process`. A tracked child is short-lived and is cleaned up with Quickshell.
  Date/Author: 2026-07-14, OpenCode.

- Decision: do not retain a QtMultimedia fallback.
  Rationale: `/usr/bin/pw-play` and the sound file are confirmed machine dependencies, and a fallback import would retain the memory cost this change is intended to remove.
  Date/Author: 2026-07-14, OpenCode.

- Decision: treat live-reload memory readings as non-authoritative.
  Rationale: removing a QML import does not force Qt, FFmpeg, or allocator mappings already loaded by the running process to be unmapped. Only a natural clean start demonstrates the process-level saving.
  Date/Author: 2026-07-14, OpenCode.

- Decision: implement this plan as the first memory-optimization batch and complete its `.config/quickshell/README.md` edit before any later ExecPlan edits that file.
  Rationale: removing QtMultimedia is the smaller prerequisite and gives later lifecycle work a stable documentation base. Serializing the shared README prevents one plan from overwriting another plan's description.
  Date/Author: 2026-07-14, OpenCode.

- Decision: record test acceptance relative to the suite observed at implementation entry.
  Rationale: the authoring-time suite has 12 passes and zero failures, but other checked-in ExecPlans may add tests before this one is executed. This plan adds no tests, so its final suite must have zero failures and no fewer passes than its recorded entry baseline.
  Date/Author: 2026-07-14, OpenCode.

- Decision: attribute clean-start evidence to this plan only when the snapshot is taken after this batch and before another memory batch is implemented.
  Rationale: if the control-center lifecycle plan is already present at the next natural start, the memory result combines both changes and must be labeled combined rather than credited solely to QtMultimedia removal.
  Date/Author: 2026-07-14, OpenCode.

- Decision: supplement live notification exercise with direct-child PID polling.
  Rationale: observing the tracked child command proves the live QML path used the intended executable and arguments; observing no child for a replacement and one new PID at a time for rapid notifications provides deterministic evidence for replay and overlap policy beyond static inspection.
  Date/Author: 2026-07-17, OpenCode.

## Outcomes & Retrospective

The functional implementation is complete. Normal notifications now launch the intended short-lived `pw-play` child at 70 percent volume, replacement updates launch no child, and rapid notifications successively replace the tracked child without overlap. `qmllint` succeeds, all 12 entry-baseline tests still pass with zero failures, the forbidden player references are absent, live reload succeeded, and no new in-process Vorbis warning appeared during testing.

The clean-start mapping and memory protocol remains pending until the next natural login or service start. The already-running process loaded QtMultimedia before this edit, so its retained mappings cannot prove or disprove the process-level saving and were deliberately not treated as final evidence.

## Context and Orientation

The repository work tree for all commands is `/home/m4rw3r`, and repository-relative Quickshell paths begin with `.config/quickshell/`.

`.config/quickshell/NotificationCenter.qml` is a persistent shell-level notification controller created by `.config/quickshell/shell.qml:74-76`. It owns the `NotificationServer`, notification history, toast scheduling, Niri focus processes, and sound playback. It must remain resident after this change; only its sound implementation changes.

The relevant current identifiers are as follows. `.config/quickshell/NotificationCenter.qml:47` defines `notificationSoundPath` as the filesystem path `/usr/share/sounds/freedesktop/stereo/message.oga`. `queueToast()` at `.config/quickshell/NotificationCenter.qml:619-634` calls `playToastSound()` only when a new toast is queued. Replacement updates follow a separate path and therefore do not replay the sound. `playToastSound()` at `.config/quickshell/NotificationCenter.qml:698-705` calls `notificationSoundProcess.exec()` with the absolute `pw-play` command, and `notificationSoundProcess` is created at `.config/quickshell/NotificationCenter.qml:962-964`.

A Quickshell `Process` is a QML object from `Quickshell.Io` that starts and tracks an operating-system child process. `.config/quickshell/NotificationCenter.qml` already imports `Quickshell.Io` and already owns two other `Process` objects, so no new QML module dependency is required.

The sound file must become a plain filesystem path because `pw-play` receives command arguments and opens a path. A `file:` URL must not be passed to it.

The final static result is clean: `qmllint .config/quickshell/NotificationCenter.qml` exits successfully with no output, and `qmltestrunner -input .config/quickshell/tests -import .config/quickshell` reports the same 12 passes and zero failures observed immediately before implementation.

## Plan of Work

### Milestone 1: Replace the in-process player

This is the first implementation batch among the two memory plans in `.config/quickshell/execplans/ep-001-replace-notification-qtmultimedia-with-pw-play.md` and `.config/quickshell/execplans/ep-002-demand-load-control-center.md`. Complete this milestone and the following README merge before beginning the control-center plan.

Edit only `.config/quickshell/NotificationCenter.qml` for the functional change. Remove `import QtMultimedia`. Rename the `notificationSoundSource` property to `notificationSoundPath`, change its type from `url` to `string`, and set it to `/usr/share/sounds/freedesktop/stereo/message.oga`.

Replace `playToastSound()` with a direct call to `notificationSoundProcess.exec()`. Do not test `running` or stop the child manually because `exec()` already replaces it. Remove `notificationSoundOutput` and `notificationSoundPlayer`, then add one empty `Process` object with the identifier `notificationSoundProcess` near the other process objects at the end of the file.

The resulting interface and implementation shape is:

    readonly property string notificationSoundPath: "/usr/share/sounds/freedesktop/stereo/message.oga"

    function playToastSound() {
        notificationSoundProcess.exec([
            "/usr/bin/pw-play",
            "--volume",
            "0.7",
            notificationSoundPath
        ]);
    }

    Process {
        id: notificationSoundProcess
    }

This milestone is complete when `qmllint .config/quickshell/NotificationCenter.qml` succeeds and a repository search finds no QtMultimedia player references.

### Milestone 2: Document and exercise behavior

In `.config/quickshell/README.md`, merge a notification-behavior sentence stating that sounds are played by a replaceable short-lived `pw-play` child at 70 percent stream volume. Preserve all unrelated current README content. Finish and validate this README edit before another ExecPlan edits the README; the later control-center plan must re-read and merge on top of this result. Do not claim that all decoder libraries disappear immediately after live reload.

Allow the already-running Quickshell instance to auto-reload the changed QML. Do not invoke `systemctl restart`, `systemctl --user restart`, `qs kill`, or launch a duplicate `qs` process. Send a normal notification, a replacement update, and a rapid burst. The normal notification must sound once, the replacement must remain silent, and rapid notifications must restart the single cue without audible overlap from multiple players.

This milestone is complete when live behavior matches the existing notification policy and the journal contains no new in-process Vorbis timestamp warning from these test notifications.

### Milestone 3: Establish clean-start evidence

At the next natural login or natural start of `quickshell.service`, wait two minutes without sending a notification. Record cgroup memory, PSS, private anonymous memory, task count, and the absence of QtMultimedia mappings. PSS, or proportional set size, divides shared pages among the processes using them and is more useful than RSS for comparing the shell's memory cost. Then send notifications, wait one minute after the last child exits, and record the same metrics again.

For isolated attribution, take this natural-start snapshot after the media batch is complete and before implementing `.config/quickshell/execplans/ep-002-demand-load-control-center.md`. If no natural start occurs between the two implementations, do not restart Quickshell to manufacture one: proceed in the prescribed media-first order, label the next natural-start evidence “combined QtMultimedia and control-center lifecycle result,” and make no per-plan memory-saving claim.

This milestone must not trigger a service restart merely to obtain data. It is complete when the clean Quickshell process has no `libQt6Multimedia` or `libQt6MultimediaQuick` mapping and notification playback still works through a transient child.

## Concrete Steps

Run all commands from `/home/m4rw3r`. Confirm dependencies before editing:

    command -v pw-play
    command -v notify-send
    test -x /usr/bin/pw-play
    test -r /usr/share/sounds/freedesktop/stereo/message.oga
    pw-play --help

Expected identifying output includes:

    /usr/bin/pw-play
    /usr/bin/notify-send
    --volume                          Stream volume 0-1.0

Record the execution-time test baseline before changing source:

    qmltestrunner -input .config/quickshell/tests -import .config/quickshell

Record the reported pass count as `ENTRY_PASS_COUNT` in `Progress` or `Artifacts and Notes` and require zero failures. Plan-authoring research observed 12 passes, but `ENTRY_PASS_COUNT` is authoritative if other plans have added tests.

Record a contextual live snapshot. This is useful evidence but is not a clean baseline:

    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    systemctl --user show quickshell.service \
      -p ActiveEnterTimestamp \
      -p MainPID \
      -p MemoryCurrent \
      -p MemoryPeak \
      -p MemorySwapCurrent \
      -p TasksCurrent
    grep -E '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
    grep -E '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"
    grep -E 'libQt6Multimedia|libQt6MultimediaQuick|libavcodec|libvorbis|libsndfile' "/proc/$pid/maps" | sort -u

Make the `.config/quickshell/NotificationCenter.qml` changes described in Milestone 1 and the `.config/quickshell/README.md` change described in Milestone 2. Then run:

    qmllint .config/quickshell/NotificationCenter.qml
    qmltestrunner -input .config/quickshell/tests -import .config/quickshell
    grep -R -n -E 'QtMultimedia|AudioOutput|MediaPlayer|notificationSoundSource' \
      --include='*.qml' .config/quickshell

`qmllint` must exit zero with no output. The final test transcript must report zero failures and at least `ENTRY_PASS_COUNT` passes. This plan adds no test cases, so a lower pass count is a regression; a higher count is acceptable when another plan added tests concurrently.

The final `grep` must produce no output and exit with status 1, meaning no match was found.

Confirm that the live configuration reloaded successfully without restarting it:

    journalctl --user -u quickshell.service --since "5 minutes ago" --no-pager

There must be no new QML parse error, missing type error, or “failed to load configuration” message.

Exercise a normal notification:

    notify-send \
      --urgency=normal \
      --expire-time=5000 \
      --app-name="ExecPlan" \
      "pw-play notification test" \
      "This notification should play one sound."

Exercise replacement behavior:

    notification_id="$(
      notify-send \
        --print-id \
        --urgency=normal \
        --expire-time=5000 \
        --app-name="ExecPlan" \
        "Replacement test" \
        "The initial generation should sound."
    )"
    sleep 1
    notify-send \
      --replace-id="$notification_id" \
      --urgency=normal \
      --expire-time=5000 \
      --app-name="ExecPlan" \
      "Replacement test" \
      "This replacement should not replay the sound."

Exercise replacement of an in-flight sound process:

    for index in 1 2 3; do
      notify-send \
        --urgency=normal \
        --expire-time=5000 \
        --app-name="ExecPlan" \
        "Rapid notification $index" \
        "The newest cue should replace the preceding cue."
      sleep 0.05
    done

Optionally capture the short-lived child while sending a notification:

    shell_pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    notify-send -a "ExecPlan" "Child process probe" "Watch for pw-play."
    for attempt in $(seq 1 100); do
      if pgrep -a -P "$shell_pid" pw-play; then
        break
      fi
      sleep 0.01
    done

Because the sound is short, failure to catch it with `pgrep` is not itself a failure. Audible playback, no overlap, and the clean-start mapping check are authoritative.

For the clean-start protocol, wait for the next natural service start and then leave the shell idle for two minutes before running:

    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    systemctl --user show quickshell.service \
      -p ActiveEnterTimestamp \
      -p MainPID \
      -p MemoryCurrent \
      -p MemoryPeak \
      -p MemorySwapCurrent \
      -p TasksCurrent
    grep -E '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
    grep -E '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"
    ! grep -E 'libQt6Multimedia|libQt6MultimediaQuick' "/proc/$pid/maps"

The negated `grep` must produce no output and return success. If it prints a mapping or returns failure, record the clean-start check as failed and investigate without terminating the caller's interactive shell or restarting Quickshell.

After notification testing, wait one minute and repeat the memory commands. Record both transcripts in `Artifacts and Notes`.

Inspect the intended diff with the repository's bare-dotfiles command:

    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff -- \
      ".config/quickshell/NotificationCenter.qml" \
      ".config/quickshell/README.md"

Do not commit unless explicitly requested.

## Validation and Acceptance

The implementation is accepted only when all of the following observable behavior holds.

A normal `notify-send` call displays a toast and audibly plays the existing message sound once at approximately the former volume. A replacement sent with `--replace-id` updates the existing notification without replaying the sound. Three notifications sent 50 milliseconds apart do not create layered sound playback; the newest `exec()` replaces the prior child.

`qmllint .config/quickshell/NotificationCenter.qml` exits zero. `qmltestrunner -input .config/quickshell/tests -import .config/quickshell` reports zero failures and at least the `ENTRY_PASS_COUNT` recorded immediately before implementation. The authoring baseline was 12 passes, but it is not a globally fixed total. A QML source search beneath `.config/quickshell/` finds no `QtMultimedia`, `AudioOutput`, `MediaPlayer`, or `notificationSoundSource`.

The live service remains active throughout functional testing:

    systemctl --user is-active quickshell.service

Expected output:

    active

No manual restart is part of acceptance.

After the next natural clean start, the Quickshell process has no `libQt6Multimedia` or `libQt6MultimediaQuick` mapping before or after notifications. A temporary `/usr/bin/pw-play` child may map audio decoder libraries while the sound is active, but it exits afterward. Compare PSS and private anonymous memory, not just RSS, and record peak memory separately. Attribute the snapshot to this plan only if the control-center lifecycle change was not yet implemented; otherwise label it combined evidence.

## Idempotence and Recovery

The edit is idempotent: there must be one `notificationSoundPath`, one `playToastSound()` implementation, and one `notificationSoundProcess`. Reapplying the work must not add a second process or a second `.config/quickshell/README.md` statement.

If a partial edit causes live reload to fail, Quickshell normally retains the last valid configuration. Run `qmllint .config/quickshell/NotificationCenter.qml`, inspect the recent user-service journal, and repair the syntax. Do not restart the service.

If `pw-play` fails at runtime, first run the exact dependency checks from `Concrete Steps`. This plan deliberately has no QtMultimedia fallback. Recover by correcting the absolute executable or sound path for this machine, then send another test notification.

If behavior must be rolled back, manually restore `import QtMultimedia`, the `url` sound source, the old `playToastSound()` body, `AudioOutput`, and `MediaPlayer` in `.config/quickshell/NotificationCenter.qml`, then lint before allowing the next reload. Do not use destructive Git checkout or reset commands.

A configuration reload while a sound is active may terminate the tracked `pw-play` child. This is acceptable recovery behavior and prevents orphaned players. Do not use `startDetached()` to avoid it.

Memory measurements taken after live reload must not be interpreted as proof of success or failure. Loaded shared objects and allocator arenas may remain mapped until process exit. Leave the clean-start progress item pending until a natural start supplies valid evidence.

## Artifacts and Notes

Research baseline on 2026-07-14:

    Quickshell 0.3.0
    Qt and qmllint 6.11.1
    /usr/bin/pw-play
    /usr/bin/notify-send
    /usr/share/sounds/freedesktop/stereo/message.oga
    Plan-authoring test baseline: 12 passed, 0 failed

The execution-entry evidence and final result are recorded below.

Implementation entry on 2026-07-17T13:54Z:

    ENTRY_PASS_COUNT=12; failures=0; skipped=0
    ActiveEnterTimestamp=Fri 2026-07-17 15:49:29 CEST
    MainPID=35122
    MemoryCurrent=88948736; MemoryPeak=104345600; MemorySwapCurrent=0; TasksCurrent=31
    VmRSS=212580 kB; VmHWM=221472 kB; VmSwap=0 kB; Threads=31
    Pss=138912 kB; Pss_Anon=77624 kB; Private_Dirty=77624 kB; Anonymous=77624 kB; Swap=0 kB
    Mapped: libQt6Multimedia.so.6.11.1, libQt6MultimediaQuick.so.6.11.1,
            libavcodec.so.62.28.102, libvorbis.so.0.4.9, libsndfile.so.1.0.37

This is contextual live-process evidence only. The process had started before implementation and must not be used as a clean memory baseline.

Final static verification on 2026-07-17T13:55Z:

    qmllint .config/quickshell/NotificationCenter.qml
    Exit status: 0; output: none

    qmltestrunner -input .config/quickshell/tests -import .config/quickshell
    Totals: 12 passed, 0 failed, 0 skipped, 0 blacklisted

    QML search: no QtMultimedia, AudioOutput, MediaPlayer, or notificationSoundSource match
    quickshell.service: active

Live behavior verification beginning 2026-07-17T13:55:32Z:

    Normal child:      36912 35122 pw-play /usr/bin/pw-play --volume 0.7 /usr/share/sounds/freedesktop/stereo/message.oga
    Initial child:     37060 35122 pw-play /usr/bin/pw-play --volume 0.7 /usr/share/sounds/freedesktop/stereo/message.oga
    Replacement child: none observed during one second of polling
    Rapid children:   37355, 37369, 37383; one at a time, predecessor exited before successor observation
    Post-test child:  none
    Service state:    active
    Test-window journal: no entries

The process observations prove command routing and replacement policy. Clean-start mapping evidence remains deferred as required.

Pre-implementation journal evidence included repeated lines of this form:

    [vorbis @ ...] Could not update timestamps for discarded samples.

The contextual entry process mappings included:

    /usr/lib64/libQt6Multimedia.so.6.11.1
    /usr/lib64/libQt6MultimediaQuick.so.6.11.1
    /usr/lib64/libavcodec.so.62.28.102
    /usr/lib64/libvorbis.so.0.4.9
    /usr/lib64/libsndfile.so.1.0.37

The final lint transcript, test summary, and behavioral observations are recorded above. Append the clean-start mapping result only after the next natural service start.

The embedded API facts were verified against Quickshell 0.3.0 `Process` documentation at `https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell.Io/Process/` and the installed `pw-play --help`. This plan does not require those resources at execution time because the required semantics are stated above.

## Interfaces and Dependencies

`.config/quickshell/NotificationCenter.qml` must retain its existing public notification interface and `playToastSound()` call site. The only changed internal interfaces are:

    readonly property string notificationSoundPath

    function playToastSound(): void

    Process {
        id: notificationSoundProcess
    }

`playToastSound()` must execute exactly:

    [
        "/usr/bin/pw-play",
        "--volume",
        "0.7",
        notificationSoundPath
    ]

The runtime dependencies are `/usr/bin/pw-play`, the user's PipeWire session, and `/usr/share/sounds/freedesktop/stereo/message.oga`. No shell, QtMultimedia type, detached process, fallback player, output collector, or new package dependency is permitted.

Revision note (2026-07-14, OpenCode): Initial self-contained draft based on the current `.config/quickshell/NotificationCenter.qml`, installed Quickshell 0.3.0 and Qt 6.11.1 APIs, live process mappings, service journal, and existing test baseline. The design fixes the executable path, volume, replacement semantics, validation commands, and clean-start protocol so implementation has no unresolved architecture choice.

Revision note (2026-07-14, OpenCode): Corrected the plan to make this the first serialized implementation batch, require its README merge before later plans, use an execution-entry-relative test count while retaining the researched 12-pass baseline, replace the unsafe mapping assertion with negated `grep`, and distinguish media-only natural-start evidence from combined evidence when the control-center batch is already present.

Revision note (2026-07-17, OpenCode): Recorded the execution-entry test count and contextual process snapshot before changing source, preserving the evidence needed to evaluate final tests and a later natural-start measurement.

Revision note (2026-07-17, OpenCode): Recorded the completed QML and README implementation, static and suite results, live child-process evidence for normal, replacement, and rapid notifications, and the remaining natural-start limitation. Updated current-code orientation and labeled retained multimedia evidence as pre-implementation context so the living plan reflects the implemented state.
