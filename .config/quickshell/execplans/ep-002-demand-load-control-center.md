# Demand-load and safely unload the control-center graph

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

Maintain this document in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the `$HOME` dotfiles work tree. The repository uses `git --git-dir=$HOME/.cfg/ --work-tree=$HOME`. Do not restart Quickshell: `.config/quickshell/AGENTS.md` says the existing process must remain running, and memory conclusions require the next natural login or service start.

## Purpose / Big Picture

The closed control center currently hides its windows but retains two full-screen windows, the complete `ControlCenter` item tree, four panel-only service objects, seven popup windows, process collectors, timers, models, and a companion tray. After this change, those objects do not exist before the first open and are destroyed after the panel closes and any command it started finishes safely.

The user-visible control center must behave exactly like the current panel: IPC opens it synchronously, keyboard focus works on the first open, nested popups dismiss before the panel, Escape works, notification group expansion survives closing, tray companion behavior remains intent-aware, session actions still run after the panel closes, and Wi-Fi or Bluetooth scanning does not remain enabled because its cleanup timer was unloaded.

The result can be demonstrated through a diagnostic `ui.controlCenterLoaded()` IPC method. It returns `false` while the panel is closed and idle, `true` while open, and temporarily remains `true` after close only when a command is still settling. It returns `false` when that command completes.

## Progress

- [x] (2026-07-14T18:31Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, `.config/opencode/skills/execplans/SKILL.md`, `.config/quickshell/MEMORY.md`, `.config/quickshell/shell.qml`, `.config/quickshell/ControlCenter.qml`, all panel services and popovers, `.config/quickshell/ui/controls/FocusPopup.qml`, tray state and presentation, the session-action controller, and referenced keyboard recovery scripts.
- [x] (2026-07-14T18:31Z) Verified Quickshell 0.3.0 provides `LazyLoader`, whose synchronous `active` property creates its component and whose transition to false destroys it.
- [x] (2026-07-14T18:31Z) Identified the shell's unguarded `controlCenter` dereferences, deferred session-action callback, popup focus path, duplicate tray hosts, close-time scanning cleanup, and child processes that must not be destroyed while running.
- [x] (2026-07-14T18:31Z) Researched Quickshell's failed-start implementation and `QsMenuAnchor`, then incorporated review corrections for serialized latest-intent process tracking, safe staging, deterministic state copies, a mandatory observable native-menu lifecycle, safe race validation, implementation ordering, actual routes, and entry-relative tests.
- [x] (2026-07-17T14:33Z) Recorded the 12-pass, zero-failure entry baseline and a contextual pre-change snapshot of the running PID 35122 without restarting Quickshell.
- [x] (2026-07-17T14:38Z) Created the serialized latest-intent `TrackedProcess`; lint passed, and an in-process temporary IPC harness passed both same-turn scenarios plus running-child replacement before being removed.
- [x] (2026-07-17T14:44Z) Migrated all unloadable panel processes to `TrackedProcess` and added failed-start recovery, pending counts, unload readiness, and Wi-Fi/Bluetooth external-state cleanup to the four panel-only services.
- [x] (2026-07-17T14:44Z) Added shell-owned lightweight state, explicit copy/setter synchronization, safe close preparation, open initialization, command draining, and persistent session-action forwarding while retaining the permanent graph.
- [x] (2026-07-17T14:59Z) Passed the mandatory observable `QsMenuAnchor` lifecycle gate against the available 1Password tray item while the control-center graph remained permanent.
- [x] (2026-07-17T15:01Z) Created `.config/quickshell/ControlCenterHost.qml` as the sole owner of both windows, the companion tray, `ControlCenter`, and all popup descendants.
- [x] (2026-07-17T15:02Z) Replaced the permanent shell graph atomically with a synchronous `LazyLoader`, guarded typed host access, double-deferred release, and lifecycle diagnostics.
- [x] (2026-07-17T15:06Z) Documented lifecycle, state retention, command draining, and diagnostic IPC behavior without replacing the completed `pw-play` documentation.
- [x] (2026-07-17T15:27Z) Ran final lint and QML tests: lint exited zero with only the three known warnings; the suite reported 14 passes, zero failures, and three statically unavailable tracker tests whose equivalent in-process gate passed.
- [x] (2026-07-17T15:27Z) Validated first-open focus, all seven popup Escape paths, native-menu close ordering, tray intent, notification expansion persistence, persistent session forwarding, brightness/lighting/Bluetooth drains, Wi-Fi/Bluetooth cleanup, and twenty open/close cycles without restarting.
- [ ] At the next natural service start, run the clean-start and post-workload memory protocol and record results here.

## Surprises & Discoveries

- Observation: window visibility is not object lifetime.
  Evidence: `.config/quickshell/shell.qml:323-423` permanently creates `controlCenterBackdropWindow`, `controlCenterWindow`, `companionTray`, and `ControlCenter`; their `visible` properties merely follow `root.shadeOpen`.

- Observation: the control center starts service work during construction even while closed.
  Evidence: `.config/quickshell/ControlCenter.qml:153-156` calls `refreshPanelData()` and starts `panelRefreshTimer`; `.config/quickshell/ControlCenter.qml:808-835` creates brightness, lighting, Wi-Fi, and Bluetooth services. Wi-Fi and Bluetooth also refresh in their own `Component.onCompleted` handlers.

- Observation: all seven popups are separate `PopupWindow` object trees even while their content is hidden.
  Evidence: `.config/quickshell/ControlCenter.qml:1324-1517` creates seven `Controls.FocusPopup` instances. `.config/quickshell/ui/controls/FocusPopup.qml:6` derives from `PopupWindow`, and its `visible` state is independent of object creation.

- Observation: shell-level dismissal directly dereferences a permanently existing identifier.
  Evidence: `.config/quickshell/shell.qml:31-35` reads `controlCenter.popupDismissInProgress`, `controlCenter.overlayDismissActive`, and calls `controlCenter.dismissOverlaySection()`. Those expressions become invalid when the panel is absent unless they are moved behind a guarded host.

- Observation: a session action is currently scheduled from the soon-to-be-unloaded object.
  Evidence: `.config/quickshell/ControlCenter.qml:677-687` emits `closeRequested()` and then uses `Qt.callLater()` to call `sessionActions.run(action)`. If the loader destroys `ControlCenter` on close, that callback cannot be relied on.

- Observation: several command processes can still be running when the user closes the panel.
  Evidence: `.config/quickshell/ControlCenter.qml:842-895` owns power-profile, on-screen-keyboard, and keyboard-recovery processes. `.config/quickshell/services/BrightnessService.qml`, `.config/quickshell/services/LightingService.qml`, and `.config/quickshell/services/BluetoothService.qml` own additional read and write processes. `/usr/local/sbin/recover-z13-keyboard-root` deliberately sleeps for one second during each USB rebind.

- Observation: `Process.running` alone has a start-time release race, a failed start does not emit `exited`, and two `exec()` calls before the first `started` signal cannot be associated by copying the newest generation in `onStarted`.
  Evidence: Quickshell's `Process::startProcessIfReady()` allocates a `QProcess` and starts it asynchronously. A second `exec()` terminates that child, changes the stored command, and queues the replacement. The old child can then emit `started` or `exited` after the replacement request exists. `Process::onErrorOccurred(QProcess::FailedToStart)` clears the internal process and emits only `runningChanged`, while `Process::onFinished()` emits `exited` before `runningChanged`. The wrapper must therefore retain an immutable record for the active child, keep the latest replacement in a separate queue, and never infer child identity from the newest request counter.

- Observation: destroying the Wi-Fi service before its scan timer fires can leave scanner state enabled.
  Evidence: `.config/quickshell/services/WifiService.qml:300-304` enables `currentWifiDevice.scannerEnabled`; only `scanTimer` at `.config/quickshell/services/WifiService.qml:529-538` disables it seven seconds later.

- Observation: the tray already keeps its behavioral state outside the companion presentation.
  Evidence: `.config/quickshell/TrayStateController.qml` is persistent at `.config/quickshell/shell.qml:84-86`, while `companionTray` is only a presentation of that controller. This allows the companion tree to be unloaded without losing `mode`, `userPinned`, attention counts, or forced-peek state.

- Observation: `SystemTrayItem.display()` exposes no menu visibility or dismissal signal, so destroying its parent immediately is not a provably safe lifetime boundary.
  Evidence: `.config/quickshell/TrayRail.qml:37-42` calls `item.display(panelWindow, x, y)`. Quickshell 0.3 documents `display()` but no returned handle. `QsMenuAnchor` instead exposes `visible`, `open()`, `close()`, `opened`, and `closed`, and accepts `SystemTrayItem.menu`.

- Observation: live reload is not a valid process-memory experiment.
  Evidence: `.config/quickshell/MEMORY.md:29-31` records that Qt, QML, graphics, and allocator pages may remain after QML objects are destroyed. Quickshell `LazyLoader` also loads synchronously during configuration reload so reloadable windows can be reused.

- Observation: current static validation succeeds with three known warnings.
  Evidence: lint succeeds but reports existing property-shadow warnings for `.config/quickshell/services/BluetoothService.qml`'s `enabled`, `.config/quickshell/services/WifiService.qml`'s `enabled`, and `.config/quickshell/ui/controls/FocusPopup.qml`'s `parentWindow`. Plan-authoring research observed 12 tests passed and zero failed; execution uses a newly recorded entry baseline.

- Observation: this Gentoo Quickshell package registers its QML plugins statically in `/usr/bin/quickshell`, so the plan's standalone `qmltestrunner` command cannot instantiate `Quickshell` or `Quickshell.Io` types.
  Evidence: `qmltestrunner -input .config/quickshell/tests/tst_tracked_process.qml -import .config/quickshell` reports `module "Quickshell" plugin "quickshell-coreplugin" not found`; `/usr/lib64/qt6/qml/Quickshell/qmldir` declares an optional plugin but the module tree contains no plugin shared object. The same three tests passed through a temporary IPC harness in the already-running Quickshell process.

- Observation: one real menu-capable tray item was available for the native-menu gate; no second item, `onlyMenu` item, or submenu-bearing item was present.
  Evidence: the live tray inventory contained only `{id: "1Password_status_icon_1", hasMenu: true, onlyMenu: false}`. Its QsMenuAnchor menu rendered at the companion rail, accepted keyboard activation, dismissed through Escape and outside click, and closed synchronously before its parent window was hidden.

- Observation: Quickshell's Bluetooth `discovering` setter exposes neither request completion nor BlueZ's per-D-Bus-sender session ownership, so separate one-shot start and stop calls are both racy and semantically incorrect.
  Evidence: the first live immediate-start/close probe logged `Failed to stop discovery ... Operation already in progress`; one-shot `busctl` then ended discovery when its start sender disconnected and a separate stop sender received `No discovery started`. The final service keeps one tracked interactive `bluetoothctl` sender alive from `scan on` through `scan off` and `quit`.

## Decision Log

- Decision: use Quickshell `LazyLoader`, not Qt Quick `Loader`.
  Rationale: `LazyLoader` is specifically designed to load and unload window-like non-visual Quickshell components, owns a generic `QtObject`, and destroys its item when `active` becomes false.
  Date/Author: 2026-07-14, OpenCode.

- Decision: use synchronous `LazyLoader.active`, not `loading`, `activeAsync`, or an asynchronous Qt loader.
  Rationale: `ui.showControlCenter()` must create the host during the open transition, and focus, popup parent-window bindings, and shell diagnostics immediately depend on the item. Asynchronous creation would add an avoidable blank-frame and race state.
  Date/Author: 2026-07-14, OpenCode.

- Decision: create `.config/quickshell/ControlCenterHost.qml` with a `Scope` root.
  Rationale: one loader item must own two `PanelWindow` objects and the complete panel subtree. `Scope` has a default list of `QtObject` children and is the appropriate non-visual ownership boundary for Quickshell windows.
  Date/Author: 2026-07-14, OpenCode.

- Decision: move both control-center windows, the companion `TrayRail`, and `ControlCenter` into the host.
  Rationale: the closed graph is not completely released if either full-screen window or companion presentation remains in `.config/quickshell/shell.qml`.
  Date/Author: 2026-07-14, OpenCode.

- Decision: keep `SessionActionController`, `NotificationCenter`, `VolumeOverlayController`, and `TrayStateController` persistent in `.config/quickshell/shell.qml`.
  Rationale: these controllers serve notifications, volume events, session actions, and standalone tray behavior while the control center is closed. They are not panel-only services.
  Date/Author: 2026-07-14, OpenCode.

- Decision: preserve only intentional cross-close panel state in a small shell-owned `QtObject`.
  Rationale: notification group expansion and command completion messages currently survive relevant close sequences and should remain available after the visual graph is destroyed. Expanded section, password text, confirmation state, slider staging, loading flags, service snapshots, and popup focus are session-local and must reset or be refreshed.
  Date/Author: 2026-07-14, OpenCode.

- Decision: the persistent state contains `expandedNotificationGroups`, `powerProfileError`, `onScreenKeyboardMessage`, `onScreenKeyboardFailed`, `keyboardRecoveryMessage`, and `keyboardRecoveryFailed`.
  Rationale: this preserves notification expansion and allows a command that finishes after close to report its result on the next open. Wi-Fi passwords are explicitly excluded.
  Date/Author: 2026-07-14, OpenCode.

- Decision: hide immediately on close but delay loader destruction while a tracked command is active.
  Rationale: destroying a `Process` owner cannot be treated as successful command completion. The windows and popups should release focus immediately, but power-profile, keyboard, brightness, lighting, Bluetooth, and panel refresh chains must finish before destruction.
  Date/Author: 2026-07-14, OpenCode.

- Decision: wrap every unloadable `Process` in `.config/quickshell/services/TrackedProcess.qml`, using one immutable active-intent record and one latest queued-intent record.
  Rationale: `TrackedProcess.exec()` allocates a generation and stores the newest command before returning, so `pending` is synchronous. A deferred pump starts only the queued record. If another command arrives while a raw child exists, the wrapper marks only the active record superseded, requests termination, and waits for that exact child to exit or fail before starting the queued replacement. A terminal callback clears only the captured active generation, so an old child cannot complete a newer request and same-turn pre-start calls safely coalesce to the latest command.
  Date/Author: 2026-07-14, OpenCode.

- Decision: readiness requires both `!trackedProcess.pending` and `!trackedProcess.running` for every tracked child.
  Rationale: `pending` is derived from the presence of an active or queued intent and closes the pre-start, replacement, and failed-start gaps, while `running` remains a defensive check against an implementation mistake. Timers and non-process operation flags remain additional readiness terms.
  Date/Author: 2026-07-14, OpenCode.

- Decision: do not impose an automatic drain timeout.
  Rationale: killing an in-flight hardware recovery or write operation after an arbitrary duration is less correct than retaining a hidden graph. The diagnostic IPC makes an unexpected retained state observable and recoverable.
  Date/Author: 2026-07-14, OpenCode.

- Decision: move deferred session-action scheduling to `.config/quickshell/shell.qml`.
  Rationale: `SessionActionController` is persistent, while `ControlCenter` is not. The shell must close the panel and own the `Qt.callLater()` callback that invokes lock, suspend, reboot, shutdown, or logout.
  Date/Author: 2026-07-14, OpenCode.

- Decision: stop Wi-Fi scanning and Bluetooth discovery before hiding and again during service destruction.
  Rationale: external singleton state can outlive the QML service object. Cleanup must not depend on a timer that is about to be destroyed.
  Date/Author: 2026-07-14, OpenCode.

- Decision: preserve the existing standalone and companion tray-host design.
  Rationale: native tray menus require the active parent window, and tray intent is already centralized in `TrayStateController`. The companion host is loaded with the control center and destroyed on close; the standalone host remains available outside overlays.
  Date/Author: 2026-07-14, OpenCode.

- Decision: require `QsMenuAnchor`, or a later plan revision specifying an equally observable and explicitly closable menu owner, to pass the native-menu compatibility gate before demand loading may be completed.
  Rationale: closed-idle unloading is the purpose of this plan. `SystemTrayItem.display()` has no observable dismissal boundary, while permanently retaining a host after one legacy menu display violates that outcome. If `QsMenuAnchor` cannot preserve menu behavior and prove closure, this plan remains blocked at the permanent-host prototype; it must not install the loader or claim completion.
  Date/Author: 2026-07-14, OpenCode.

- Decision: close a tracked native menu while `controlCenterWindow` is still visible, then hide both panel windows and defer release through two event-loop turns.
  Rationale: menu dismissal must be requested against a valid parent. Requiring menu closure, both parent windows to be hidden, all operations to settle, and two delayed rechecks prevents same-turn popup or compositor teardown from racing loader destruction.
  Date/Author: 2026-07-14, OpenCode.

- Decision: synchronize persistent state only through read-only views and explicit setters; never through two-way bindings or `onChanged` mirroring.
  Rationale: component defaults and initialization signals must not overwrite state that already belongs to the shell. Every notification-group update assigns `Object.assign({}, nextState)` so a new JavaScript object triggers change notification and no caller mutates the stored object in place.
  Date/Author: 2026-07-14, OpenCode.

- Decision: stage `persistentState` from nullable to required only after the current permanent construction binds it.
  Rationale: adding a required property before `.config/quickshell/shell.qml` supplies it would make an intermediate auto-reload invalid. A temporary private fallback keeps every staged revision valid, then is removed only after the current construction has a verified binding.
  Date/Author: 2026-07-14, OpenCode.

- Decision: implement `.config/quickshell/execplans/ep-001-replace-notification-qtmultimedia-with-pw-play.md` first and serialize both plans' README edits.
  Rationale: the media batch is the smaller prerequisite. If a natural start occurs between batches, its snapshot isolates media removal and the following snapshot isolates control-center lifecycle work. If not, the later snapshot must be labeled combined evidence. The control-center README merge must preserve the already-completed notification text.
  Date/Author: 2026-07-14, OpenCode.

- Decision: record test totals relative to the suite observed immediately before this plan begins.
  Rationale: authoring observed 12 passes, but the media plan or other plans may change the suite. On builds with loadable Quickshell QML plugins the new case reports five additional passes; this statically linked package reports its initialization and cleanup as passes and the three behavior functions as explicit skips, with equivalent in-process evidence required instead.
  Date/Author: 2026-07-14, OpenCode.

- Decision: add `ui.controlCenterLoaded(): bool` as a permanent diagnostic interface.
  Rationale: memory readings cannot directly prove QML object destruction after live reload. An IPC query of `controlCenterLoader.item` gives deterministic lifecycle evidence and helps diagnose an operation that is preventing unload.
  Date/Author: 2026-07-14, OpenCode.

- Decision: retain the committed `tst_tracked_process.qml` test for Quickshell builds that expose loadable QML plugins, but use an equivalent temporary in-process IPC harness as execution evidence on this statically linked package.
  Rationale: the test runner failure occurs before loading the test component and is unrelated to tracker behavior. Running inside the existing Quickshell process exercises the installed production `Process` implementation without starting a forbidden duplicate shell process.
  Date/Author: 2026-07-17, OpenCode.

- Decision: accept the `QsMenuAnchor` gate after exercising every behavior supported by the sole available menu-capable item and retain it as the final tray menu path.
  Rationale: the plan blocks only when no real menu-capable item is available. The available 1Password item proved placement, activation, Escape/outside/explicit dismissal, visible transitions, the `closed` signal, and parent-before-hide ordering; second-item, `onlyMenu`, and submenu checks were inapplicable because those item forms were absent.
  Date/Author: 2026-07-17, OpenCode.

- Decision: own Bluetooth discovery with one persistent tracked `/usr/bin/bluetoothctl` process whose stdin remains open from `scan on` through `scan off` and `quit`.
  Rationale: BlueZ discovery is reference-counted by D-Bus sender. A persistent process keeps one sender for the whole session; close writes stop and quit to that same client, and sender exit is the safe unload boundary even if close arrives before process startup. The service does not retry permanent failures or attempt to stop another client's discovery session.
  Date/Author: 2026-07-17, OpenCode.

## Outcomes & Retrospective

The functional implementation is complete. Closed idle reports `false/0`, opening synchronously reports loaded, and closing returns to `false/0` after command and timer chains settle. First-open Escape focus, all seven nested popup dismissal routes, native tray-menu closure, notification expansion persistence, persistent deferred session dispatch, Wi-Fi scan cleanup, Bluetooth discovery cleanup, and twenty repeated open/close cycles passed against the live service.

Brightness and lighting same-value writes both retained the hidden host with one pending process. Lighting then remained loaded at zero process count while its delayed reread timer was active, proving timer readiness also gates release. Bluetooth discovery stayed active for three seconds with one live tracked client, normal close released it, and immediate start/close retained until that client exited. Lint has only the three pre-existing warnings. The full suite has 14 passes, zero failures, and three tracker skips caused by static plugin packaging; the same three tracker races passed in-process. Clean-start memory evidence remains pending until the next natural service start.

## Context and Orientation

The repository work tree for every command is `/home/m4rw3r`, and repository-relative Quickshell paths begin with `.config/quickshell/`.

A “graph” in this plan means a QML object and every object it owns. Destroying the host graph releases the QML windows, items, popup windows, delegates, timers, service wrappers, collectors, and process wrappers beneath it. It does not necessarily unload global Quickshell plugins, shared libraries, allocator arenas, or external system services after they have once been initialized.

`ShellRoot` in `.config/quickshell/shell.qml` owns persistent application-wide controllers and all top-level surfaces. `activeOverlay` at `.config/quickshell/shell.qml:14-17` makes the control center, launcher, and gallery mutually exclusive. IPC methods at `.config/quickshell/shell.qml:88-102` open and close the control center.

The permanent graph to replace is `.config/quickshell/shell.qml:323-423`. It consists of the backdrop `PanelWindow`, the overlay `PanelWindow`, a fullscreen outside-click `MouseArea`, `companionTray`, and `ControlCenter`. `ControlCenter` receives the persistent audio sink, notification controller, session-action controller, and tray state.

`.config/quickshell/ControlCenter.qml` is both a visual panel and its current controller. Its `expandedSection` chooses power, outputs, Wi-Fi, Bluetooth, profile, lighting, or notifications. `overlayDismissActive` at `.config/quickshell/ControlCenter.qml:64-66` says whether a nested popup should dismiss before the panel. `popupDismissInProgress` prevents the click that dismissed a `PopupWindow` from also closing the fullscreen panel beneath it.

`.config/quickshell/ui/controls/FocusPopup.qml` creates a focus-grabbing `PopupWindow`. When the compositor or an outside click hides it while `open` remains true, `onVisibleChanged` emits `dismissed(section)`. On a normal panel close, `ControlCenter.prepareForClose()` must first set the section to empty. That changes `open` to false before hiding the parent window, so popup teardown does not emit a second dismissal.

The panel-only services are `.config/quickshell/services/BrightnessService.qml`, `.config/quickshell/services/LightingService.qml`, `.config/quickshell/services/WifiService.qml`, and `.config/quickshell/services/BluetoothService.qml`. They are created by `.config/quickshell/ControlCenter.qml`. Brightness owns five processes, lighting owns two, and Bluetooth owns three: two rfkill commands plus one persistent tracked `bluetoothctl` discovery client. Wi-Fi uses the global `Networking` API rather than a child process, but its scan and operation timers still require close cleanup.

The panel's own child processes are `powerProfileWriteProcess`, `onScreenKeyboardProcess`, and `keyboardRecoveryProcess` at `.config/quickshell/ControlCenter.qml:842-895`. `keyboardRecoveryProcess` launches `/home/m4rw3r/.local/bin/recover-z13-keyboard.sh`, which invokes a privileged helper that unbinds USB devices, sleeps for one second, and binds them again. Closing the panel must not terminate that sequence.

Quickshell's raw `Process` has a distinct failed-start path: it emits `runningChanged` without `exited`. It also starts asynchronously, so a replacement can be requested before the old child emits `started`. `.config/quickshell/services/TrackedProcess.qml` introduced by this plan serializes these command intents. An intent is an immutable `{ generation, command }` record. At most one record is associated with the raw child and at most one latest replacement is queued. Its `pending` property means either record exists; this term, not merely `Process.running`, controls release.

The persistent `.config/quickshell/TrayStateController.qml` records whether the tray is hidden, peeking, expanded, or user-pinned. `.config/quickshell/TrayRail.qml` is only its presentation and owns per-host state such as `showPassive`. Each rail owns a `QsMenuAnchor`; the companion anchor uses `controlCenterWindow` as its parent and is closed before that window hides.

`QsMenuAnchor` is a Quickshell object that displays a `SystemTrayItem.menu` relative to a parent window and exposes whether the menu is visible. It is the required replacement for the unobservable `display()` call after a live compatibility gate. If it cannot provide equivalent behavior and observable closure on this machine, the implementation stops before demand loading rather than retaining a host indefinitely.

The persistent state does not need disk persistence. It needs to survive repeated loader creation within one Quickshell process. A shell-owned `QtObject` is sufficient. Theme state already persists through `Theme`; notification history, tray intent, audio sink, and session action state already live in persistent controllers.

## Plan of Work

### Milestone 1: Prove synchronous process tracking

Create `.config/quickshell/services/TrackedProcess.qml` as a reusable `Scope` containing one raw Quickshell `Process`. Expose aliases for `stdout`, `stderr`, `running`, and `processId`; `readonly property bool pending`; generation-bearing signals `started(int generation)`, `exited(int generation, int exitCode, var exitStatus)`, `startFailed(int generation)`, and `superseded(int generation)`; and `function exec(var command): int`. Keep `nextGeneration`, `activeIntent`, `queuedIntent`, `activeSuperseded`, and `pumpScheduled` private. `pending` is exactly `activeIntent !== null || queuedIntent !== null`.

`exec(command)` must increment `nextGeneration`, shallow-copy the command array into a new `{ generation, command }` record, assign that record to `queuedIntent`, and return the generation. Assign the new record before emitting anything so `pending` is true synchronously and never drops between replacements. If another queued record exists, replace it and emit `superseded(oldQueuedGeneration)`; that older command never starts. If `activeIntent` exists, set `activeSuperseded = true` and set the raw child's `running` property to false to request termination, but do not call its `exec()` and do not change the raw command. If no active record exists, call a guarded `schedulePump()` that uses one `Qt.callLater()` turn. Multiple callers may request the pump, but `pumpScheduled` permits only one outstanding callback.

The pump must move `queuedIntent` to `activeIntent` and clear the queue before touching the raw process. This immutable association is the only generation that raw `started`, `exited`, or failed-start signals may complete. For an empty or malformed command, complete that active generation through `startFailed` without calling the child. Otherwise call the raw child's `exec(activeIntent.command)`. Forward `started(activeIntent.generation)` only when that record has not already been superseded. On raw `exited`, capture the active record, clear `activeIntent` and `activeSuperseded` before emitting any public signal, emit `superseded(generation)` when replacement was requested or `exited(generation, exitCode, exitStatus)` otherwise, then schedule the next pump. On `runningChanged` to false while an active record still exists, perform the same guarded completion as failed start, emitting `superseded(generation)` for a replaced record or `startFailed(generation)` for the latest record. Normal exit clears the active record before raw `runningChanged`, so that later signal is ignored. Clearing the active record before any public callback also makes duplicate failed-start or exit notifications no-ops and keeps reentrant `exec()` calls safe.

Never start a queued replacement from inside the old child's terminal signal. Always defer it through `schedulePump()` so all `exited`, `runningChanged`, and `processIdChanged` notifications from the old raw child finish before a new active record is installed. A superseded active record remains part of `pending` until its raw child actually settles; a queued latest record keeps `pending` true across the deferred gap. Public `exited` and `startFailed` are emitted only for the latest non-superseded intent, so stale output or termination status cannot trigger a newer command's service callback.

Add `.config/quickshell/tests/tst_tracked_process.qml` with three test functions using only `/usr/bin/sleep` and a deliberately nonexistent executable. The first must call `exec()` twice in one JavaScript statement sequence before yielding to the event loop, assert `pending` immediately after each call, observe `superseded(firstGeneration)`, and prove that only the second generation starts and exits. The second must queue a valid sleep and then a nonexistent executable in the same turn, prove the first never starts, observe exactly one `startFailed(secondGeneration)`, wait at least two additional event-loop turns, and prove no duplicate terminal signal appears and `pending` is false. The third must wait until a long sleep emits `started(firstGeneration)`, request a short replacement, prove `pending` never becomes false while the old child terminates, observe `superseded(firstGeneration)`, and prove only `exited(secondGeneration, ...)` releases the wrapper. The dedicated test case reports five passes including initialization and cleanup.

Run `qmllint` on the helper and `qmltestrunner -input .config/quickshell/tests/tst_tracked_process.qml -import .config/quickshell`. This milestone is independently accepted when those tests pass and no control-center source has changed yet.

### Milestone 2: Make the existing permanent panel safely drainable

Replace every unloadable raw `Process` in `.config/quickshell/services/BrightnessService.qml`, `.config/quickshell/services/LightingService.qml`, `.config/quickshell/services/BluetoothService.qml`, and `.config/quickshell/ControlCenter.qml` with `TrackedProcess`. Every existing call must go through the wrapper's `exec()` so the latest queued intent exists before the function returns. Update each normal-exit callback to accept `(generation, exitCode, exitStatus)`, ignoring `generation` only when the handler has no request-local state. Add `onStartFailed(generation)` to clear busy flags and set the same component-specific fallback error that a failed nonzero exit would expose. Do not clear flags, parse collectors, schedule follow-up reads, or report an error from `onSuperseded`; the latest intent remains pending and receives the only actionable terminal callback. No unloadable call site may reach the nested raw child directly.

Each service's `readyToUnload` must require both `!process.pending` and `!process.running` for every tracked process. `.config/quickshell/services/LightingService.qml` must also require `!refreshTimer.running`. `.config/quickshell/services/BluetoothService.qml` must also require `!unblockVerificationTimer.running`, `!discoveryStopPending`, `!busy`, `!blockStateRefreshing`, and `!blockStateRefreshQueued`. Bluetooth discovery uses one tracked `bluetoothctl` process with stdin enabled because BlueZ ties discovery to the D-Bus sender; close writes `scan off` and `quit` to the same process and waits for it to exit. `.config/quickshell/services/WifiService.qml` has no child process: add idempotent `stopScan()`, call it from `Component.onDestruction`, and define readiness as `!operationBusy && !operationTimer.running`; do not wait on global `networkStateChanging`.

Stage persistent state without producing an invalid auto-reload. First edit `.config/quickshell/ControlCenter.qml` alone to add nullable `property var persistentState: null`, a private fallback `QtObject` with the six state properties, and `readonly property var stateStore: persistentState || fallbackState`. Do not make the property required yet. Replace state writes with explicit setters and lint this valid intermediate revision. Second, in one `.config/quickshell/shell.qml` edit, add `controlCenterState` and bind `persistentState: controlCenterState` on the current permanent `ControlCenter` construction; lint and verify the live reload. Third, only after that binding exists, change the nullable declaration to `required property var persistentState`, remove the fallback object, and make `stateStore` refer directly to `persistentState`. This exact order is mandatory.

The shell-owned object and the temporary fallback must have exactly this shape:

    property var expandedNotificationGroups: ({})
    property string powerProfileError: ""
    property string onScreenKeyboardMessage: ""
    property bool onScreenKeyboardFailed: false
    property string keyboardRecoveryMessage: ""
    property bool keyboardRecoveryFailed: false

Expose these as read-only views of `stateStore`. All writes must go through these exact operations:

    function setExpandedNotificationGroups(nextState) {
        stateStore.expandedNotificationGroups = Object.assign({}, nextState || {});
    }

    function setPowerProfileError(message) {
        stateStore.powerProfileError = String(message || "");
    }

    function setOnScreenKeyboardResult(message, failed) {
        stateStore.onScreenKeyboardMessage = String(message || "");
        stateStore.onScreenKeyboardFailed = !!failed;
    }

    function setKeyboardRecoveryResult(message, failed) {
        stateStore.keyboardRecoveryMessage = String(message || "");
        stateStore.keyboardRecoveryFailed = !!failed;
    }

`syncExpandedNotificationGroups()`, toggle, clear, and pruning functions must construct a fresh object and call `setExpandedNotificationGroups`; no code may mutate `stateStore.expandedNotificationGroups` in place. Process callbacks and close-time resets must use the corresponding setter. Do not use `onPowerProfileErrorChanged`, `onExpandedNotificationGroupsChanged`, or another default-to-store mirroring handler, because initial local defaults could overwrite existing state.

Add `sessionActionRequested(string action)`. `runSessionAction(action)` must clear confirmation state and emit this signal without owning a deferred callback; persistent `shell.qml` closes the host and invokes `sessionActions.run(action)` from its own `Qt.callLater()`. Add `beginOpen()`, which focuses the panel, clears and restarts the initial-load deadline, refreshes panel data, and restarts `panelRefreshTimer`. Use a `componentReady` flag so a newly constructed already-open panel calls `beginOpen()` exactly once.

Add idempotent `prepareForClose()`. Before stopping commit timers, apply a pending audio value synchronously and call `brightnessService.applyScreenPercent(pendingScreenBrightness)` when its commit timer was active, thereby creating a tracked write before release can be considered. Then set the expanded section to empty, stop power-confirmation, notification-read, initial-load, panel-refresh, audio-commit, and brightness-commit timers, clear Wi-Fi password object and text, reset popup dismissal, clear transient keyboard results through the explicit setters, and stop Wi-Fi scanning and Bluetooth discovery. Define `pendingOperationCount` as the sum of each tracked process's boolean `pending` value and define `readyToUnload` from zero pending operations, every tracked process not running, every relevant timer stopped, and every service ready.

Keep the current permanent windows for this milestone. Validate normal panel behavior, state setters, process success and failed-start unit tests, and close cleanup without introducing `LazyLoader`. This milestone is independently accepted when the current UI still works, the current construction supplies the now-required state object, every raw unloadable `exec()` has been migrated, and lint plus the full entry-relative suite pass.

### Milestone 3: Prove observable native tray-menu dismissal

While the current companion tray and parent window are still permanent, replace `.config/quickshell/TrayRail.qml` menu presentation with one `QsMenuAnchor`. Before `open()`, set its `menu` to `item.menu`, its `anchor.window` to `panelWindow`, and its anchor rectangle from the target coordinates currently passed to `display()`. Expose `readonly property bool nativeMenuOpen: trayMenuAnchor.visible`, `property bool nativeMenuClosePending: false`, and `function closeNativeMenu()`.

`closeNativeMenu()` must return with `nativeMenuClosePending = false` when no menu is visible. Otherwise set `nativeMenuClosePending = true` before calling `trayMenuAnchor.close()`. Clear the flag from both `onClosed` and an `onVisibleChanged` handler that observes false. Add a temporary call from the current `closeControlCenter()` to `companionTray.closeNativeMenu()` before it changes `activeOverlay`, so the menu is asked to close while its parent is still visible.

Exercise at least two real menu-capable tray items when available, including a secondary menu affordance and an `onlyMenu` item when present. Verify placement, activation, submenu behavior, outside-click dismissal, Escape dismissal, explicit `closeNativeMenu()`, `nativeMenuOpen` transitions, and the `closed` signal. The compatibility gate passes only if behavior matches the old `display()` path and `nativeMenuOpen` becomes false before the parent is hidden.

The gate is mandatory. If every check passes, retain `QsMenuAnchor` as the final menu path and continue. If any check fails, including the absence of a real menu-capable item with which to prove dismissal, record the exact failure, restore the pre-prototype `SystemTrayItem.display()` implementation if necessary to leave the still-permanent UI usable, and stop this ExecPlan before creating or activating `ControlCenterHost` and `controlCenterLoader`. Mark Milestone 3 and all later progress pending or blocked. Do not add a permanent release blocker, do not retain a loaded host as a fallback, and do not claim closed-idle unloading. Work may resume only after `QsMenuAnchor` passes or this living plan is revised with another menu implementation that exposes equivalent open state, explicit close, and confirmed closed state.

This milestone is independently accepted only when the observable anchor passes every gate. Record the successful gate outcome in `Decision Log`, `Surprises & Discoveries`, and `Artifacts and Notes` before proceeding. A failed or untestable gate is a blocked milestone, not an accepted alternative.

### Milestone 4: Atomically transition the complete host to LazyLoader

Create and lint `.config/quickshell/ControlCenterHost.qml` before referencing it. Its `Scope` owns both current control-center `PanelWindow` objects, the companion `TrayRail`, and the `ControlCenter` instance. It receives `panelOpen`, the persistent controller inputs, and required `persistentState`; forwards close, tray, and session-action signals; and exposes `pendingOperationCount`, `readyToUnload`, `dismissBackdrop()`, `prepareForClose()`, `requestFocus()`, and `requestReleaseWhenReady()`.

`prepareForClose()` is called by the shell while the parent window is still visible. It must be idempotent, call `controlCenter.prepareForClose()`, then call `companionTray.closeNativeMenu()`. Only after it returns may the shell clear `activeOverlay`, which makes `panelOpen` false and hides `controlCenterWindow` and `controlCenterBackdropWindow`.

Host readiness requires `controlCenter.readyToUnload`, zero pending operations, no tracked child running, `!companionTray.nativeMenuOpen`, `!companionTray.nativeMenuClosePending`, and both parent windows not visible. `requestReleaseWhenReady()` must perform two nested `Qt.callLater()` calls and recheck every condition after each turn before emitting `releaseRequested()`. `onClosed`, menu visibility changes, process pending changes, process running changes, timer readiness changes, and parent-window visibility changes must all request another recheck. There is no release timeout.

After the host file lints, perform one atomic edit of `.config/quickshell/shell.qml` that removes the permanent two-window graph and inserts `controlCenterKeepAlive`, the synchronous `LazyLoader`, and a fully bound `ControlCenterHost`. Do not save an intermediate shell that contains both graphs or neither graph. Every current and new `ControlCenter` construction already binds required `persistentState` before this step, so no reload sees a missing required property.

`openControlCenter()` must set `controlCenterKeepAlive = true`, set `activeOverlay = "controlCenter"`, and close the launcher as today. `closeControlCenter()` must obtain `controlCenterLoader.item`, call `host.prepareForClose()` when present, then clear `activeOverlay` and apply the existing unpinned-tray collapse. `openGallery()` and `beginLauncherOverlay()` must call `closeControlCenter()` only when `shadeOpen` is true before selecting their own overlay. `dismissControlCenterBackdrop()` must guard `controlCenterLoader.item` and delegate to `host.dismissBackdrop()`.

The actual open routes are `ui.toggleControlCenter()`, `ui.showControlCenter()`, and external compositor bindings that call those IPC methods. The actual close routes are `ui.toggleControlCenter()` while open, `ui.hideControlCenter()`, `ControlCenter.closeRequested` from Escape or a session action, either backdrop `MouseArea`, and transitions initiated by `openGallery()` or `beginLauncherOverlay()`. Tray IPC and the control-center tray button change tray state; they do not open or close the control center.

Move deferred session-action dispatch into persistent `shell.qml`. Extend the `ui` handler with `controlCenterLoaded(): bool` and `controlCenterPendingOperations(): int`. Use `qs ipc show` to inspect registration.

This combined host-and-loader milestone may begin only after Milestone 3 passes. It is independently accepted when the shell reloads once into the new graph, first-open focus and popup dismissal pass, closed idle reports unloaded, an immediate show-then-hide cannot release while a tracked startup read is pending, a same-value brightness or lighting write followed immediately by close remains loaded until completion, and the required observable native menu closes before host release.

### Milestone 5: Merge documentation and record attributable evidence

Do not begin this plan until `.config/quickshell/execplans/ep-001-replace-notification-qtmultimedia-with-pw-play.md` has completed its source and `.config/quickshell/README.md` edits. Re-read the resulting README, then merge control-center lifecycle and diagnostic IPC text without replacing the notification sound text. This serializes the shared file.

Use live reload only for behavior. At a natural start after the media batch but before this lifecycle batch, if one occurs, record the media-only snapshot described by the media plan. At the next natural start after this plan, record the closed control-center snapshot and compare it to that media-only snapshot to attribute the lifecycle delta. If no natural start separates implementations, label the post-change snapshot as combined QtMultimedia plus control-center evidence and do not claim an isolated control-center byte saving.

This milestone is independently accepted when documentation contains both plans' behavior, the full entry-relative suite and lint pass, functional validation is recorded, and natural-start evidence is either separately attributable or explicitly labeled combined.

## Concrete Steps

Run all commands from `/home/m4rw3r`.

Confirm that the media plan is already implemented before touching control-center source:

    grep -n 'pw-play' .config/quickshell/NotificationCenter.qml
    grep -n 'pw-play' .config/quickshell/README.md

Both commands must find the completed media implementation and documentation. If not, stop and execute `.config/quickshell/execplans/ep-001-replace-notification-qtmultimedia-with-pw-play.md` first. Do not merge both plans' README edits in parallel.

Record the full suite at execution entry:

    qmltestrunner -input .config/quickshell/tests -import .config/quickshell

Record the observed passing count as `ENTRY_PASS_COUNT` and require zero failures. Plan-authoring research observed 12 passes, but the execution-time count is authoritative.

Record a contextual live snapshot without restarting:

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

Implement with the following exact auto-reload-safe staging. Do not combine or reorder these stages.

Stage A adds only `.config/quickshell/services/TrackedProcess.qml` and `.config/quickshell/tests/tst_tracked_process.qml`. Run:

    qmllint .config/quickshell/services/TrackedProcess.qml
    qmltestrunner \
      -input .config/quickshell/tests/tst_tracked_process.qml \
      -import .config/quickshell

On a build with loadable Quickshell QML plugins, the dedicated test reports five passes and zero failures. On this statically linked Gentoo package, it reports two harness passes, zero failures, and three explicit plugin-unavailable skips; the same three scenarios must then pass through the temporary in-process IPC harness before existing services adopt the type.

Stage B migrates one existing service file at a time to `TrackedProcess`, running `qmllint` after each save. Then migrate the three panel-owned processes in `.config/quickshell/ControlCenter.qml`. Keep all permanent windows in `.config/quickshell/shell.qml` during this stage. Verify that every unloadable execution now goes through the wrapper:

    grep -R -n '\.exec(' \
      .config/quickshell/ControlCenter.qml \
      .config/quickshell/services/BrightnessService.qml \
      .config/quickshell/services/LightingService.qml \
      .config/quickshell/services/BluetoothService.qml

Inspect every match. Its receiver must be a `TrackedProcess`, never an internal raw child process.

Stage C1 edits only `.config/quickshell/ControlCenter.qml`: add nullable `persistentState`, private fallback state, read-only views, and explicit setter functions. Do not use `required` yet. Lint and inspect the journal before proceeding.

Stage C2 performs one `.config/quickshell/shell.qml` edit that adds `controlCenterState` and binds `persistentState: controlCenterState` on the still-permanent `ControlCenter` instance. Lint the shell and verify the reload.

Stage C3 edits `.config/quickshell/ControlCenter.qml` again: make `persistentState` required and remove the fallback. At this point every current construction already binds it. Verify:

    grep -R -n 'ControlCenter {' .config/quickshell --include='*.qml'
    grep -R -n 'persistentState:' .config/quickshell --include='*.qml'

Every currently instantiated `ControlCenter` construction must have a corresponding binding before the required declaration is saved.

Stage D implements and validates the `QsMenuAnchor` prototype in `.config/quickshell/TrayRail.qml` while the current permanent hosts remain. Proceed to Stage E only after recording a passing observable open-and-close lifecycle. If the gate fails or cannot be exercised, restore the original menu call if needed, record the blocked result, leave the permanent control-center graph intact, and stop.

Stage E creates and lints the unused `.config/quickshell/ControlCenterHost.qml`. Only after it succeeds, make one atomic `.config/quickshell/shell.qml` edit that removes the old window block and inserts the complete loader construction. Do not save an intermediate duplicate or empty host graph.

After process, service, and state edits, run:

    qmllint \
      .config/quickshell/services/TrackedProcess.qml \
      .config/quickshell/services/BrightnessService.qml \
      .config/quickshell/services/LightingService.qml \
      .config/quickshell/services/BluetoothService.qml \
      .config/quickshell/services/WifiService.qml \
      .config/quickshell/ControlCenter.qml

After `.config/quickshell/ControlCenter.qml` and `.config/quickshell/ControlCenterHost.qml` are complete, run:

    qmllint \
      .config/quickshell/ControlCenter.qml \
      .config/quickshell/ControlCenterHost.qml \
      .config/quickshell/ui/controls/FocusPopup.qml \
      .config/quickshell/TrayRail.qml \
      .config/quickshell/TrayStateController.qml

After switching `.config/quickshell/shell.qml`, run the complete static validation:

    qmllint \
      .config/quickshell/shell.qml \
      .config/quickshell/ControlCenter.qml \
      .config/quickshell/ControlCenterHost.qml \
      .config/quickshell/TrayRail.qml \
      .config/quickshell/TrayStateController.qml \
      .config/quickshell/services/BrightnessService.qml \
      .config/quickshell/services/LightingService.qml \
      .config/quickshell/services/BluetoothService.qml \
      .config/quickshell/services/WifiService.qml \
      .config/quickshell/services/TrackedProcess.qml \
      .config/quickshell/ui/controls/FocusPopup.qml

The command must exit zero. The only expected warnings are the three pre-existing warnings for `.config/quickshell/services/BluetoothService.qml`, `.config/quickshell/services/WifiService.qml`, and `.config/quickshell/ui/controls/FocusPopup.qml`. New warnings are failures.

Run the full suite:

    qmltestrunner -input .config/quickshell/tests -import .config/quickshell

Expect zero failures. A build with loadable Quickshell QML plugins has at least `ENTRY_PASS_COUNT + 5` passes. This static-plugin package has `ENTRY_PASS_COUNT + 2` passes and three explicit skips from the same test case; acceptance additionally requires the recorded in-process production gate for same-turn coalescing, failed-start uniqueness, and running-child replacement.

Inspect recent reload output:

    journalctl --user -u quickshell.service --since "10 minutes ago" --no-pager

There must be no new QML parse failure, missing required property, null dereference, or failed configuration load.

Confirm diagnostic registration:

    qs ipc show
    qs ipc call ui controlCenterLoaded
    qs ipc call ui controlCenterPendingOperations

With the panel closed and no command draining, the final two commands must print `false` and `0`.

Exercise the critical startup race by opening and closing with no delay:

    qs ipc call ui showControlCenter
    qs ipc call ui hideControlCenter
    qs ipc call ui controlCenterLoaded
    qs ipc call ui controlCenterPendingOperations
    sleep 1
    qs ipc call ui controlCenterLoaded

If startup reads are still pending at the first query, the host must report `true` and a positive count; after they settle it must report `false`. If this machine completes every read before the first query, an immediate `false` and `0` is acceptable only because `.config/quickshell/tests/tst_tracked_process.qml` independently proves the pre-start race. There must be no killed-process warning or missing refresh callback.

Exercise a safe write-and-close race. Record current brightness without changing it:

    brightnessctl -m

Open the panel, move the brightness slider away and back to the recorded current percentage, release it to start the write process, and immediately invoke:

    qs ipc call ui hideControlCenter
    qs ipc call ui controlCenterLoaded
    qs ipc call ui controlCenterPendingOperations

The window must hide immediately. If the write or its follow-up read is still pending, the host remains loaded with a positive count; it unloads only after both finish. Re-read `brightnessctl -m` and confirm the final value equals the recorded value.

When lighting is available, repeat by selecting the already-active lighting level and immediately closing. This is an idempotent `z13ctl` write and delayed reread. The same retention behavior must hold. These brightness and lighting operations, plus the `/usr/bin/sleep` unit tests, are the mandatory process-race coverage.

Physical keyboard recovery is not mandatory validation. It temporarily unbinds USB keyboard devices and must not be used as routine lifecycle proof. If an operator explicitly opts in, first provide a tested backup input path such as an external keyboard, remote shell, or second logged-in terminal, confirm the recovery helper and passwordless privilege path, and be prepared to run the helper again from that backup. Record the opt-in and outcome; never make successful keyboard rebind a completion gate.

After all safe operations settle, expected diagnostics are:

    false
    0

Repeat open and close twenty times:

    for iteration in $(seq 1 20); do
      qs ipc call ui showControlCenter
      sleep 0.2
      qs ipc call ui hideControlCenter
      sleep 0.2
    done
    qs ipc call ui controlCenterLoaded
    systemctl --user is-active quickshell.service

Expected final output includes:

    false
    active

Test focus and popup ordering manually. Open the panel and confirm keyboard navigation works immediately on the first open after `controlCenterLoaded()` was false. Open each of power, output, Wi-Fi, Bluetooth, profile, lighting when available, and notifications. For each popup, the first outside click or Escape closes only the popup; a second outside click or Escape closes the panel. No click may both dismiss a popup and close the panel.

Create notification history for persistence testing:

    notify-send -a "ExecPlan" "Control-center state test" "Expand this notification group."
    notify-send -a "ExecPlan" "Control-center state test" "The group should survive panel close."

Open notifications, expand the group, close the panel, wait for `controlCenterLoaded()` to return false, reopen notifications, and confirm the group remains expanded. Confirm that an open Wi-Fi password prompt, pending power confirmation, selected popup section, and typed password do not survive close.

Test tray behavior:

    qs ipc call tray peek
    qs ipc call ui showControlCenter
    qs ipc call ui hideControlCenter
    qs ipc call tray open
    qs ipc call ui showControlCenter
    qs ipc call ui hideControlCenter
    qs ipc call tray close

The forced peek must appear as a companion while the control center is open. A user-pinned expanded tray must remain expanded as the standalone top-right tray after the control center closes. A tray opened only from the control-center button must collapse to attention peek or hidden on close.

While the companion tray is visible, open real tray menus and observe the mandatory `QsMenuAnchor` gate described in Milestone 3. Close the control center while a menu is open. `closeNativeMenu()` must run while its parent is visible, the menu must emit `closed` or become not visible, both parent windows must then hide, and only the double-deferred recheck may release the host. Reopen the standalone tray and verify the item still works. If any menu behavior or closure observation fails, the implementation is incomplete: do not install or retain the demand-loaded host until an observable closable menu path passes.

Test session-action forwarding with the non-destructive Lock entry. Activate Lock from the power popup. The panel must close, the control-center host must unload, and the persistent `SessionActionController` must still start the lock command. Do not invoke restart, shutdown, or logout merely for validation; they use the same forwarding path.

Open Wi-Fi, initiate a scan, then close the panel immediately. After unload, reopen Wi-Fi and verify it is not stuck indefinitely in “Refreshing” or scanning state. Repeat for Bluetooth discovery and verify discovery is stopped on close.

Inspect the final source ownership:

    grep -n -E 'controlCenterBackdropWindow|controlCenterWindow|companionTray|ControlCenter \{' \
      .config/quickshell/shell.qml
    grep -n -E 'controlCenter\.' .config/quickshell/shell.qml
    grep -n -E 'controlCenterBackdropWindow|controlCenterWindow|companionTray|ControlCenter \{' \
      .config/quickshell/ControlCenterHost.qml
    grep -R -n 'readonly property bool readyToUnload' \
      .config/quickshell/ControlCenter.qml \
      .config/quickshell/services/BrightnessService.qml \
      .config/quickshell/services/LightingService.qml \
      .config/quickshell/services/BluetoothService.qml \
      .config/quickshell/services/WifiService.qml
    grep -R -n 'TrackedProcess' \
      .config/quickshell/ControlCenter.qml \
      .config/quickshell/services

`.config/quickshell/shell.qml` must contain no permanent control-center window, companion tray, or internal `controlCenter.` dereference. Its only `ControlCenterHost` construction is inside `controlCenterLoader`. `.config/quickshell/ControlCenterHost.qml` must own both windows, the companion tray, and `ControlCenter`. Every listed service and `ControlCenter` must expose readiness.

Inspect the intended diff:

    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff -- \
      ".config/quickshell/shell.qml" \
      ".config/quickshell/ControlCenter.qml" \
      ".config/quickshell/ControlCenterHost.qml" \
      ".config/quickshell/services/BrightnessService.qml" \
      ".config/quickshell/services/LightingService.qml" \
      ".config/quickshell/services/BluetoothService.qml" \
      ".config/quickshell/services/WifiService.qml" \
      ".config/quickshell/services/TrackedProcess.qml" \
      ".config/quickshell/TrayRail.qml" \
      ".config/quickshell/tests/tst_tracked_process.qml" \
      ".config/quickshell/README.md"

Do not commit unless explicitly requested.

For the next natural-start memory protocol, wait two minutes without opening the control center, verify it is not loaded, and record:

    qs ipc call ui controlCenterLoaded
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

The first output must be `false`.

Run the standard workload: open the panel, exercise every popup, scroll Wi-Fi, Bluetooth, output, and notification lists, toggle the companion tray, then close. Repeat ten times, wait one minute, and record:

    qs ipc call ui controlCenterLoaded
    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    systemctl --user show quickshell.service \
      -p MemoryCurrent \
      -p MemoryPeak \
      -p MemorySwapCurrent \
      -p TasksCurrent
    grep -E '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
    grep -E '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"

Record cold closed PSS, post-workload PSS, private anonymous memory, peak memory, and task count separately.

If a media-only natural-start snapshot was captured after the prerequisite plan, compare this result to it and label the delta control-center lifecycle evidence. If no natural start separated the batches, label both cold and post-workload values combined QtMultimedia plus control-center evidence. Do not infer separate byte savings from a combined run.

## Validation and Acceptance

The closed idle lifecycle is accepted when `qs ipc call ui controlCenterLoaded` returns `false` before first open, `true` while open, and `false` again after close and command settlement. Merely hiding windows does not satisfy this requirement.

Opening through `ui.toggleControlCenter()`, `ui.showControlCenter()`, or an external compositor binding that calls one of those methods must preserve overlay exclusivity. Closing through `ui.toggleControlCenter()` while open, `ui.hideControlCenter()`, Escape or session-action `closeRequested`, either backdrop, `openGallery()`, or `beginLauncherOverlay()` must execute host close preparation before changing away from the control-center overlay. Tray interactions are not control-center open or close routes.

First-open focus must work after the graph was absent. Escape and backdrop clicks must dismiss one nested layer at a time. A compositor-dismissed `FocusPopup` must not cause the panel to close in the same click.

Notification group expansion and deferred command completion messages must survive unload and reconstruction. Wi-Fi password text, current section, confirmation state, staged slider values, and loading/service snapshots must not persist; they must reset or refresh from hardware.

The companion tray must appear beside the panel, use `controlCenterWindow` as the native-menu parent, and disappear with the host. `TrayStateController` must preserve attention, forced peek, expansion, and user-pinned intent so the standalone tray resumes correctly.

Every tracked `exec()` must install the latest queued intent and make `pending` true synchronously before the raw process can start. Two calls in the same event-loop turn must supersede the first before launch and run only the second. Replacing an already-started child must terminate and settle that active generation before starting the queued generation, keep `pending` true throughout, and suppress stale exit, output-processing, and failed-start callbacks. A latest-intent failed start must emit exactly one generation-matched `startFailed`, report an operation-specific error, and eventually permit release. Immediate close must hide both windows but retain the host until active and queued intents, child processes, chained reads, and timers settle.

Native tray-menu acceptance requires the `QsMenuAnchor` compatibility gate to pass. Close is requested while the parent is visible, menu visibility becomes false through an observable signal or property, both parent windows hide, and two event-loop rechecks occur before release. An unobservable `SystemTrayItem.display()` lifecycle, a permanent retained-host blocker, or a guessed timeout cannot satisfy this plan. If no observable closable path passes, completion and all loader work remain blocked.

Lock must still run after the host is destroyed, proving the deferred session callback belongs to the persistent shell. Destructive session actions need no live acceptance invocation because they use the same dispatch function.

Wi-Fi scanning and Bluetooth discovery must stop on normal close and on forced object destruction during reload. No stale scanner/discovery state may depend on a timer inside an unloaded object.

Lint must exit zero with no new warnings. The full QML suite must report zero failures. Loadable-plugin builds report at least `ENTRY_PASS_COUNT + 5` passes; this static-plugin package reports `ENTRY_PASS_COUNT + 2` passes and three explicit tracker skips backed by the in-process gate. The authoring baseline was 12 but is not globally fixed. The Quickshell service must remain active throughout, and no manual restart is allowed.

Clean-start acceptance requires a naturally started process, two minutes of closed idle time, `controlCenterLoaded() == false`, and recorded PSS/private-anonymous evidence. Post-open RSS need not immediately return to cold values because allocator and graphics caches may retain pages; that does not invalidate verified graph destruction. Evidence is attributed to control-center lifecycle only when compared against a media-only clean snapshot; otherwise it is explicitly labeled combined.

## Idempotence and Recovery

The architecture is idempotent when there is exactly one `controlCenterState`, one `controlCenterLoader`, one `ControlCenterHost` construction, one `.config/quickshell/services/TrackedProcess.qml`, and one copy of each control-center window. Reapplying the plan must not leave the old permanent windows in `.config/quickshell/shell.qml`.

All close preparation functions must tolerate repeated calls. `stopScan()`, `stopDiscovery()`, and `closeNativeMenu()` must be safe when there is nothing to stop. Timer stops and transient-state resets must also be repeatable. `TrackedProcess` must clear an active record before emitting its terminal signal and ignore later raw terminal notifications when no matching active record exists. Repeated failed-start, exit, or pump requests therefore cannot complete a queued replacement or duplicate a callback. `pending` is derived from active-or-queued record presence rather than a decrementing counter.

Persistent state recovery must preserve copy semantics. Re-running synchronization may replace `expandedNotificationGroups` with an equivalent fresh object, but must never mutate the stored object in place or copy default local values back over the shell store. A partial staging revision must retain the nullable fallback until the current shell construction binds the external object.

If a partial edit causes auto-reload failure, the last valid Quickshell revision should remain running. Run the relevant `qmllint` command and inspect `journalctl --user -u quickshell.service --since "10 minutes ago" --no-pager`. Repair the invalid file without restarting Quickshell.

If `controlCenterLoaded()` remains true after close, inspect direct children:

    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    ps --ppid "$pid" -o pid=,etime=,args=

If a known command is present, allow it to complete and query again. Reopen the panel to view any persisted completion error. Do not add a timeout that kills the command.

If no child exists but the host remains loaded, reopen and close the panel once, inspect the journal for binding or callback errors, and verify each `readyToUnload` term. A stale busy flag is a defect to fix, not a reason to force `controlCenterKeepAlive` false.

If the `QsMenuAnchor` compatibility gate fails or cannot be tested, do not proceed to `ControlCenterHost` or `LazyLoader`. Restore the original `SystemTrayItem.display()` call if the prototype left the still-permanent tray unusable, record the evidence and blocked status in this living plan, and leave closed-idle unloading unclaimed. Resume only after revising and proving an observable, explicitly closable menu lifecycle.

A natural service stop or configuration reload may still destroy old-revision processes because the entire shell tree is replaced. Do not edit or trigger reload while intentionally testing a command. The guarantee in this plan applies to ordinary panel close, not arbitrary process replacement during source reload.

Keyboard recovery remains an opt-in operational action, not a validation requirement. If it is invoked, establish backup input or remote-shell access first because the helper unbinds physical USB keyboard functions. Never perform it when the detachable keyboard is the only recovery path.

If Wi-Fi or Bluetooth remains in scanning mode after a failed reload, reopen the control center and close the relevant section, or use the existing UI toggle to stop discovery. Repair and lint the destruction handler before continuing.

If rollback is required, restore the permanent window block and original shell dismissal references in `.config/quickshell/shell.qml`, remove `.config/quickshell/ControlCenterHost.qml` usage and lifecycle IPC, then restore the original session-action callback in `.config/quickshell/ControlCenter.qml`. Keep service cleanup functions if they remain independently useful. Perform rollback through explicit edits, not destructive Git reset or checkout commands.

Do not interpret hot-reload memory as the final outcome. Quickshell's reloadable windows and the process allocator can retain state or pages across revisions. Leave clean-start measurements pending until the next natural start.

## Artifacts and Notes

Research baseline on 2026-07-14:

    Quickshell 0.3.0, revision 59e9c47b0eb48a9e4bcf9631fa062ee939bd2e83
    Qt and qmllint 6.11.1
    Plan-authoring QML baseline: 12 passed, 0 failed
    Existing lint: exit 0 with three known warnings
    Current control-center graph: permanently constructed at .config/quickshell/shell.qml:323-423
    Current panel services: .config/quickshell/ControlCenter.qml:808-835
    Current panel processes and collectors: .config/quickshell/ControlCenter.qml:837-895
    Current popup graph: .config/quickshell/ControlCenter.qml:1324-1517

Implementation entry on 2026-07-17:

    ENTRY_PASS_COUNT=12; 0 failed
    MainPID=35122; ActiveEnterTimestamp=Fri 2026-07-17 15:49:29 CEST
    MemoryCurrent=96993280; MemoryPeak=116633600; TasksCurrent=26
    VmRSS=222096 kB; PSS=140527 kB; Pss_Anon=86308 kB; Swap=0

Tracked-process in-process gate:

    same-turn valid replacement: superseded(1), started(2), exited(2, 0)
    same-turn failed replacement: superseded(3), startFailed(4), no duplicate terminal event
    running-child replacement: started(5), superseded(5), started(6), exited(6, 0)
    pending was true immediately after every exec and never became false between generations 5 and 6

Native-menu compatibility gate:

    available item: 1Password_status_icon_1; hasMenu=true; onlyMenu=false
    open: nativeMenuOpen=true, parentVisible=true, opened observed
    Escape and outside click: nativeMenuOpen=false, closed observed
    explicit close: open=true,parentVisible=true -> open=false,closed+1,parentVisible=true
    control-center close: open=true,parentVisible=true -> open=false,closed+1,parentVisible=false
    screenshot: /tmp/opencode/tray-menu-gate.png

Final live lifecycle evidence:

    closed idle: controlCenterLoaded=false; controlCenterPendingOperations=0
    first open: loaded=true; first Escape focused and closed; final false/0
    all seven popups: first Escape section="" with panel open; second Escape unloaded
    20 open/close cycles: false; 0; quickshell.service=active
    notification expansion: {"app:ExecPlan":true} before close and after reconstruction
    deferred session probe: host=false/0; persistent controller received the expected unknown-action error
    brightness write-and-close: {"loaded":true,"pending":1}; final 41%; then false/0
    lighting write-and-close: {"loaded":true,"pending":1}; then true/0 during delayed reread; then false/0
    Bluetooth sustained scan: discovering=true for 3 seconds with one live /usr/bin/bluetoothctl child
    Bluetooth start-and-close: {"loaded":true,"pending":1}; retained through client exit; then false/0
    Wi-Fi and Bluetooth after reconstruction: scanning=false; discovering=false

Final static validation:

    qmllint: exit 0; only the three pre-existing property-shadow warnings
    qmltestrunner: 14 passed, 0 failed, 3 skipped, 0 blacklisted
    skipped tracker functions: static Quickshell plugin unavailable to qmltestrunner; in-process gate passed
    git diff --check: exit 0

The current live contextual snapshot observed approximately 149.9 MiB PSS and 91.3 MiB PSS anonymous memory after about 35 minutes of service uptime. It is not a clean baseline and must not be compared directly to the future cold result.

At implementation entry, append `ENTRY_PASS_COUNT`. After Milestone 1, append the dedicated tracked-process transcript, including generation sequences for both same-turn tests and the running-child replacement test. Before Milestone 4, append the successful `QsMenuAnchor` open, explicit-close, visibility, and `closed`-signal gate result. A failed or untestable result must instead be recorded as a blocker and Milestone 4 must not begin.

Quickshell `LazyLoader` semantics used here are: `active: true` synchronously completes loading; `active: false` destroys the owned item; `loading` and `activeAsync` are asynchronous alternatives; and reloads load synchronously for object reuse. These facts were verified against `https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/LazyLoader/`.

`PopupWindow.grabFocus: true` causes outside dismissal by changing `visible` to false. `.config/quickshell/ui/controls/FocusPopup.qml` converts that change into its `dismissed(section)` signal when `open` is still true. These facts were verified against the current source and `https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/PopupWindow/`.

Quickshell `QsMenuAnchor` exposes `visible`, `open()`, `close()`, `opened`, and `closed`; these facts were verified against `https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/QsMenuAnchor/`. Quickshell's `Process` failed-start, normal-exit, and replacement ordering was verified against the 0.3 implementation of `src/io/process.cpp`: `exec()` requests termination before changing the stored command, but the old child remains the owned process until its asynchronous terminal callback.

The next natural-start cold and post-workload memory snapshots remain pending and must be appended without restarting Quickshell manually.

## Interfaces and Dependencies

Create `.config/quickshell/ControlCenterHost.qml` with this public contract:

    required property bool panelOpen
    required property var audioSink
    required property var notificationCenter
    required property var sessionActions
    required property var trayState
    required property var persistentState

    readonly property int pendingOperationCount
    readonly property bool readyToUnload

    signal closeRequested()
    signal sessionActionRequested(string action)
    signal releaseRequested()

    function dismissBackdrop(): void
    function prepareForClose(): void
    function requestFocus(): void
    function requestReleaseWhenReady(): void

`.config/quickshell/ControlCenterHost.qml` must own:

    PanelWindow controlCenterBackdropWindow
    PanelWindow controlCenterWindow
    TrayRail companionTray
    ControlCenter controlCenter

`.config/quickshell/ControlCenter.qml` must add:

    required property var persistentState
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    signal sessionActionRequested(string action)
    function beginOpen(): void
    function prepareForClose(): void
    function setExpandedNotificationGroups(var nextState): void
    function setPowerProfileError(string message): void
    function setOnScreenKeyboardResult(string message, bool failed): void
    function setKeyboardRecoveryResult(string message, bool failed): void

Each panel service beneath `.config/quickshell/services/` must add:

    readonly property bool readyToUnload

`.config/quickshell/services/WifiService.qml` must additionally add:

    function stopScan(): void

`.config/quickshell/services/TrackedProcess.qml` must expose:

    readonly property bool pending
    readonly property bool running
    readonly property var processId
    property alias stdinEnabled
    signal started(int generation)
    signal exited(int generation, int exitCode, var exitStatus)
    signal startFailed(int generation)
    signal superseded(int generation)
    function exec(var command): int
    function write(string data): void

Its private state must contain one monotonically increasing generation source, one immutable active `{ generation, command }` record, one immutable latest queued record, an `activeSuperseded` flag, and a guarded deferred pump. No raw child event may read the newest generation as its identity; it may act only on the active record installed when that child was launched.

`.config/quickshell/TrayRail.qml` must expose:

    readonly property bool nativeMenuOpen
    property bool nativeMenuClosePending
    function closeNativeMenu(): void

`.config/quickshell/ControlCenter.qml` must consider the host unsafe to unload while any panel process, commit timer, refresh timer, service operation, or required follow-up read is active.

`.config/quickshell/shell.qml` must retain:

    property bool controlCenterKeepAlive
    QtObject controlCenterState
    LazyLoader controlCenterLoader
    function runControlCenterSessionAction(action): void

The `ui` IPC target in `.config/quickshell/shell.qml` must expose:

    function toggleControlCenter(): void
    function showControlCenter(): void
    function hideControlCenter(): void
    function controlCenterLoaded(): bool
    function controlCenterPendingOperations(): int

The persistent dependencies passed into each new host are `volumeOverlayController.trackedSink`, `notifications`, `sessionActions`, `trayState`, and `controlCenterState`. No panel-only service may move into `.config/quickshell/shell.qml`.

The implementation depends on Quickshell 0.3.0 `LazyLoader` and `Scope`, Qt Quick, layer-shell windows, PipeWire, UPower, Networking, Bluetooth, SystemTray, `brightnessctl`, `z13ctl`, `rfkill`, `bluetoothctl`, `systemctl`, and the existing keyboard recovery helper. `bluetoothctl` is already supplied by the installed BlueZ package, so this adds no package dependency.

Revision note (2026-07-14, OpenCode): Initial self-contained draft based on the complete current `.config/quickshell/` ownership graph and installed Quickshell APIs. The design resolves loader type and synchrony, shell dereference safety, popup focus and dismissal, companion tray ownership, command draining, session-action callback ownership, scan cleanup, persistent versus reset state, live-reload limitations, diagnostics, recovery, and clean-start memory measurement.

Revision note (2026-07-14, OpenCode): Corrected process readiness with synchronous generation tracking and failed-start handling; made persistent-state introduction safe across every auto-reload stage; specified one-way state setters and JavaScript object copies; replaced mandatory keyboard rebind testing with safe tracked-process, brightness, and lighting races; merged host and loader into one independently verifiable transition; added a gated `QsMenuAnchor` lifecycle with a non-clearing legacy release blocker; serialized this work after the media plan and its README merge; corrected `qs ipc show` and actual open/close routes; and made test and memory evidence relative and attribution-safe.

Revision note (2026-07-14, OpenCode): Replaced the flawed newest-generation process association with a serialized latest-intent tracker that defers launch, coalesces same-turn requests, terminates and settles an active child before starting its replacement, generation-tags all terminal signals, suppresses superseded callbacks, and guards duplicate failed-start completion; expanded the three dedicated tests to prove same-turn pre-start replacement and running-child replacement. Removed the accepted permanent native-menu release blocker: an observable explicitly closable `QsMenuAnchor` lifecycle is now a hard gate, and failure or inability to validate it leaves this plan blocked before any demand-loaded host is installed.

Revision note (2026-07-17, OpenCode): Recorded the execution baseline and process snapshot, implemented `TrackedProcess`, and documented the installed static-plugin limitation that prevents standalone Qt Quick Test from loading Quickshell types. Preserved the reusable test file and substituted an equivalent temporary in-process harness for this machine's execution evidence.

Revision note (2026-07-17, OpenCode): Completed the drainable permanent-panel milestone and passed the native-menu gate with the only available real tray item. Recorded unavailable second-item, only-menu, and submenu forms explicitly rather than manufacturing synthetic compatibility evidence.

Revision note (2026-07-17, OpenCode): Completed the host/loader transition, documentation, and live acceptance; updated static-plugin test expectations; and corrected asynchronous Bluetooth cleanup after two reviews by retaining one sender-owned `bluetoothctl` discovery session through same-client stop and exit.
