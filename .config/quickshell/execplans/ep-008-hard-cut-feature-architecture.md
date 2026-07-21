# EP-008: Hard-cut Quickshell into a feature-owned architecture

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this refactor, the shell must behave exactly as it does before the refactor, but a contributor should be able to find each feature's controller, concrete Wayland surface, presentation, policies, and machine-specific services together. The root `shell.qml` will become a composition root rather than an owner of unrelated window implementations. Shared process and model infrastructure will live under `core/`; reusable visual primitives, controls, and patterns will remain under `ui/`; and gallery-only examples will no longer appear to be production UI APIs.

The change is a large hard cut. There is no supported mixed old/new architecture and no compatibility layer for internal QML type names or paths. New target files may be prepared while the current entrypoints still use the old graph, but the entrypoint switch, removal of all `qmldir` files, test import updates, and removal of obsolete source files must land as one batch. IPC targets and user-visible behavior remain compatible.

Someone can see the result by opening the control center, launcher, tray, volume overlay, notification toasts, and standalone gallery exactly as before, while inspecting the source tree and finding those implementations under `features/<feature>/`. Automated acceptance requires clean `qmllint`, zero QML test failures, no obsolete manifests or imports, and no new runtime QML diagnostics. Final acceptance also requires the user to complete the manual checklist in this plan; the executing agent must ask for that validation rather than claiming it on the user's behalf.

## Progress

- [x] (2026-07-20T15:55:57Z) Reviewed every production QML and JavaScript file, current imports, tests, lifecycle documentation, completed ExecPlans, and Caelestia Shell's feature-oriented structure.
- [x] (2026-07-20T15:55:57Z) Recorded the pre-change automated baseline: `qmllint` exited with no output and `qmltestrunner -input tests -o -,txt` reported 42 passed, 0 failed, and 5 expected plugin-dependent skips.
- [x] (2026-07-20T15:55:57Z) Resolved target directory ownership, concrete surface ownership, no-`qmldir` import policy, control-center and notification boundaries, finite versus interactive process handling, Wi-Fi projection separation, theme enums, and manual acceptance scope.
- [x] (2026-07-20T19:09:17Z) Revised the runbook after a second executability review to preserve tray intent across attention changes, make closed notifications deadline-inert, centralize session-action metadata, stage test subjects with their tests, and replace timing-sensitive or incomplete validation gates.
- [x] (2026-07-20T19:21:14Z) Captured the implementation-start source/tool/static-test baseline and pre-cut archive without restarting Quickshell; Git metadata and the live user session are not mounted in the execution sandbox, so status/diff, IPC, Niri surfaces, and journal evidence are explicitly deferred to the user/session environment.
- [x] (2026-07-20T19:33:00Z) Added the required focused characterization tests and pure policies for section navigation, notification deadlines/store immutability, launcher paging, tray transitions, action sanitization, theme enums, and finite commands.
- [x] (2026-07-20T19:45:00Z) Added `core/processes/TrackedCommand.qml`, retained `TrackedProcess.qml` only for interactive Bluetooth discovery, retained raw `Process` only for launcher OSK, and migrated every finite owner.
- [x] (2026-07-20T20:05:00Z) Converted closed visual style selectors to component-owned scoped enums and updated every in-tree consumer without a string compatibility adapter.
- [x] (2026-07-20T20:03:00Z) Built the complete target feature tree, including the separate Wi-Fi model projection and gallery-only components.
- [x] (2026-07-20T20:03:00Z) Decomposed `ControlCenter.qml` into its retained facade, typed controllers, panel, resident state, popup components, and two concrete surfaces while retaining close/drain ordering.
- [x] (2026-07-20T19:52:00Z) Decomposed notifications into a resident facade, live source, immutable snapshot store, one deadline controller, activation and sound controllers, and concrete toast surface.
- [x] (2026-07-20T20:03:00Z) Separated tray registry/state/presentation, centralized launcher paging, and moved session, volume, launcher, gallery, and tray concrete surfaces into their owners.
- [x] (2026-07-20T20:08:00Z) Performed the atomic hard cut: switched both entrypoints and tests, removed all obsolete production files and every `qmldir`, and updated current documentation.
- [ ] Run all static, focused, full-suite, IPC, surface, persistence, and journal validation without restarting Quickshell. Static lint, residual ledgers, focused tests, and two aggregate runs pass; IPC, Niri surfaces, resident probes, theme persistence, and journal checks are blocked because the execution sandbox has no live user session.
- [ ] Ask the user to perform the manual validation checklist and record their result.
- [x] (2026-07-20T20:15:00Z) Updated this plan's living sections and `execplans/README.md` to Code complete with static evidence and explicit live-session/manual blockers.
- [x] (2026-07-21T09:29:44Z) Corrected the post-cut battery boundary by moving UPower parsing from `ControlCenterPanel.qml` into a dedicated typed controller; 104-file lint and the aggregate suite pass, and the running service accepted the reload without new QML diagnostics.
- [x] (2026-07-21T09:39:36Z) Corrected notification-history policy ownership by moving control-center branch and expansion-state policy out of the notifications feature; 104-file lint and the aggregate suite pass.

## Surprises & Discoveries

- Observation: the installed Gentoo package statically embeds Quickshell's QML plugins, so plain `qmltestrunner` cannot instantiate several production components.
  Evidence: the 2026-07-20 baseline reported five explicit skips: three in `TrackedProcess` and two in `VolumeOverlay`, all caused by the unavailable `quickshell-coreplugin`. Pure JavaScript policy tests passed normally. New plugin-dependent tests must also skip explicitly, while equivalent behavior is exercised in the already-running shell where practical.

- Observation: removing every source `qmldir` is supported by Quickshell's configuration import mechanism, but stock Qt tools cannot resolve Quickshell's virtual `qs.*` root by themselves.
  Evidence: Quickshell 0.3 documents `import qs.<path>` as a root-relative module import, automatically discovers uppercase QML filenames, and recognizes `pragma Singleton` with a Quickshell `Singleton` root. A direct `qmllint -I .` probe against `import qs.theme` reports a failed import because the ordinary Qt tool has no Quickshell import interceptor. This plan therefore adds `scripts/with-qml-modules`, which creates a temporary out-of-tree `qs/` mirror with generated lint-only manifests, exports it through `QML_IMPORT_PATH`, runs the requested Qt tool, and removes the mirror. Qt 6.11.1 prints the informational line `Using import directories passed from environment variable "QML_IMPORT_PATH": ...` whenever `qmllint -E` consumes that path; that exact banner is permitted, but every other diagnostic remains actionable. No source manifest is retained.

- Observation: the current root test directory is useful architecture rather than misplaced feature code.
  Evidence: `qmltestrunner -input tests -o -,txt` discovers the complete suite in one invocation and produces one baseline. This plan keeps tests under `tests/` even though production code moves by feature.

- Observation: four visual types are gallery-only despite living in shared UI directories.
  Evidence: `Menu.qml`, `Toggle.qml`, `QuickTileMenuPanel.qml`, and `QuickToggleTile.qml` are referenced only by `WidgetGallery.qml`. They move to `features/gallery/` and receive gallery-qualified filenames. `MenuItem.qml` remains shared because the control center uses it, and `PopoverMenuAction.qml` remains separate because its appearance and interaction differ materially.

- Observation: `NotificationCenter.qml` currently calls plain JavaScript records “snapshots” while retaining the live `Notification` QObject in `entry.notification`.
  Evidence: `snapshot()` stores the object, action rendering reads `entry.notification.actions`, and close paths mutate `entry.notification` and `entry.live` in place. The target snapshot contains only plain values and action descriptors; live objects move behind a UID-indexed live source.

- Observation: the work tree was already dirty before this plan was authored.
  Evidence: status included existing changes to `AGENTS.md`, `README.md`, and `execplans/README.md`, plus untracked current-state images, gallery files, and documentation. An implementer must preserve those changes and must not use destructive reset or checkout commands.

- Observation: the implementation harness mounts only `/home/m4rw3r/.config/quickshell`, with `HOME=/home/agent`, no `/home/m4rw3r/.cfg`, no `/run/user/1000`, and no Niri socket.
  Evidence: the prescribed Git commands fail because the bare repository is absent; `qs ipc` cannot find/connect to the live configuration; and `niri msg -j layers` reports that `NIRI_SOCKET` is unset. Qt tools remain available at `/usr/lib64/qt6/bin`. Source/static work can proceed, but Git, IPC, surface, resident-harness, and journal gates require the real user-session environment and cannot be fabricated here.

- Observation: the runbook's literal Zsh wrapper cannot assign to `status`, because `status` is a read-only special parameter in the installed Zsh; additionally, Qt 6.11.1 emits its permitted `QML_IMPORT_PATH` banner once per linted file rather than once per invocation.
  Evidence: the first wrapper probe failed at `status=$?` with `read-only variable: status`; after renaming the local to `child_status`, the wrapper propagated child failures correctly. The final 103-file lint emitted 103 informational banners and zero diagnostics. `scripts/check` filters only that exact banner text and rejects every other line.

- Observation: Quickshell exposes the UPower display-device percentage as a normalized fraction rather than the DBus service's zero-to-one-hundred value.
  Evidence: the installed `UPowerDevice` QML type declares `percentage` as a `double`, and Quickshell's `PowerPercentage` DBus transform multiplies the wire value by `0.01`. `ControlCenterBatteryController.qml` therefore clamps the value to zero through one before formatting it as an integer percentage.

## Decision Log

- Decision: this is a strict behavior-preserving refactor.
  Rationale: focus, animation, notification protocol behavior, command ordering, tray native menus, lazy unloading, persistence, and machine integration are already working and include measured constraints. Any desired UX change belongs in a later plan.
  Date/Author: 2026-07-20 / User

- Decision: deliver one large hard-cut batch with no internal compatibility wrappers, duplicate public type aliases, or mixed architecture.
  Rationale: the user explicitly prefers a single migration boundary. Staging unused target files is allowed only to make the final cut safer; it is not a supported intermediate deliverable.
  Date/Author: 2026-07-20 / User

- Decision: use `features/`, `core/`, `ui/`, `theme/`, and `icons/` as the production directory vocabulary.
  Rationale: feature code should be owned by user-visible behavior; only genuinely cross-feature nonvisual infrastructure belongs in `core/`, and the existing UI/theme/icon boundaries are already coherent.
  Date/Author: 2026-07-20 / User

- Decision: preserve the `ui`, `volume`, `tray`, `launcher`, and `theme` IPC targets and their current callable methods and return semantics.
  Rationale: keybindings and scripts are the only requested public compatibility boundary. Internal QML paths and type names may change atomically.
  Date/Author: 2026-07-20 / User

- Decision: delete every `qmldir` and use `qs.*` imports for cross-directory QML types.
  Rationale: Quickshell's root-relative import mechanism is clearer, independent of nesting depth, and automatically discovers uppercase QML files. JavaScript imports continue to name relative files because they are not QML modules.
  Date/Author: 2026-07-20 / User and OpenCode

- Decision: use explicit typed or narrow properties and signals rather than broad controller service locators.
  Rationale: the current popovers can read and mutate almost all of `ControlCenter.qml`. Dedicated controllers and UID-based notification APIs make ownership visible and constrain future coupling. Plain `var` remains valid for immutable JavaScript snapshots, external desktop-entry records, and heterogeneous model rows.
  Date/Author: 2026-07-20 / User

- Decision: preserve current resident and transient object ownership.
  Rationale: prior memory work deliberately keeps notification, tray, volume, launcher-search, and session state resident while unloading control-center and launcher presentation graphs. This plan must not invalidate those measurements or lifecycle safeguards.
  Date/Author: 2026-07-20 / User

- Decision: keep notifications as plain JavaScript snapshots rather than creating one QML object per history entry.
  Rationale: snapshots preserve bounded allocation and virtualized history behavior. The live notification map and watchers become separate resident infrastructure indexed by UID.
  Date/Author: 2026-07-20 / User

- Decision: exactly one resident notification deadline controller owns timeout scheduling.
  Rationale: the current central timer and per-toast delegate timers duplicate authority. Toast delegates will only render state and report suspension; the central controller schedules both toast and protocol expiration deadlines.
  Date/Author: 2026-07-20 / User

- Decision: retain `ControlCenter.qml` as the feature facade and coordinator.
  Rationale: shell and host wiring need one stable boundary. The facade owns transient domain controllers and aggregates unload readiness, while panel layout, section state, popups, and machine domains move out.
  Date/Author: 2026-07-20 / User

- Decision: add `TrackedCommand` for finite commands and retain `TrackedProcess` for interactive processes.
  Rationale: finite commands need owned collectors and immutable completion output; Bluetooth discovery and launcher OSK are sessions that remain alive and accept explicit stop/input behavior. `TrackedCommand` composes the tested replacement semantics of `TrackedProcess` but does not expose stdin.
  Date/Author: 2026-07-20 / User and OpenCode

- Decision: keep machine-specific commands in their owning feature or service.
  Rationale: this is configuration for a controlled machine. A global generic command registry or Caelestia-style C++ configuration plugin would obscure behavior without creating a real portability benefit.
  Date/Author: 2026-07-20 / User

- Decision: preserve `MenuItem` and `PopoverMenuAction` as separate controls.
  Rationale: their layout, visual state, sizing, and interaction are different enough that a common public component would become conditional boilerplate rather than useful reuse.
  Date/Author: 2026-07-20 / User

- Decision: extract Wi-Fi row construction and reactivity into `WifiModelProjection.qml` while retaining `WifiModelPolicy.js` for pure comparison rules.
  Rationale: service operations and projected display rows change for different reasons. The split allows the service to own adapter operations/errors and the projection to own source watchers, coalesced refresh, row reuse, ordering, and publication.
  Date/Author: 2026-07-20 / User

- Decision: convert only closed visual style selector strings to QML enums in this plan.
  Rationale: persisted theme names such as `graphite`, IPC theme arguments, icon names, command values, notification text, and service state are data or compatibility contracts rather than visual selector APIs. Component-owned enums cover `UiText` tone/size, `UiSurface` tone, button variants, icon-button variants, menu-item active style, and quick-tile text tone.
  Date/Author: 2026-07-20 / User and OpenCode

- Decision: also use enums for the newly extracted control-center section and tray mode state machines.
  Rationale: these are not theme selectors, but their extraction creates closed internal APIs whose legal values are already fixed. They are explicit exceptions to the theme-enum scope, remain internal, and never cross IPC or persistence.
  Date/Author: 2026-07-20 / OpenCode

- Decision: do not introduce a shared `PanelWindow` or surface base.
  Rationale: each concrete surface has distinct mapping, focus, mask, namespace, lifetime, and placement behavior. Each moves intact into its owning feature so those differences remain explicit.
  Date/Author: 2026-07-20 / User

- Decision: keep all tests in top-level `tests/`.
  Rationale: production ownership and test execution are separate concerns. One root preserves aggregate discovery, baseline comparison, and simple commands while test filenames identify their feature.
  Date/Author: 2026-07-20 / OpenCode

- Decision: tray attention transitions preserve the complete pre-transition user intent.
  Rationale: `Expanded` alone cannot distinguish a standalone user-pinned tray from a control-center-expanded tray. Passing `userPinned` into the pure transition prevents an attention update from changing whether the tray remains open after the control center closes.
  Date/Author: 2026-07-20 / User and Pi

- Decision: closed notification snapshots are deadline-inert, and deadline policies independently ignore every non-live entry.
  Rationale: clearing deadlines prevents stale state publication, while filtering on `live` makes correctness structural and prevents an overdue closed record from creating a one-millisecond reschedule loop.
  Date/Author: 2026-07-20 / User and Pi

- Decision: `SessionActionController` is the sole owner of session-action metadata and command argv.
  Rationale: confirmation requirements, labels, failure text, and commands must not drift between the resident executor and transient control-center presentation. The power controller consumes canonical descriptors and owns only confirmation state and forwarding.
  Date/Author: 2026-07-20 / User and Pi

- Decision: asynchronous surface acceptance compares immediate mapping and eventual terminal state separately, while source architecture is checked through complete positive and negative ledgers.
  Rationale: a fixed 20 ms process-state snapshot is a scheduler measurement rather than a behavior contract. Immediate unmapping, eventual unload, required target presence, obsolete path absence, root imports, and enum-only selector bindings are independently testable invariants.
  Date/Author: 2026-07-20 / User and Pi

- Decision: use `child_status` instead of the runbook's literal `status` local in `scripts/with-qml-modules`.
  Rationale: `status` is a read-only Zsh special parameter, so the literal implementation cannot execute or propagate a child result. The renamed local is the minimal behavior-preserving correction.
  Date/Author: 2026-07-20 / Pi

- Decision: project UPower display-device state through a dedicated passive `ControlCenterBatteryController` before it reaches `ControlCenterPanel`.
  Rationale: the panel must own presentation rather than parse a global system service. Battery status is independent from power-profile selection, while its read-only bindings have no commands, timers, or unload state that would justify a separate service/controller pair.
  Date/Author: 2026-07-21 / User and OpenCode

- Decision: keep notification-history branch selection and expansion-map policy under `features/controlcenter/`.
  Rationale: both consumers are control-center presentation objects. Moving the single-consumer policy to `core/` would create a false generic abstraction, while exposing it through `NotificationCenter` would make the notification facade own control-center delegate and expansion-state behavior.
  Date/Author: 2026-07-21 / User and OpenCode

## Outcomes & Retrospective

The source hard cut is code complete. Production now consists of the root composition entrypoints, shared `core/`, `theme/`, `icons/`, and enum-backed `ui/`, plus feature-owned graphs under `features/controlcenter`, `gallery`, `launcher`, `notifications`, `session`, `tray`, and `volume`. Every required target exists; every obsolete production path and source `qmldir` is gone; root `shell.qml` contains no `PanelWindow`; and finite versus interactive process ownership matches the plan.

Static acceptance in this sandbox is clean: the generated-module wrapper linted 103 production/test QML files with zero diagnostics, every plugin-independent focused case passed without skips, and two aggregate runs each reported 89 passed, 0 failed, 14 explicit static-plugin skips, and 0 blacklisted. `scripts/check` also passes. The extra skips are the four required `TrackedCommand` cases and five required enum cases; the original three `TrackedProcess` and two volume cases remain for the same embedded-plugin limitation.

The implementation remains **Code complete**, not Implemented. The sandbox cannot reach the already-running shell, Niri socket, user journal, or bare Git work tree, so it cannot honestly supply live-reload/IPC, normalized surface, resident snapshot/enum/command, theme-restoration, journal, Git-integrity, or manual evidence. Those checks and the user's manual report remain open. The only interface-level runbook deviation is the required `status` → `child_status` Zsh-local rename documented above; no compatibility adapter was added.

A post-cut boundary review found that `ControlCenterPanel.qml` still parsed `UPower.displayDevice` directly. The follow-up adds `ControlCenterBatteryController.qml`, passes that typed controller through the facade, and leaves the panel dependent only on derived availability, percentage, charging, summary, and icon values. The 104-file lint passes, the aggregate suite remains 89 passed, 0 failed, and 14 expected plugin skips, and the already-running service loaded the change without a new QML diagnostic.

The same review found that two control-center presentation objects imported `NotificationHistoryPolicy.js` from notification internals. The policy now lives under `features/controlcenter/policies/`, its consumers and focused test use the owning feature path, and the notification feature no longer exposes an implementation-only dependency. The 104-file lint passes and the aggregate suite remains 89 passed, 0 failed, and 14 expected plugin skips.

## Context and Orientation

The home-directory dotfiles work tree is rooted at `/home/m4rw3r`, and this configuration is rooted at `.config/quickshell`. All commands in this plan run from `/home/m4rw3r/.config/quickshell`. Git commands must use `git --git-dir="$HOME/.cfg/" --work-tree="$HOME"`; ordinary `git` does not address this work tree correctly. Quickshell is already running and must not be restarted, stopped, or killed for this refactor.

A feature is a user-visible shell capability such as notifications or the launcher. A concrete surface is a real `PanelWindow` with layer-shell anchors, focus, mask, namespace, and mapping behavior. A composition root creates long-lived feature objects and connects them but does not implement their windows. A facade is the one object through which another feature uses a feature's behavior. A snapshot is a plain JavaScript record copied from live notification state. A projection is a read-only display model derived from service objects. Resident objects exist for the life of the shell process; transient objects are loaded only while needed or retained briefly to drain asynchronous work.

The current `shell.qml` owns overlay exclusivity, resident controllers, IPC, four concrete windows, and the lazy control-center host. `ControlCenterHost.qml` owns two more concrete windows and the companion tray. `ControlCenter.qml` is a 1,546-line focus scope containing section navigation, hardware state, process execution, notification delegate state, layout, and popups. `NotificationCenter.qml` is a 947-line resident object containing server integration, live watchers, snapshots, retention, formatting, actions, focus activation, sound, and deadlines. Launcher, volume, and session behavior already have useful controller/presentation splits and should be moved with minimal semantic change.

The current automated baseline is Qt and QtTest 6.11.1, 42 passed tests, zero failed tests, and five expected plugin-dependent skips. The skip reason is environmental and must remain explicit; it is not permission to ignore production component failures. `qmllint` accepts the full current production graph with no output.

Completed ExecPlans in `execplans/` describe why several unusual boundaries exist. Their historical paths must not be rewritten. The implementation must preserve these facts:

- Two control-center surfaces remain because a measured one-surface design increased VRAM.
- Both tray hosts remain because placement and native-menu parents differ.
- Control-center unloading waits for commands, refresh timers, scanning, discovery, surfaces, and native tray menus to settle.
- Launcher search, usage, focused-output state, IPC, and paging remain resident while one presentation is lazy-loaded.
- Notification history and live objects remain independently capped at 80, toasts at three, and actions at twelve.
- The volume controller remains resident while its concrete surface maps only through presentation activity.
- No hidden QML object is treated as destroyed, and no asynchronous loader is substituted for the synchronous lifecycle currently required.

## Behavioral Contract

The refactor is accepted only if the following observable contracts remain unchanged.

The `ui` IPC target still exposes `toggleControlCenter()`, `showControlCenter()`, `hideControlCenter()`, `controlCenterLoaded()`, and `controlCenterPendingOperations()`. The `volume` target still exposes `flash()` plus read-only properties `surfaceMapped` and `ready`. The `tray` target still exposes `toggle()`, `open()`, `peek()`, and `close()`. The `launcher` target still exposes `toggle()`, `open()`, `close()`, and `search(query)`, plus read-only `presentationLoaded` and `presentationOutput`. The `theme` target still exposes `current()`, `list()`, `set(name)`, and `toggle()` with their current untyped/void IPC return behavior. Theme names themselves remain strings; validation reads the current name through a temporary typed IPC property rather than changing this public contract.

The persisted identifiers and schemas remain unchanged. In particular, retain `reloadableId: "theme-state"`, its `selectedTheme` string, the launcher usage persistence identifier and data shape, and the existing control-center state semantics. Do not convert persisted theme names or IPC arguments to enum integers.

The resident/transient ownership after the cut is:

- `shell.qml` owns resident `NotificationCenter`, `TrayStateController`, `VolumeOverlayController`, `Launcher`, `SessionActionController`, and `ControlCenterState` objects.
- `NotificationCenter` owns resident live-source, snapshot-store, deadline, activation, and sound controllers. Its toast surface and stack remain resident QObjects whose native window mapping is conditional.
- `TrayStateController` owns and instantiates a resident `TrayItemRegistry`, exposing it through a read-only typed property. The standalone tray surface remains resident and conditionally mapped. The companion tray remains inside the transient control-center graph.
- `Launcher` owns resident search, usage, focused-output, paging, input-method, IPC, and pending-open state. `LauncherWindow`, pager delegates, blur, and OSK session remain inside its synchronous lazy loader.
- `ControlCenterState` remains resident. `ControlCenterHost`, both control-center surfaces, facade, controllers, services, panel, popups, timers, and companion tray remain in the synchronous control-center lazy loader and may unload only after the existing drain contract succeeds.
- Session and volume controllers remain resident. Their concrete surfaces remain resident and map according to the same visibility predicates as before.
- Gallery remains a separate process entrypoint at `gallery.qml`; it is not added to the production shell graph or IPC.

The concrete surfaces preserve their current anchors, `exclusionMode`, `aboveWindows`, transparent color, masks, layer, keyboard focus, namespace, and mapping predicate. Do not normalize declarations or invent defaults during extraction. The control-center backdrop remains Top/None and the main control-center surface remains Overlay/OnDemand. The launcher remains Overlay/OnDemand with namespace `quickshell-launcher`. The volume surface remains Overlay/None with namespace `quickshell-volume`. Toast, tray, and session surfaces keep their existing layer and focus choices. The current top-right collision rule between session banner, tray rail, and toast stack remains unchanged.

## Target Tree

At completion, production source is organized as follows. Files marked “new” are extractions or new infrastructure rather than direct moves.

    shell.qml
    gallery.qml
    core/
      models/
        DelegateModelPolicy.js
      processes/
        TrackedProcess.qml
        TrackedCommand.qml                     # new
    features/
      controlcenter/
        ControlCenter.qml
        ControlCenterHost.qml
        ControlCenterState.qml                 # new
        ControlCenterPanel.qml                 # new
        ControlCenterSurface.qml               # new
        ControlCenterBackdropSurface.qml       # new
        controllers/
          ControlCenterSectionController.qml   # new
          ControlCenterBatteryController.qml   # new
          ControlCenterAudioController.qml     # new
          ControlCenterBrightnessController.qml # new
          ControlCenterLightingController.qml  # new
          ControlCenterWifiController.qml      # new
          ControlCenterBluetoothController.qml # new
          ControlCenterProfileController.qml   # new
          ControlCenterKeyboardController.qml  # new
          ControlCenterPowerController.qml     # new
          ControlCenterNotificationsController.qml # new
        components/
          ControlCenterSectionPopup.qml
          ControlCenterPopover.qml
          HeroClock.qml
          NotificationSummaryTile.qml
        popovers/
          AudioOutputsPopover.qml
          BluetoothDevicesPopover.qml
          NotificationHistoryPopover.qml
          SessionActionsPopover.qml
          WifiNetworksPopover.qml
        policies/
          NotificationHistoryPolicy.js
        services/
          BluetoothService.qml
          BrightnessService.qml
          LightingService.qml
          WifiService.qml
          WifiModelProjection.qml              # new
          WifiModelPolicy.js
      gallery/
        WidgetGalleryContent.qml
        WidgetGalleryWindow.qml
        components/
          GalleryMenu.qml
          GalleryQuickTileMenuPanel.qml
          GalleryQuickToggleTile.qml
          GallerySection.qml                   # extracted inline component
          GalleryToggle.qml
      launcher/
        Launcher.qml
        LauncherWindow.qml
        LauncherOskSession.qml                 # new
        LauncherPagingController.qml           # new
        LauncherPager.qml
        LauncherResultTile.qml
        LauncherSearchModel.qml
        FocusedOutputResolver.qml
        policies/
          LauncherSearchPolicy.js
      notifications/
        NotificationCenter.qml
        NotificationLiveSource.qml             # new
        NotificationStore.qml                  # new
        NotificationDeadlineController.qml     # new
        NotificationActivationController.qml   # new
        NotificationSoundController.qml        # new
        NotificationToastSurface.qml           # new
        NotificationToastStack.qml
        components/
          NotificationContentImage.qml
        policies/
          NotificationPolicy.js
          NotificationPresentationPolicy.js   # new
          NotificationDeadlinePolicy.js       # new
          NotificationStorePolicy.js          # new
      session/
        SessionActionController.qml
        SessionActionBanner.qml
        SessionActionSurface.qml               # new
      tray/
        TrayStateController.qml
        TrayItemRegistry.qml                   # new
        TrayNativeMenu.qml                     # new
        TrayRail.qml
        TrayItemButton.qml                     # extracted
        TrayCompanion.qml                      # new
        TrayStandaloneSurface.qml              # new
        policies/
          TrayStatePolicy.js                   # new
      volume/
        VolumeOverlayController.qml
        VolumeOverlayContent.qml
        VolumeOverlaySurface.qml               # new
    icons/
      IconResolver.qml
      *.svg
    scripts/
      with-qml-modules                       # new validation wrapper
    theme/
      Theme.qml
    ui/
      primitives/
        ResolvedIconImage.qml
        UiIcon.qml
        UiScrim.qml
        UiSurface.qml
        UiText.qml
      controls/
        Button.qml
        Divider.qml
        IconButton.qml
        MenuItem.qml
        PopoverMenuAction.qml
        PopoverSurface.qml
        Slider.qml
        StatusChip.qml
      patterns/
        QuickSelectorTile.qml
        QuickTileFrame.qml
        QuickToggleMenuTile.qml
    tests/
      tst_*.qml

`current/`, `inspiration/`, `execplans/`, `README.md`, `MEMORY.md`, `TODO.md`, and `AGENTS.md` remain top-level nonproduction material. Do not rewrite source paths inside completed ExecPlans; update only current-state documentation and this active plan.

## Exact Move and Removal Map

Use this map as a completeness ledger. A target rename changes the QML type name because uppercase QML filenames define type names. Update every construction and typed property in the same hard cut.

Control center moves and renames:

- `ControlCenter.qml` becomes `features/controlcenter/ControlCenter.qml` and remains type `ControlCenter`.
- `ControlCenterHost.qml` becomes `features/controlcenter/ControlCenterHost.qml`.
- `controlcenter/WifiPopover.qml` becomes `features/controlcenter/popovers/WifiNetworksPopover.qml`.
- `controlcenter/BluetoothPopover.qml` becomes `features/controlcenter/popovers/BluetoothDevicesPopover.qml`.
- `controlcenter/OutputsPopover.qml` becomes `features/controlcenter/popovers/AudioOutputsPopover.qml`.
- `controlcenter/PowerPopover.qml` becomes `features/controlcenter/popovers/SessionActionsPopover.qml`.
- `controlcenter/NotificationsPopover.qml` becomes `features/controlcenter/popovers/NotificationHistoryPopover.qml`.
- `controlcenter/NotificationFooter.qml` becomes `features/controlcenter/components/NotificationSummaryTile.qml`.
- `ui/controls/FocusPopup.qml` becomes the feature-specific `features/controlcenter/components/ControlCenterSectionPopup.qml`.
- `ui/controls/HeroClock.qml` becomes `features/controlcenter/components/HeroClock.qml`.
- `ui/patterns/HeroSheetPopover.qml` becomes `features/controlcenter/components/ControlCenterPopover.qml`.
- `services/BluetoothService.qml`, `BrightnessService.qml`, `LightingService.qml`, `WifiService.qml`, and `WifiModelPolicy.js` move to `features/controlcenter/services/` with their filenames unchanged.
- `NotificationHistoryPolicy.js` moves to `features/controlcenter/policies/`; it governs the control-center history presentation and expansion state.

Launcher moves and renames:

- `Launcher.qml`, `LauncherWindow.qml`, `LauncherPager.qml`, `LauncherSearchModel.qml`, and `FocusedOutputResolver.qml` move to `features/launcher/` unchanged.
- `LauncherTile.qml` becomes `features/launcher/LauncherResultTile.qml`.
- `LauncherSearchPolicy.js` becomes `features/launcher/policies/LauncherSearchPolicy.js`.

Notification moves:

- `NotificationCenter.qml` and `NotificationToastStack.qml` move to `features/notifications/` unchanged.
- `NotificationPolicy.js` moves to `features/notifications/policies/`.
- `ui/patterns/NotificationContentImage.qml` becomes `features/notifications/components/NotificationContentImage.qml`.

Tray, session, volume, and gallery moves and renames:

- `TrayStateController.qml` and `TrayRail.qml` move to `features/tray/` unchanged.
- `SessionActionController.qml` and `SessionActionBanner.qml` move to `features/session/` unchanged.
- `VolumeOverlayController.qml` moves to `features/volume/` unchanged.
- `VolumeOverlay.qml` becomes `features/volume/VolumeOverlayContent.qml`.
- `WidgetGallery.qml` becomes `features/gallery/WidgetGalleryContent.qml`.
- `WidgetGalleryWindow.qml` becomes `features/gallery/WidgetGalleryWindow.qml`.
- `ui/controls/Menu.qml` becomes `features/gallery/components/GalleryMenu.qml`.
- `ui/controls/Toggle.qml` becomes `features/gallery/components/GalleryToggle.qml`.
- `ui/patterns/QuickTileMenuPanel.qml` becomes `features/gallery/components/GalleryQuickTileMenuPanel.qml`.
- `ui/patterns/QuickToggleTile.qml` becomes `features/gallery/components/GalleryQuickToggleTile.qml`.

Core moves:

- `services/TrackedProcess.qml` becomes `core/processes/TrackedProcess.qml`.
- `DelegateModelPolicy.js` becomes `core/models/DelegateModelPolicy.js`.

The old `controlcenter/` and `services/` directories must be empty and removed after the cut. Delete these five manifests without replacement:

- `theme/qmldir`
- `icons/qmldir`
- `ui/primitives/qmldir`
- `ui/controls/qmldir`
- `ui/patterns/qmldir`

Files left under `ui/` are intentionally shared. `MenuItem.qml` and `PopoverMenuAction.qml` remain separate. `QuickSelectorTile.qml`, `QuickTileFrame.qml`, and `QuickToggleMenuTile.qml` remain shared because both gallery and production use them. `NotificationContentImage.qml` moves to notifications because both of its consumers are notification presentations, even though one is hosted by the control center.

Current-state documentation changes are part of the same cut. In `README.md`, replace the root-level file list with feature paths, correct “one launcher window per detected screen” to one demand-loaded presentation on the focused output, retain the standalone `gallery.qml` launch path, add the `volume` IPC target/properties if absent, and describe enum-backed shared UI without claiming gallery-only components are public controls. In `MEMORY.md`, update all moved paths and ownership descriptions, retain the two-surface and two-tray-host decisions, describe control-center popups as items in the control-center surface rather than native windows, and replace `qs ipc call launcher presentationLoaded`/`volume surfaceMapped` with `qs ipc prop get ...`. In `TODO.md`, update or remove names that become `GalleryQuickToggleTile` and `GalleryQuickTileMenuPanel`. Keep historical paths inside completed ExecPlans unchanged. Classify the existing empty `scripts/` directory as validation tooling and add only `with-qml-modules` there.

## Dependency and Import Rules

Every cross-directory QML import uses a Quickshell root import. Examples are:

    import qs.theme
    import qs.icons as Icons
    import qs.ui.primitives
    import qs.ui.controls as Controls
    import qs.ui.patterns as Patterns
    import qs.core.processes as CoreProcesses
    import qs.features.notifications as NotificationsFeature
    import qs.features.tray as TrayFeature

Namespace aliases always start with uppercase letters. Same-directory uppercase QML types use the implicit neighboring-file import and need no import statement. JavaScript imports name their relative file, for example:

    import "policies/NotificationPolicy.js" as NotificationPolicy
    import "../policies/NotificationHistoryPolicy.js" as NotificationHistoryPolicy
    import "../../../core/models/DelegateModelPolicy.js" as DelegateModelPolicy

Do not use `import "../../theme"`, `import "../ui/..."`, or other depth-dependent QML directory imports in target production files. Do not add a replacement `qmldir` anywhere.

Dependency direction is strict. `theme/` and `icons/` depend only on Qt and Quickshell. `ui/primitives/` may depend on theme and icons. `ui/controls/` and `ui/patterns/` may depend on primitives and theme. `core/` must not depend on a feature. Features may depend on core and shared visual directories. Cross-feature dependencies must be narrow and explicit: the shell wires top-level facades; control center may consume notification and session facades and the tray companion type; notification presentation components may be imported by the control-center notification popover. Gallery may depend on shared UI, theme, and its own components, but no production feature may depend on gallery.

## Interfaces and Dependencies

The signatures below are the required end-state boundaries. QML represents enum-valued properties as `int`; scoped enum constants provide readable call sites. `var` is retained only where QML lacks a useful static type or the value is intentionally a plain JavaScript record.

### Core process interfaces

`core/processes/TrackedProcess.qml` retains its current replacement queue, generation, stdin, `write()`, and process-level signals. Its public contract remains:

    property alias stdout
    property alias stderr
    property alias stdinEnabled
    readonly property bool running
    readonly property bool pending
    signal started(int generation)
    signal exited(int generation, int exitCode, var exitStatus)
    signal startFailed(int generation)
    signal superseded(int generation)
    function exec(command: var): int
    function write(data: string): void

`core/processes/TrackedCommand.qml` composes one `TrackedProcess` plus owned `StdioCollector`s. It exposes no stdin and captures output before a replacement generation starts:

    readonly property bool running
    readonly property bool pending
    signal started(int generation)
    signal completed(int generation, int exitCode, var exitStatus,
                     string stdoutText, string stderrText)
    signal startFailed(int generation)
    signal superseded(int generation)
    function execute(command: var): int

`execute()` delegates generation allocation and argv validation to `TrackedProcess.exec()`. Invalid argv therefore returns a generation immediately and emits asynchronous `startFailed(generation)` after the deferred pump, exactly like the underlying helper. A queued or running generation that is replaced emits only `superseded`; it never emits `completed` or `startFailed`. Normal completion snapshots both collectors before forwarding `completed`, and failed start exposes empty output. The helper preserves `pending` continuously while a running child settles and a replacement is queued. Owners must not be destroyed while `pending`; the existing unload readiness contract enforces that for transient owners. Destruction of a resident owner may terminate its child and makes no terminal-signal guarantee.

Migrate brightness detect/read/write, lighting read/write, Bluetooth rfkill inspect/unblock, profile write, OSK toggle, keyboard recovery, focused-output lookup, notification window lookup/focus, notification sound, and finite session actions to `TrackedCommand`. Bluetooth's long-running `bluetoothctl` discovery remains `TrackedProcess` with stdin. Launcher `wvkbd-mobintl` remains a raw `Process` session. Desktop applications remain `Quickshell.execDetached()` calls.

`scripts/with-qml-modules` is a committed Zsh validation wrapper, not production QML. It resolves its repository root from the script path, creates a temporary directory, copies `core/`, `features/`, `icons/`, `theme/`, and `ui/` beneath `<temp>/qs/`, and creates one generated `qmldir` in every copied directory containing uppercase QML files. Each generated file starts with `module qs.<relative.path>` and declares each ordinary type as `<Type> 1.0 <File>.qml`; files whose first declarations contain `pragma Singleton` use `singleton <Type> 1.0 <File>.qml`. The wrapper prepends the temporary root to `QML_IMPORT_PATH`, runs its argv without `eval`, captures the exit status, removes the temporary tree through its exit trap, and returns the child status. It refuses an empty command. It never writes a manifest into the source tree. Use it as:

    scripts/with-qml-modules qmllint -E <files...>
    scripts/with-qml-modules env QT_QPA_PLATFORM=offscreen \
      qmltestrunner -input tests -o -,txt

On the installed Qt 6.11.1, `qmllint -E` writes one informational stderr line beginning `Using import directories passed from environment variable "QML_IMPORT_PATH":`. Validation permits exactly that line and no other lint diagnostic. Do not suppress it inside the generic wrapper because filtering there could hide a real child-process diagnostic.

Implement the script as follows and mark it executable:

    #!/usr/bin/env zsh
    set -eu

    if (( $# == 0 )); then
      print -u2 -- "usage: ${0:t} <command> [args...]"
      exit 64
    fi

    root="${0:A:h:h}"
    mirror="$(mktemp -d)"
    cleanup() {
      rm -rf -- "$mirror"
    }
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    mkdir -p "$mirror/qs"
    for directory in core features icons theme ui; do
      if [[ -d "$root/$directory" ]]; then
        cp -a "$root/$directory" "$mirror/qs/$directory"
      fi
    done

    for module_directory in "$mirror"/qs/**/*(/N); do
      qml_files=("$module_directory"/*.qml(N))
      if (( ${#qml_files} == 0 )); then
        continue
      fi

      relative_path="${module_directory#$mirror/qs/}"
      module_name="qs.${relative_path//\//.}"
      manifest="$module_directory/qmldir"
      print -r -- "module $module_name" > "$manifest"

      for source_file in "${qml_files[@]}"; do
        type_name="${source_file:t:r}"
        file_name="${source_file:t}"
        if rg -q '^pragma Singleton' "$source_file"; then
          print -r -- "singleton $type_name 1.0 $file_name" >> "$manifest"
        else
          print -r -- "$type_name 1.0 $file_name" >> "$manifest"
        fi
      done
    done

    export QML_IMPORT_PATH="$mirror${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
    set +e
    "$@"
    status=$?
    set -e
    exit $status

### Theme and UI enum interfaces

Define component-owned enums and change selector properties from `string` to `int`:

    // UiText.qml
    enum Tone { Primary, Muted, Subtle, Accent, OnAccent }
    enum Size { ExtraSmall, Small, Medium, Large, ExtraLarge }
    property int tone: UiText.Tone.Primary
    property int size: UiText.Size.Medium

    // UiSurface.qml
    enum Tone {
      Panel, PanelOverlay, Raised, Submenu, Field, FieldAlternative,
      ToggleOff, ToggleOn, Accent, Chip
    }
    property int tone: UiSurface.Tone.Panel

    // Button.qml
    enum Variant { Secondary, Accent }
    property int variant: Button.Variant.Secondary

    // IconButton.qml
    enum Variant { Filled, Minimal }
    property int variant: IconButton.Variant.Filled

    // MenuItem.qml
    enum ActiveStyle { Accent, Subtle, Indicator }
    property int activeStyle: MenuItem.ActiveStyle.Accent

    // QuickTileFrame.qml
    property int textTone: Ui.UiText.Tone.Primary

Use Qt 6.11's scoped form at every consumer, such as `UiText.Tone.Muted`, `Ui.UiSurface.Tone.PanelOverlay`, and `Controls.IconButton.Variant.Minimal`. Do not add string coercion, aliases, or fallback adapters. Preserve current fallback colors and sizes for invalid integers.

Keep `Theme.current`, `Theme.defaultTheme`, `Theme.themeNames`, palette keys, `selectedTheme`, `Theme.setTheme(name)`, and theme IPC as strings. Keep icon names, text, SSIDs, error contexts, action identifiers, machine command values, paths, and namespaces as strings.

### Control-center interfaces

`features/controlcenter/ControlCenterState.qml` is the resident state object created by `shell.qml`. It contains only state that currently survives control-center reconstruction:

    readonly property var expandedNotificationGroups
    readonly property string powerProfileError
    readonly property string onScreenKeyboardMessage
    readonly property bool onScreenKeyboardFailed
    readonly property string keyboardRecoveryMessage
    readonly property bool keyboardRecoveryFailed
    function setExpandedNotificationGroups(state: var): void
    function setPowerProfileError(message: string): void
    function setOnScreenKeyboardResult(message: string, failed: bool): void
    function setKeyboardRecoveryResult(message: string, failed: bool): void

Setters clone maps and normalize primitive values. Do not persist passwords, popup selection, confirmation state, staged sliders, or action expansion.

`ControlCenterSectionController.qml` owns a `Section` enum with `None`, `Power`, `AudioOutputs`, `Wifi`, `Bluetooth`, `Profile`, `Lighting`, and `Notifications`. It owns current and notification-return sections plus the one-event-loop popup-dismiss guard. Its public functions are `open(section)`, `toggle(section)`, `closeCurrent()`, `toggleNotifications()`, `returnFromNotifications()`, `popupDismissed(section)`, `dismissOverlay()`, and `reset()`. It emits a transition signal so the facade can preserve side-effect order: leaving Wi-Fi clears credentials, leaving Bluetooth stops discovery, leaving power clears confirmation, opening Wi-Fi starts its menu/scan, and ordinary departure from notifications clears the return section.

`features/controlcenter/ControlCenter.qml` remains a `FocusScope` facade. It requires typed `PwNode audioSink`, `NotificationsFeature.NotificationCenter notificationCenter`, `SessionFeature.SessionActionController sessionActions`, `ControlCenterState persistentState`, `Item popupHost`, `bool panelOpen`, and tray status booleans. It exposes the existing host-facing `pendingOperationCount`, `readyToUnload`, `popupDismissInProgress`, `overlayDismissActive`, `prepareForClose()`, `dismissOverlaySection()`, and outward signals. It owns all transient control-center controllers and `ControlCenterPanel`, aggregates readiness, owns the existing initial-load and delayed-refresh behavior, and preserves Escape and focus restoration.

Preserve the observable distinction between its two readiness properties. `pendingOperationCount` remains the sum of finite/tracked pending operations currently represented by profile write, OSK, keyboard recovery, brightness, lighting, and Bluetooth controllers; it does not begin counting Wi-Fi state or timers because `ui.controlCenterPendingOperations()` exposes this value. `readyToUnload` additionally requires that count to be zero, every relevant process be not running, audio/brightness commits be settled, Wi-Fi and all services report ready, confirmation/read/initial-load/panel-refresh timers be stopped, and every dedicated controller's `readyToUnload` be true.

Dedicated controller responsibilities are:

- `ControlCenterAudioController` owns the tracked PipeWire sink, output labels, mute, staged volume, and the 75 ms commit timer.
- `ControlCenterBrightnessController` wraps `BrightnessService`, loading labels, staged brightness, and the 90 ms commit timer.
- `ControlCenterLightingController` wraps `LightingService` and canonical level descriptors.
- `ControlCenterWifiController` wraps `WifiService`, labels, password target/network/value, connect flow, and close-time credential clearing.
- `ControlCenterBluetoothController` wraps `BluetoothService`, display labels, device actions, discovery, and blocked-state labels.
- `ControlCenterProfileController` owns canonical profile descriptors, `TrackedCommand`, busy/error state, and resident error persistence.
- `ControlCenterKeyboardController` owns OSK and recovery `TrackedCommand`s, busy/result state, persistent result setters, and hardware refresh requests.
- `ControlCenterPowerController` consumes the canonical session action descriptors exposed by `SessionActionController`, owns confirmation state and hero selection, and forwards action requests without duplicating labels, commands, or confirmation metadata.
- `ControlCenterNotificationsController` owns group/action expansion, synchronization against snapshot UIDs, read timers, footer/group views, and UID-based facade calls.

Their constructible contracts are:

    // ControlCenterSectionController.qml
    readonly property int currentSection
    readonly property int notificationReturnSection
    readonly property bool popupDismissInProgress
    readonly property bool overlayDismissActive
    signal sectionTransitioned(int previousSection, int nextSection)
    signal focusRestoreRequested()
    function open(section: int): void
    function toggle(section: int): void
    function closeCurrent(): void
    function toggleNotifications(): void
    function returnFromNotifications(): void
    function popupDismissed(section: int): void
    function dismissOverlay(): void
    function reset(): void

    // ControlCenterAudioController.qml
    required property PwNode sink
    readonly property PwNodeAudio audio
    readonly property bool ready
    readonly property bool loading
    readonly property real pendingVolume
    readonly property bool muted
    readonly property string percentText
    readonly property var outputNodes
    readonly property bool readyToUnload
    function outputLabel(node: PwNode): string
    function stageVolume(value: real): void
    function commitVolume(value: real): void
    function toggleMute(): void
    function selectOutput(node: PwNode): void
    function refresh(): void
    function prepareForClose(): void

    // ControlCenterBrightnessController.qml
    required property BrightnessService service
    readonly property bool available
    readonly property bool settled
    readonly property bool loading
    readonly property real pendingPercent
    readonly property string lastError
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    function refresh(): void
    function stagePercent(value: real): void
    function commitPercent(value: real): void
    function prepareForClose(): void

    // ControlCenterLightingController.qml
    required property LightingService service
    readonly property bool commandAvailable
    readonly property bool available
    readonly property int levelIndex
    readonly property string levelLabel
    readonly property string lastError
    readonly property var options
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    function refresh(): void
    function setLevel(index: int): void

    // ControlCenterWifiController.qml
    required property WifiService service
    required property bool initialLoadDeadlineElapsed
    readonly property bool ready
    readonly property bool enabled
    readonly property bool hardwareEnabled
    readonly property bool scanning
    readonly property bool busy
    readonly property var networks
    readonly property string connectedSsid
    readonly property int connectedSignal
    readonly property string lastError
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    property string password
    readonly property string passwordTarget
    function tileTitle(): string
    function heroHint(): string
    function networkSubtitle(network: var): string
    function showMenu(): void
    function toggleEnabled(): void
    function scan(): void
    function beginConnect(network: var): void
    function submitPassword(): void
    function cancelPassword(): void
    function prepareForClose(): void

    // ControlCenterBluetoothController.qml
    required property BluetoothService service
    readonly property bool adapterAvailable
    readonly property bool enabled
    readonly property bool discovering
    readonly property bool busy
    readonly property bool blocked
    readonly property bool hardBlocked
    readonly property bool unblockAvailable
    readonly property var devices
    readonly property int connectedCount
    readonly property int availableCount
    readonly property string lastError
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    function tileTitle(): string
    function tileSubtitle(): string
    function blockedMessage(): string
    function primaryActionText(): string
    function deviceTitle(device: BluetoothDevice): string
    function connectedSubtitle(device: BluetoothDevice): string
    function availableSubtitle(device: BluetoothDevice): string
    function toggleEnabled(): void
    function toggleDiscovery(): void
    function connectDevice(device: BluetoothDevice): void
    function disconnectDevice(device: BluetoothDevice): void
    function pairDevice(device: BluetoothDevice): void
    function prepareForClose(): void

    // ControlCenterProfileController.qml
    required property ControlCenterState persistentState
    readonly property bool busy
    readonly property string shortLabel
    readonly property var options
    readonly property string error
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    function selectProfile(profile: int): void

    // ControlCenterKeyboardController.qml
    required property ControlCenterState persistentState
    readonly property bool onScreenKeyboardBusy
    readonly property bool keyboardRecoveryBusy
    readonly property string onScreenKeyboardMessage
    readonly property bool onScreenKeyboardFailed
    readonly property string keyboardRecoveryMessage
    readonly property bool keyboardRecoveryFailed
    readonly property int pendingOperationCount
    readonly property bool readyToUnload
    signal hardwareRefreshRequested()
    function toggleOnScreenKeyboard(): void
    function recoverKeyboard(): void
    function prepareForClose(): void

    // ControlCenterPowerController.qml
    required property SessionFeature.SessionActionController sessionActions
    readonly property string pendingAction
    readonly property bool busy
    readonly property var menuEntries
    readonly property string heroTitle
    readonly property string heroIcon
    readonly property string heroHint
    readonly property bool readyToUnload
    signal actionRequested(string action)
    function trigger(action: string): void
    function run(action: string): void
    function reset(): void

    // ControlCenterNotificationsController.qml
    required property NotificationsFeature.NotificationCenter center
    required property ControlCenterState persistentState
    required property bool open
    readonly property int unreadCount
    readonly property int criticalUnreadCount
    readonly property bool hasUnread
    readonly property bool hasCriticalUnread
    readonly property var groups
    readonly property var footerEntry
    readonly property bool readyToUnload
    function appLabel(entry: var): string
    function summaryLabel(entry: var): string
    function bodyLabel(entry: var): string
    function ageLabel(entry: var): string
    function actionDescriptors(entry: var): var
    function primaryActionLabel(entry: var): string
    function entryHasFocusTarget(entry: var): bool
    function isGroupExpanded(groupKey: string): bool
    function toggleGroup(groupKey: string): void
    function clearGroup(groupKey: string): void
    function isActionExpanded(uid: int): bool
    function toggleActionExpanded(uid: int): void
    function collapseAction(uid: int): void
    function markRead(uid: int): void
    function markAllRead(): void
    function invokePrimaryAction(uid: int): void
    function invokeAction(uid: int, actionIndex: int): void
    function closeLive(uid: int): void
    function clearEntries(): void
    function prepareForClose(): void

Each controller exposes only values and actions needed by its panel tile or popover. Popovers require their dedicated controller type and never receive `ControlCenter`, a second service property, or `required property var controller`. `ControlCenterPanel.qml` requires the typed controllers, section controller, popup host, initial-load flag, and tray booleans; it emits only panel-level actions. It owns layout and popup declarations but no service parsing or external command execution.

`ControlCenterPanel.qml` declares these exact dependencies and outputs:

    required property Item popupHost
    required property Controllers.ControlCenterSectionController sections
    required property Controllers.ControlCenterBatteryController battery
    required property Controllers.ControlCenterAudioController audio
    required property Controllers.ControlCenterBrightnessController brightness
    required property Controllers.ControlCenterLightingController lighting
    required property Controllers.ControlCenterWifiController wifi
    required property Controllers.ControlCenterBluetoothController bluetooth
    required property Controllers.ControlCenterProfileController profile
    required property Controllers.ControlCenterKeyboardController keyboard
    required property Controllers.ControlCenterPowerController power
    required property Controllers.ControlCenterNotificationsController notifications
    required property bool initialLoadDeadlineElapsed
    required property bool trayExpanded
    required property bool trayNeedsAttention
    signal trayToggleRequested()

`ControlCenter.qml` forwards `implicitWidth`, `implicitHeight`, and focus to its panel and declares `signal closeRequested()`, `signal trayToggleRequested()`, and `signal sessionActionRequested(string action)`. `ControlCenterHost.qml` requires `bool panelOpen`, `PwNode audioSink`, notification/session/tray facades, and `ControlCenterState persistentState`; it exposes `pendingOperationCount`, `readyToUnload`, `prepareForClose()`, `requestFocus()`, `requestReleaseWhenReady()`, and close/session/release signals with the current names.

`ControlCenterSectionPopup.qml` replaces the old stringly `FocusPopup`. It requires the popup host, a section enum value, anchor item, open state, offsets, and content; its dismissal signal carries the integer section. Preserve map-to-host positioning, clamping, delayed focus, click interception, and full-host dismissal behavior. `ControlCenterPopover.qml` is the feature-owned visual sheet previously named `HeroSheetPopover`.

`ControlCenterHost.qml` remains the lazy-loaded `Scope`. It creates `ControlCenterBackdropSurface` and `ControlCenterSurface`, retains the exact double-`Qt.callLater()` release check, and blocks release on facade commands/timers, both window visibilities, and companion native-menu open/close state. `ControlCenterSurface` owns the facade, popup layer, full-window click catcher, and `TrayCompanion`. `ControlCenterBackdropSurface` owns only the scrim and dismissal signal. Do not merge them.

The surface contracts are:

    // ControlCenterBackdropSurface.qml
    required property bool open
    signal dismissRequested()

    // ControlCenterSurface.qml
    required property bool open
    required property PwNode audioSink
    required property NotificationsFeature.NotificationCenter notificationCenter
    required property SessionFeature.SessionActionController sessionActions
    required property TrayFeature.TrayStateController trayState
    required property ControlCenterState persistentState
    readonly property ControlCenter controlCenter
    readonly property bool nativeMenuOpen
    readonly property bool nativeMenuClosePending
    signal dismissRequested()
    signal sessionActionRequested(string action)
    function closeNativeMenu(): void
    function requestFocus(): void

`NotificationHistoryPopover.qml` retains presentation-local ListView generation tracking and `contentY` restoration from the current virtualized implementation. That scroll restoration does not move into the notification controller because it depends on delegate geometry and viewport state. It is part of manual and regression acceptance.

Use this current-source extraction ledger so no behavior is orphaned. In root `ControlCenter.qml`, properties and metadata around lines 27-176 move to resident state, section, power/profile/lighting, and domain controllers; section and notification interaction around lines 180-345 moves to section and notification controllers; hardware labels/actions around lines 348-648 move to their dedicated controllers; close/open/read behavior around lines 650-805 remains facade orchestration or moves to the owning controller; services, finite commands, and commit timers around lines 807-966 move to services/controllers; and visual content/popups from line 968 to end move to `ControlCenterPanel` and feature popovers/components. The facade retains only ownership, lifecycle aggregation, focus/Escape routing, and outward signals.

### Wi-Fi projection interface

`WifiService.qml` continues to own adapter selection, enabled/hardware state, scan lifetime, connect operations, pending SSID/password-submission state, operation timer, and user-facing errors. It creates one `WifiModelProjection` and forwards its read-only display state.

`WifiModelProjection.qml` owns the derived model only:

    property WifiDevice device: null
    required property bool enabled
    required property bool hardwareEnabled
    readonly property var networks
    readonly property string connectedSsid
    readonly property int connectedSignal
    readonly property bool networkStateChanging
    readonly property bool refreshScheduled
    signal connectionFailed(WifiNetwork network, int reason)
    function refresh(): void
    function scheduleRefresh(): void

It owns source-network `Instantiator`/`Connections`, coalesced signal handling, winner selection, immutable row creation, row reuse, exact sorting, and equivalent-array suppression. Keep `WifiModelPolicy.preferDisplayedCandidate`, `compareRows`, `rowsEquivalent`, and `listsEquivalent` formulas unchanged. A source network's failure signal first schedules projection refresh, then emits `connectionFailed(network, reason)`. `WifiService` handles that forwarded signal because it owns pending operation/error semantics; it performs the current immediate refresh and error update ordering. Service operation refresh and projection model refresh remain distinct: service methods may call `projection.refresh()` synchronously where current state is required, while source signals call `projection.scheduleRefresh()`.

### Notification interfaces

`NotificationLiveSource.qml` is the only owner of raw `Notification` and `NotificationAction` QObjects. It owns `NotificationServer`, UID allocation, live-object and watcher maps, coalesced property synchronization, and safe detach-before-dismiss/expire behavior. It exposes UID-based snapshot, action invocation, dismiss, expire, and live-state functions plus received/changed/closed signals.

Its contract is:

    signal received(int uid, bool lastGeneration)
    signal changed(int uid)
    signal closed(int uid)
    function snapshot(uid: int, previousSnapshot: var): var
    function isLive(uid: int): bool
    function invokeAction(uid: int, actionIndex: int): bool
    function dismiss(uid: int): bool
    function expire(uid: int): bool
    function detach(uid: int): void

`received` is emitted only after the live map and watcher exist. `changed` is coalesced once per UID per event-loop turn. `closed` detaches the watcher and handle before notifying the store. `snapshot()` returns null for an unknown UID and resolves primary action by identifier `default`, falling back to index zero exactly as today.

Every `NotificationStore` entry is a plain record containing at least `uid`, protocol `id`, `live`, `unread`, `transient`, `resident`, `urgency`, bounded app/desktop/icon/summary/body/image values, Niri window ID, received/updated times, protocol timeout, toast and notification deadlines, paused toast remainder, `lastGeneration`, `primaryActionIndex`, `primaryActionLabel`, and an `actions` array of `{index, primary, text}` records. It contains no QObject.

`NotificationStore.qml` owns immutable entry and toast arrays, revision, caps, retention, toast eviction, read state, pause/resume, close/forget/clear state, and calls into the live source by UID. Every record update replaces the record and containing array through `NotificationStorePolicy.updateByUid()`; do not mutate published records. `NotificationStorePolicy.js` also contains pure visible-UID and retention partition helpers so pruning is testable without a live server. The store emits `soundRequested` when current policy does.

Its contract is:

    required property NotificationLiveSource source
    property int maxToasts: 3
    property int maxHistoryEntries: 80
    property int maxLiveNotifications: 80
    property int maxActions: 12
    readonly property var entries
    readonly property var toastUids
    readonly property int revision
    signal soundRequested()
    function entryForUid(uid: int): var
    function accept(uid: int, lastGeneration: bool): void
    function synchronize(uid: int): void
    function markClosed(uid: int): void
    function markRead(uid: int): void
    function markAllRead(): void
    function dismissToast(uid: int, shouldPrune: bool): void
    function pauseToast(uid: int): void
    function resumeToast(uid: int): void
    function expireNotification(uid: int): void
    function closeLive(uid: int): void
    function forgetEntry(uid: int): void
    function forgetGroup(groupKey: string): void
    function clearEntries(): void

`dismissToast(uid, shouldPrune)` preserves the current default of pruning when the second argument is omitted; implement it as an untyped optional parameter if QML's typed signature cannot express that default. `accept()` unshifts a new snapshot, queues sound/toast only when `lastGeneration` is false, then enforces live and history caps in the current order. `synchronize()` replaces one record without changing received time or read state. `NotificationLiveSource.dismiss(uid)` and `expire(uid)` each capture the live handle, detach its watcher and map entry, then invoke the captured handle so a subsequent close signal cannot process the same handle twice.

`markClosed(uid)` first removes the UID from `toastUids` without an intermediate history prune, then replaces the matching record through `NotificationStorePolicy.closeEntry()`, and finally applies the current history pruning rules. The helper immutably sets `live: false`, `actions: []`, `primaryActionIndex: -1`, `primaryActionLabel: ""`, `toastExpiresAt: 0`, `notificationExpiresAt: 0`, and `toastPausedRemainingMs: 0`. `NotificationPresentationPolicy.actionDescriptors(entry)` and `primaryActionLabel(entry)` also return empty results whenever `entry.live` is false. This preserves current behavior: a closed toast disappears, closed historical notifications remain readable, and actions and deadlines whose live object is gone become inert.

`NotificationDeadlineController.qml` requires the store, owns the only notification `Timer`, and reschedules from store revision changes. `NotificationDeadlinePolicy.js` computes the next relevant deadline and due toast/protocol UID lists from snapshots, visible toast UIDs, and an explicit `now`. Both `nextDeadline()` and `dueDeadlines()` skip null and non-live entries before inspecting either deadline. For live entries, visible paused toasts have no toast deadline, hidden toasts do not schedule toast expiry, and protocol deadlines remain active regardless of toast visibility or pause. Process all due toast UIDs and then all due protocol UIDs in the current order before rescheduling.

The pure policy exports exactly `visibleUidSet(toastUids)`, `nextDeadline(entries, toastUids, now)`, and `dueDeadlines(entries, toastUids, now)`. `nextDeadline` returns zero when nothing is scheduled and otherwise returns the absolute earliest deadline, using `now + 1` for an already-due value. `dueDeadlines` returns `{toastUids, notificationUids}` in entry iteration order. A non-live entry returns no deadline even if stale positive or overdue deadline fields are present; this defensive rule is tested independently of the store clearing those fields.

`NotificationStorePolicy.js` exports `updateByUid(entries, uid, updater)`, `closeEntry(entry)`, `partitionForRetention(entries, toastUids, maxHistoryEntries)`, and `removeUids(list, removedUids)`; it never mutates input arrays or records. `updateByUid` returns `{entries, updated}`. For an unknown UID it returns the original array identity and `updated: false`; for a known UID it calls the updater once, rejects null/undefined replacements, returns the original array with `updated: false` when the replacement is identity-equal, or returns a sliced array containing the replacement with `updated: true`. `closeEntry` requires a non-null plain record and returns a fresh record with `live: false`, empty action metadata, and all toast/protocol deadline and pause fields set to zero. `partitionForRetention` returns `{keptEntries, prunedEntries, keptUidSet}`. It preserves source order, always keeps currently visible-toast entries, counts only nontransient entries not already retained by toast visibility against `maxHistoryEntries`, and places every other entry in `prunedEntries`. `keptUidSet` is a plain object keyed by numeric UID string. `removeUids` returns a new ordered list only when at least one UID is removed; otherwise it returns the original identity.

Pure tests define a plain record as an array or an object whose prototype is `Object.prototype` or null, recurse through arrays/own enumerable fields, and reject every other object prototype. The resident harness uses Qt 6.11's `Qt.isQtObject(value)` recursively and fails immediately if any snapshot or action field is a Qt/QML object. These checks supplement, rather than replace, the explicit snapshot schema.

Its public surface is intentionally small:

    required property NotificationStore store
    readonly property bool scheduled
    function reschedule(): void
    function processDue(): void

`NotificationActivationController.qml` owns Niri lookup and focus finite commands and preserves one active request plus one latest queued request. It validates the UID and window ID against the latest snapshot before focus or fallback. `NotificationSoundController.qml` owns one replaceable finite command for `/usr/bin/pw-play --volume 0.7` and the existing sound path.

Their contracts are:

    // NotificationActivationController.qml
    required property NotificationStore store
    signal focusSucceeded(int uid)
    signal primaryFallbackRequested(int uid)
    signal requestFinished()
    function request(uid: int, windowId: int): void

    // NotificationSoundController.qml
    required property string soundPath
    function play(): void

`NotificationCenter.qml` owns those objects and remains the resident facade consumed by shell and views. Preserve current public read-only properties, formatting behavior, and user actions, but make mutations UID-based. `NotificationPresentationPolicy.js` owns pure labels, source keys, grouping, counts, age formatting with explicit `now`, and action-descriptor formatting. Views never access a live notification object.

The facade contract is:

    readonly property var entries
    readonly property var groupedEntries
    readonly property var toastUids
    readonly property int revision
    readonly property int unreadCount
    readonly property int criticalUnreadCount
    readonly property bool hasUnread
    readonly property bool hasCriticalUnread
    readonly property var latestEntry
    readonly property var latestUnreadEntry
    readonly property var footerEntry
    readonly property int trackedCount
    function entryForUid(uid: int): var
    function appLabel(entry: var): string
    function summaryLabel(entry: var): string
    function bodyLabel(entry: var): string
    function ageLabel(entry: var): string
    function unreadCountLabel(): string
    function actionDescriptors(entry: var): var
    function primaryActionLabel(entry: var): string
    function toastRemainingMs(entry: var): real
    function entryHasFocusTarget(entry: var): bool
    function markRead(uid: int): void
    function markAllRead(): void
    function dismissToast(uid: int): void
    function pauseToast(uid: int): void
    function resumeToast(uid: int): void
    function activateEntry(uid: int): void
    function invokePrimaryAction(uid: int): void
    function invokeAction(uid: int, actionIndex: int): void
    function closeLive(uid: int): void
    function forgetEntry(uid: int): void
    function forgetGroup(groupKey: string): void
    function clearEntries(): void

`NotificationToastStack.qml` contains no `Timer`. On suspension changes, delegates call facade pause/resume methods. `NotificationToastSurface.qml` owns the existing concrete top-right `PanelWindow`, receives `required NotificationCenter notificationCenter`, `required bool blocked`, and `required real topInset`, and exposes `readonly bool mapped` plus its stack content height. It keeps the stack object alive while the native surface is hidden so paused remaining time survives another overlay.

The exact ownership is shell-level: `shell.qml` creates resident `NotificationCenter` and a separate resident `NotificationToastSurface`, binds the facade into the surface, binds `blocked: root.activeOverlay !== ""`, and supplies the shared top inset. `NotificationCenter` does not own a window.

Use this notification extraction ledger. Root `NotificationCenter.qml` lines 49-84 and 327-389 move to `NotificationLiveSource`; formatting/grouping/action descriptor logic around lines 86-292 moves to presentation policy plus facade forwarding; immutable publication, caps, and pruning around lines 295-441 and 689-864 move to store/policies; focus state around lines 443-472 and 886-942 moves to activation; snapshot construction/tracking around lines 543-599 splits between live source and store; deadline scheduling around lines 618-678 moves to deadline policy/controller; and sound around lines 680-687 and 944-946 moves to sound controller. Preserve the order of release, publication, pruning, sound, and queued focus operations while moving code.

### Tray interfaces

`TrayItemRegistry.qml` is resident and owns all `SystemTray.items` enumeration and per-item status watchers. It publishes replaced attention, active, and passive arrays plus counts and `hasAttention`/`hasItems`. `TrayStateController.qml` owns a `Mode` enum (`Hidden`, `Peek`, `Expanded`), user-pinned/forced-peek intent, and exact current transitions. It receives a typed registry and does not enumerate `SystemTray` itself. `TrayStatePolicy.js` contains pure transition functions used by the controller and tests.

`TrayStatePolicy.js` exports `collapse(hasAttention, peekForced)`, `openFromPeek()`, `openFromControlCenter()`, `forcePeek()`, `close(hasAttention)`, `open()`, `toggle(mode, hasAttention)`, and `attentionChanged(mode, hasAttention, userPinned, peekForced)`. These return plain `{mode, userPinned, peekForced}` records using numeric mode values passed by the controller. `attentionChanged()` may change only `mode`; it returns the supplied `userPinned` and `peekForced` intent unchanged. This is required because an expanded standalone tray is user-pinned while an expanded control-center tray is not, and mode alone cannot distinguish them. The controller delegates every transition to the policy, so the plugin-independent test covers both expanded cases without constructing `TrayItemRegistry`. The policy exactly preserves current transitions rather than inventing a generalized finite-state framework.

Their contracts are:

    // TrayItemRegistry.qml
    readonly property var attentionItems
    readonly property var activeItems
    readonly property var passiveItems
    readonly property int attentionCount
    readonly property int activeCount
    readonly property int passiveCount
    readonly property int itemCount
    readonly property int revision
    readonly property bool hasAttention
    readonly property bool hasItems
    function refresh(): void

    // TrayStateController.qml
    readonly property TrayItemRegistry items
    readonly property int mode
    readonly property bool userPinned
    readonly property bool peekForced
    readonly property bool hasAttention
    readonly property bool hasItems
    function collapseToPeekOrHidden(): void
    function openFromPeek(): void
    function openFromControlCenter(): void
    function toggleFromControlCenter(): void
    function forcePeek(): void
    function close(): void
    function open(): void
    function toggle(): void

`TrayRail.qml` receives typed mode, item registry, native menu, companion flag, forced visibility, and model-active flag. It no longer reads `SystemTray` or an entire state controller. Extract `TrayItemButton.qml` without changing its primary/secondary click, right-click, hold, menu-only, icon, attention, placeholder, or split-area behavior.

Its contract is:

    required property int mode
    required property TrayItemRegistry items
    required property TrayNativeMenu nativeMenu
    required property bool companion
    required property bool forcedVisible
    required property bool delegateModelActive
    readonly property bool expanded
    property bool showPassive: false
    signal dismissRequested()
    signal expandRequested()

Each host owns a separate `TrayNativeMenu.qml` containing its own `QsMenuAnchor`; do not share anchors across windows. It requires `QsWindow window`, exposes `open` and `closePending`, and provides `show(SystemTrayItem item, Item anchorItem)` plus `close()`. `TrayStandaloneSurface.qml` is the concrete resident top-right `PanelWindow` currently embedded in `shell.qml`. It requires `TrayStateController stateController` and `bool blocked`, and exposes `mapped` and `contentHeight`. `TrayCompanion.qml` is an item owned by `ControlCenterSurface`; it requires the state controller, parent `QsWindow`, and panel-open flag, and exposes native-menu open/close-pending state plus `closeNativeMenu()` to unload logic.

### Launcher interfaces

`Launcher.qml` remains the resident facade and IPC owner. Add `LauncherPagingController.qml` as the sole owner of results, columns, rows, page size/count, current page, selected index/entry, clamping, horizontal/vertical movement, page movement, and focus-search request. Preserve the unusual uneven-last-page row behavior exactly.

The launcher facade retains this external contract while replacing its duplicate page fields with aliases/read-only forwarding to the paging controller:

    property bool launcherOpen
    property string launcherQuery
    readonly property var launcherResults
    readonly property bool hasLauncherResults
    readonly property var selectedLauncherEntry
    readonly property ShellScreen activeScreen
    signal launcherOpening()
    signal launcherClosed()
    function openLauncher(query: string): void
    function closeLauncher(): void
    function toggleLauncher(): void
    function launchEntry(entry: var): void
    function setActiveScreen(screen: ShellScreen): ShellScreen
    function setLauncherPresentationScreen(screen: ShellScreen): void

`LauncherPagingController.qml` declares:

    property var results
    property int columns: 4
    property int rows: 3
    readonly property int pageSize
    readonly property int pageCount
    readonly property int page
    readonly property int selectedIndex
    readonly property bool hasResults
    readonly property var selectedEntry
    signal focusSearchRequested()
    function reset(): void
    function clampSelection(): void
    function select(index: int): void
    function setPage(page: int): void
    function moveBy(delta: int): void
    function moveHorizontal(direction: int): void
    function moveVertical(direction: int): void

`LauncherPager.qml` becomes a transient view requiring `LauncherPagingController paging`; it emits `entryActivated(var entry)`, `interactionStarted()`, and `focusGridRequested()`, and keeps `syncPagePosition(page, immediate)`, drag translation, snap animation, indicators, and delegate creation. It contains no second selection/page authority. `LauncherWindow.qml` requires a typed `Launcher controller` and `ShellScreen targetScreen`. It retains concrete surface declarations, handoff guards, focus, blur, query editing, and actual-output publication.

Extract `LauncherOskSession.qml` from `LauncherWindow`. It owns the raw long-running `Process`, fallback timer, touch request, keyboard inset, input-method synchronization, and stop behavior. Its exact contract is:

    required property var inputMethod
    required property bool inputMethodVisible
    required property real inputMethodHeight
    required property bool searchFocused
    required property var command
    required property int fallbackDelayMs
    required property int fallbackHeight
    readonly property bool running
    readonly property bool requestedFromTouch
    readonly property real keyboardInset
    signal showInputPanelRequested()
    signal hideInputPanelRequested()
    function requestFromTouch(): void
    function stop(): void

`LauncherWindow` binds these from `controller.inputMethod`, `controller.inputMethodVisible`, `controller.inputMethodHeight`, `searchInput.activeFocus`, `controller.oskCommand`, `controller.oskFallbackDelayMs`, and `controller.oskFallbackHeight`. It handles show/hide signals by calling the facade's existing input-panel functions. Preserve the initial handoff guard, hiding during reassignment, transient `closed` suppression while actual and target screens differ, stop-before-handoff, and stop-on-destruction behavior.

### Session, volume, and gallery interfaces

`SessionActionController.qml` replaces duplicated action conditionals with one canonical `descriptor(action)` lookup while keeping action identifiers and commands unchanged. Each returned plain action record contains `kind: "action"`, `id`, `title`, `icon`, `busyDescription`, `failureText`, `requiresConfirmation`, and command `argv`; lock and logout argv remain produced by their current machine-specific helpers. It also exposes the canonical `powerMenuEntries` array containing those descriptor records in current display order plus one `{kind: "divider"}` record. Lock and sleep set `requiresConfirmation: false`; restart, shutdown, and logout set it to true. Existing `actionTitle()`, `actionIcon()`, busy/error labels, `run()`, `retry()`, and `dismissError()` delegate to descriptors so callers do not duplicate metadata. `ControlCenterPowerController.menuEntries` forwards `sessionActions.powerMenuEntries`, and its `trigger()` reads `requiresConfirmation` from the selected descriptor rather than maintaining another action list. The session controller uses finite commands. `SessionActionSurface.qml` owns the exact current banner `PanelWindow`, requires its typed controller, and exposes `mapped` and `contentHeight` to shell positioning logic.

`VolumeOverlayController.qml` remains resident. `VolumeOverlayContent.qml` preserves current animation and `presentationVisible` behavior. `VolumeOverlaySurface.qml` requires its typed controller, owns the exact current volume `PanelWindow`, and exposes `mapped`; volume IPC continues to report the concrete surface mapping and controller readiness.

`WidgetGalleryWindow.qml` owns the standalone gallery surface and creates `WidgetGalleryContent.qml`. Extract the inline section into `GallerySection.qml`. Gallery-only menu, toggle, quick-tile menu panel, and quick-toggle tile use their `Gallery*` names and are imported only inside the gallery feature.

The shell computes the toast top inset with the current formula, using the feature surfaces instead of child IDs:

    let offset = 0;
    if (sessionActions.bannerVisible)
      offset = Math.max(offset, sessionActionSurface.contentHeight + Theme.gapSm);
    if (trayState.mode !== TrayFeature.TrayStateController.Mode.Hidden)
      offset = Math.max(offset, traySurface.contentHeight + Theme.gapSm);
    return offset;

`NotificationToastSurface` adds `Theme.overlayMargin` exactly once when positioning the stack. `SessionActionSurface` and `TrayStandaloneSurface` report their content's implicit height without outer overlay margins, matching the old `sessionActionBanner.implicitHeight` and `standaloneTray.implicitHeight` inputs.

## Plan of Work

The implementation uses internal milestones for control, but all code is delivered as one hard-cut change set. Do not commit or present any milestone as a supported intermediate architecture. Do not restart Quickshell. Existing unrelated work-tree changes must remain untouched.

First capture a fresh baseline and make the behavior contracts executable. Create each independently testable target leaf together with its focused test before moving callers: `ControlCenterSectionController`, `LauncherPagingController`, notification deadline/store/action-sanitization policies, `TrayStatePolicy`, and `TrackedCommand`. New focused tests import those target paths immediately; existing tests continue importing old source paths until the final cut so the aggregate baseline remains runnable. Later milestones integrate these already-proven leaves into complete feature graphs rather than introducing their contracts for the first time.

Next create `core/` and add `TrackedCommand`, then migrate finite command logic in staged target feature files. Shared `ui/` files do not have target copies, so the enum type change cannot be staged safely while old consumers still assign strings. Before the cut, target visual files retain their current string style values solely as staging content. The atomic cut changes shared property types, replaces every style literal in target consumers with enum constants, updates the gallery tone model to `{value, label}` records, and removes old consumers together. There is no `var` bridge, dual string/integer mapping, or compatibility adapter. Theme enum tests run only after this atomic conversion.

Then construct each target feature completely while `shell.qml` and `gallery.qml` still instantiate old types. Start with low-coupling session, volume, and gallery features, then launcher and tray, notifications, and finally control center. Use `scripts/with-qml-modules qmllint -E` against target files after each internal milestone. New unused files must never import old production directories or rely on future compatibility wrappers. Do not instantiate a target notification facade before the cut because it would create a second `NotificationServer`; test its pure policies and server-free store fixtures instead. Do not instantiate the complete target control-center host before the cut because its nominally typed notification dependency cannot be satisfied by the old facade. Full graph construction is a hard-cut gate, not a pre-cut harness.

For control center, move stable services first, separate Wi-Fi projection, add state and dedicated controllers, then move visual components/popovers and finally extract panel/surfaces. Keep `ControlCenter.qml` as the coordinator throughout the target implementation. Preserve current close ordering: commit staged audio and brightness, stop timers/scan/discovery, clear ephemeral state, close companion native menus against a still-visible parent, hide surfaces, wait for all readiness conditions, then double-defer release.

For notifications, create pure presentation/deadline policy, live source, immutable store, deadline controller, activation/sound controllers, facade, then presentations. Move raw object access behind the live source before deleting the old implementation. Remove the toast delegate timer only after deadline tests and facade wiring prove central authority.

Finally perform one atomic cut. In one patch or equivalent filesystem transaction, update `shell.qml` and `gallery.qml` to use `qs.features.*`, update all existing test paths, delete old source files, delete all `qmldir` files, and update `README.md` plus `MEMORY.md`. There must be no moment intentionally left as the accepted working tree where entrypoints use a mixture of architectures.

## Milestones

### Milestone 1: Freeze behavior and prove infrastructure

At the end of this milestone, the baseline is recorded, independently testable target leaves exist under their final paths, and `TrackedCommand` plus the temporary-module validation wrapper are proven without changing active entrypoints. Create `ControlCenterSectionController`, `LauncherPagingController`, notification deadline/store/action-sanitization policies, `TrayStatePolicy`, `TrackedProcess`, and `TrackedCommand` alongside focused tests for section transitions, notification deadline selection/due ordering, immutable store policy, launcher paging, tray mode transitions, and finite command replacement/output. Specify the style-enum test now but create it only in the atomic cut after the enum API exists.

Run each new pure test directly and then the existing aggregate suite. Plugin-independent tests must execute rather than skip. `TrackedCommand` and theme component tests may skip in plain `qmltestrunner` only with the same explicit static-plugin reason; validate their committed logic in the resident shell through temporary IPC probes and remove those probes before the hard cut.

This milestone is accepted when all old behavior tests still report zero failures, focused pure tests pass, command output is generation-correct in-process, and a temporary probe tree proves that `scripts/with-qml-modules qmllint -E` resolves `qs.theme` and `qs.icons`. Source manifests remain untouched until the cut.

### Milestone 2: Build shared core, enums, and low-coupling features

At the end of this milestone, target `core/`, session, volume, gallery, and launcher trees are complete but unused by production entrypoints. Move gallery-only controls, extract concrete session/volume surfaces, centralize launcher paging, and isolate OSK session behavior. Keep current style strings in staged visual files and keep both entrypoints old until the cut; the enum conversion is part of Milestone 5.

Lint target files through `scripts/with-qml-modules qmllint -E`; run launcher paging, search policy, volume content, and command tests against target paths. Compare launcher query ordering and paging fixtures against baseline. The active shell must still use old files and continue functioning.

### Milestone 3: Build tray and notification target graphs

At the end of this milestone, tray registry/state/menu/presentation and the complete notification source/store/controller/presentation graph exist under target paths. Notification snapshots contain no QObjects, all actions resolve through the live source by UID/index, one deadline timer exists, activation and sound use finite commands, and the concrete toast surface is feature-owned.

Run tray state, delegate policy, notification policy, deadline, immutable update/retention, and history tests. Use only server-free notification fixtures; never instantiate a second live `NotificationServer` beside production. Inspect target source to prove `NotificationToastStack.qml` has no `Timer` and only `NotificationDeadlineController.qml` owns notification scheduling.

### Milestone 4: Build the control-center target graph

At the end of this milestone, the full transient control-center graph exists under target paths. Wi-Fi model projection is separate, popovers require dedicated controllers, no target file has `required property var controller`, and the two control-center surfaces plus both tray hosts remain distinct.

Do not instantiate the complete target host before the cut. Validate all pure section, tray, Wi-Fi, notification, and process contracts and lint the complete nominal type graph through the generated module mirror. The first complete construction occurs in the atomic cut, when the old graph is replaced rather than duplicated.

### Milestone 5: Execute the hard cut

At the end of this milestone, both entrypoints import target features, shared and target visual APIs use enums, old files and directories are gone, all `qmldir` files are gone, tests point at targets, and current documentation describes the target tree. The running shell must either accept the complete reload or retain its previous valid graph while the source is repaired forward. Do not restart it.

The cut is not accepted merely because files moved. `shell.qml` must contain no `PanelWindow`; every concrete surface must reside in its feature. Production search must find no old directory imports, broad popover controllers, style selector strings, snapshot QObjects, toast timers, or finite raw process implementations.

### Milestone 6: Validate behavior and request human acceptance

Run complete static and automated validation, then exercise non-destructive IPC and inspect Niri surfaces and the user-service journal. Restore the original theme after theme testing. Do not invoke destructive session actions or alter active network/Bluetooth state without user participation.

After automated validation passes, ask the user to execute the manual checklist in `Manual Validation`. Record their report verbatim or accurately summarize it in `Outcomes & Retrospective`. Keep the plan `Code complete` rather than `Implemented` until required manual checks pass; list any unavailable hardware checks explicitly.

## Focused Test Contract

The new tests are executable specifications, not placeholders. Use these function names and minimum cases so discovery and accidental skips are visible.

`tst_control_center_section_controller.qml` contains `test_toggleAndClose`, `test_notificationReturn`, `test_ordinaryNotificationDepartureClearsReturn`, `test_popupDismissGuard`, and `test_reset`. It instantiates only the Qt-based section controller. All five must pass with zero skips.

`tst_launcher_paging_controller.qml` contains `test_emptyAndResultShrink`, `test_selectionClamping`, `test_setPageMovesSelection`, `test_horizontalCrossPage`, `test_unevenLastPageRows`, and `test_verticalFocusBoundary`. All six must pass with zero skips and deterministic object fixtures.

`tst_notification_deadline_policy.qml` contains `test_noDeadlines`, `test_minimumVisibleDeadline`, `test_hiddenToastIgnored`, `test_pausedToastKeepsProtocolDeadline`, `test_simultaneousDueOrdering`, `test_overdueSchedulesImmediateWake`, and `test_closedEntriesIgnored`. The closed-entry case supplies stale future and overdue deadlines, includes the UID in `toastUids`, and requires `nextDeadline()` to return zero and both due lists to remain empty. All seven must pass with zero skips using a fixed `now`.

`tst_notification_store_policy.qml` contains `test_updateByUidIsImmutable`, `test_unknownUidDoesNotPublish`, `test_retentionKeepsVisibleTransient`, `test_retentionCapsPersistentHistory`, `test_prunedUidPartition`, `test_actionRecordsContainNoObjects`, and `test_closedEntriesLoseActions`. All seven must pass with zero skips. The closed-entry fixture also verifies zero toast/protocol deadlines and paused remainder. Action fixtures must pass through the production action-sanitization helper before inspection rather than being hand-built expected output. Production in-process validation additionally verifies no `QObject`-backed value appears.

`tst_tray_state_policy.qml` contains `test_attentionTransitions`, `test_forcedPeekTransitions`, `test_pinnedOpenAndClose`, `test_controlCenterOpenIsNotPinned`, `test_attentionWhileExpandedPreservesIntent`, and `test_toggle`. The expanded-attention case exercises both user-pinned and control-center-expanded states and requires `userPinned` to remain unchanged. All six must pass with zero skips.

`tst_tracked_command.qml` contains `test_outputMatchesGeneration`, `test_sameTurnReplacementRunsLatest`, `test_runningReplacementKeepsPending`, and `test_invalidCommandFailsOnce`. On a package with loadable Quickshell plugins all four execute; on this package each explicitly skips with the static-plugin reason while init/cleanup still pass. The resident validation harness runs equivalent output and replacement assertions.

`tst_theme_enums.qml` contains `test_defaultsAndDistinctValues`, `test_textToneAndSizeMappings`, `test_surfaceToneMappings`, `test_controlVariantsAndQuickTileForwarding`, and `test_galleryToneModelUsesEnumValues`. The gallery case requires every tone model row to be a `{value, label}` record with a numeric enum value and readable string label. On this package these may explicitly skip for the static plugin, but the resident validation harness must run the same assertions against production types and report no failures.

Extend `tst_notification_policy.qml` with `test_actionDescriptors` and `test_primaryActionFallback`, both pure and non-skipping. Existing test files retain every current case. After the atomic cut adds the final theme test, run every focused file and the aggregate suite once, record the exact pass/skip total in `Artifacts and Notes`, then rerun the aggregate suite and require exactly that total for the remainder of the plan. A plugin-independent focused file with any skip is a failure even when the aggregate exit status is zero.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`.

1. Capture the work-tree baseline without modifying or cleaning it:

       date -u +%Y-%m-%dT%H:%M:%SZ
       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" status \
         --short --untracked-files=all -- .
       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff -- .
       qs --version
       qmllint --version
       qmllint -I . \
         shell.qml gallery.qml ControlCenter.qml ControlCenterHost.qml \
         NotificationCenter.qml NotificationToastStack.qml \
         Launcher.qml LauncherWindow.qml LauncherPager.qml \
         LauncherSearchModel.qml LauncherTile.qml FocusedOutputResolver.qml \
         TrayRail.qml TrayStateController.qml \
         VolumeOverlay.qml VolumeOverlayController.qml \
         SessionActionController.qml SessionActionBanner.qml \
         WidgetGallery.qml WidgetGalleryWindow.qml \
         controlcenter/*.qml services/*.qml theme/*.qml icons/*.qml \
         ui/primitives/*.qml ui/controls/*.qml ui/patterns/*.qml
       qmltestrunner -input tests -o -,txt

   Expect lint exit zero with no output and at least the authoring test baseline of 42 passes, zero failures, and five known plugin-dependent skips. If baseline behavior or test results differ, record the difference in `Surprises & Discoveries` before editing.

2. Record live state and persist the diagnostics start time across independent agent shell invocations:

       validation_start_file="/tmp/quickshell-ep008-validation-start"
       date --iso-8601=seconds | tee "$validation_start_file"
       test -s "$validation_start_file"
       qs ipc call ui controlCenterLoaded
       qs ipc call ui controlCenterPendingOperations
       qs ipc prop get launcher presentationLoaded
       qs ipc prop get launcher presentationOutput
       qs ipc prop get volume surfaceMapped
       qs ipc prop get volume ready
       niri msg -j layers

   If `niri msg -j layers` is unsupported, use the equivalent read-only layer inspection command available on the installed Niri version and record it in this plan. Do not attempt to capture the theme through `qs ipc call theme current`; the current untyped function returns void over IPC. The temporary typed validation property added later captures it safely before any toggle.

   Capture a representative pre-cut surface matrix for later comparison:

       surface_baseline="/tmp/quickshell-ep008-surfaces-before"
       mkdir -p "$surface_baseline"
       niri msg -j layers > "$surface_baseline/idle.json"

       qs ipc call tray peek
       sleep 0.25
       niri msg -j layers > "$surface_baseline/tray-peek.json"
       qs ipc call tray open
       sleep 0.25
       niri msg -j layers > "$surface_baseline/tray-expanded.json"
       qs ipc call tray close

       qs ipc call ui showControlCenter
       sleep 0.25
       niri msg -j layers > "$surface_baseline/control-center-open.json"
       qs ipc call ui hideControlCenter
       niri msg -j layers > "$surface_baseline/control-center-closed.json"
       loaded=""
       pending=""
       for attempt in {1..200}; do
         loaded="$(qs ipc call ui controlCenterLoaded)"
         pending="$(qs ipc call ui controlCenterPendingOperations)"
         if [[ "$loaded" == "false" && "$pending" == "0" ]]; then
           break
         fi
         sleep 0.05
       done
       if [[ "$loaded" != "false" || "$pending" != "0" ]]; then
         printf 'control center did not settle: loaded=%s pending=%s\n' \
           "$loaded" "$pending" >&2
         exit 1
       fi
       printf 'loaded=%s\npending=%s\n' "$loaded" "$pending" \
         > "$surface_baseline/control-center-settled-ipc.txt"

       qs ipc call launcher open
       sleep 0.25
       niri msg -j layers > "$surface_baseline/launcher-open.json"
       qs ipc call launcher close

       qs ipc call volume flash
       sleep 0.2
       niri msg -j layers > "$surface_baseline/volume-visible.json"
       sleep 1.5
       niri msg -j layers > "$surface_baseline/volume-settled.json"

       notify-send -a EP008 "EP008 surface baseline" "Normal toast"
       sleep 0.2
       niri msg -j layers > "$surface_baseline/notification-toast.json"

   Record the directory and summarize namespaces, layer, keyboard interactivity, output, and surface count in `Artifacts and Notes`. The closed layer capture is the immediate mapping assertion; the settled IPC file is a separate eventual-unload assertion. Record drain duration if useful, but never compare it for equality because scheduler and hardware-command timing are not behavior contracts. Do not infer QObject lifetime from mapped-layer output.

3. Create a pre-cut archive because the work tree contains unrelated changes and destructive Git recovery is forbidden:

       archive="/tmp/quickshell-ep008-precut-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
       tar --exclude='./.git' -czf "$archive" .
       printf '%s\n' "$archive"

   Record the path in `Artifacts and Notes`. Do not use `git reset`, `git checkout --`, or any command that discards unrelated changes.

4. Create the independently testable target leaves under their final paths before adding tests that import them. Create these files now even though their complete feature graphs arrive in later milestones:

       core/processes/TrackedProcess.qml
       core/processes/TrackedCommand.qml
       features/controlcenter/controllers/ControlCenterSectionController.qml
       features/launcher/LauncherPagingController.qml
       features/notifications/policies/NotificationDeadlinePolicy.js
       features/notifications/policies/NotificationStorePolicy.js
       features/notifications/policies/NotificationPolicy.js
       features/tray/policies/TrayStatePolicy.js

   `TrackedProcess.qml` is a semantic move of the current helper. Stage the target `NotificationPolicy.js` from the current policy, then add the same pure action-sanitization exports to the current and target copies so the old oracle and target fixture cannot disagree before the cut. Add these focused tests under `tests/`, and make each new test import its target leaf immediately:

       tst_control_center_section_controller.qml
       tst_launcher_paging_controller.qml
       tst_notification_deadline_policy.qml
       tst_notification_store_policy.qml
       tst_tray_state_policy.qml
       tst_tracked_command.qml

   Extend `tst_notification_policy.qml` for plain action descriptors and sanitization. Keep all existing test filenames and their old imports until the cut. Tests must use deterministic `now` values, fixture arrays, and stub objects rather than live notifications, real tray items, desktop applications, or hardware. Run every plugin-independent focused test now and then the aggregate suite; `tst_tracked_command.qml` may only produce its explicit static-plugin skips:

       for test_file in \
         tests/tst_control_center_section_controller.qml \
         tests/tst_launcher_paging_controller.qml \
         tests/tst_notification_deadline_policy.qml \
         tests/tst_notification_store_policy.qml \
         tests/tst_tray_state_policy.qml \
         tests/tst_notification_policy.qml; do
         QT_QPA_PLATFORM=offscreen qmltestrunner \
           -input "$test_file" -o -,txt || exit 1
       done
       QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -o -,txt

   Do not create `tst_theme_enums.qml` yet; Step 14 adds it atomically with the enum API and target consumer conversion.

5. Add `scripts/with-qml-modules` with the exact temporary-mirror behavior in `Interfaces and Dependencies`, make it executable, and prove it against both singletons:

       chmod 0755 scripts/with-qml-modules
       probe_file="$(mktemp --suffix=.qml)"
       cleanup_ep008_probe() { rm -f -- "$probe_file"; }
       trap cleanup_ep008_probe EXIT
       printf '%s\n' \
         'import QtQuick' \
         'import qs.theme' \
         'import qs.icons as Icons' \
         'Item {' \
         '  property color textColour: Theme.text' \
         '  property string iconSource: Icons.IconResolver.glyphSource("wifi")' \
         '}' > "$probe_file"
       scripts/with-qml-modules qmllint -E "$probe_file"
       cleanup_ep008_probe
       trap - EXIT

   Expect exit zero. The only permitted stderr output is Qt 6.11.1's exact informational banner beginning `Using import directories passed from environment variable "QML_IMPORT_PATH":`; any warning or other diagnostic fails the probe. `test -x scripts/with-qml-modules` must succeed, and `test -z "$(rg --files -g qmldir .)"` will still fail before the cut only because the five existing source manifests remain; the wrapper must create no additional source manifest.

   Lint the leaf QML files now that root imports resolve. Update the tracked-process test's dynamic URL to `../core/processes/TrackedProcess.qml` only during the final cut; until then, test the new command directly and rerun the aggregate suite through the wrapper:

       scripts/with-qml-modules qmllint -E \
         core/processes/*.qml \
         features/controlcenter/controllers/ControlCenterSectionController.qml \
         features/launcher/LauncherPagingController.qml
       scripts/with-qml-modules env QT_QPA_PLATFORM=offscreen \
         qmltestrunner -input tests/tst_tracked_command.qml -o -,txt
       scripts/with-qml-modules env QT_QPA_PLATFORM=offscreen \
         qmltestrunner -input tests -o -,txt

6. Leave shared UI selector properties and all staged visual selector assignments as current strings until the atomic cut. Add the final enum declarations, integer properties, target assignments, gallery `{value, label}` tone records, and `tst_theme_enums.qml` together in that cut. Do not introduce a temporary shared-UI copy or string/integer adapter.

7. Create all target directories and stage low-coupling feature files according to `Target Tree` and `Exact Move and Removal Map`. Use `qs.*` for QML directories and relative paths for JavaScript. Do not update `shell.qml`, `gallery.qml`, existing test imports, or delete old files yet.

8. Integrate the already-proven launcher paging controller and implement OSK extraction. Run:

       qmltestrunner -input tests/tst_launcher_paging_controller.qml -o -,txt
       qmltestrunner -input tests/tst_launcher_search_policy.qml -o -,txt
       scripts/with-qml-modules qmllint -E features/launcher/*.qml

   The search-policy test still exercises the old policy as a behavior oracle before the cut. Compare the target policy's exported functions and formulas against that source and lint it now; the committed test import changes to the target policy in the cut and must then produce identical results.

9. Integrate the already-proven tray state policy, then implement the registry, controller, native menu, extracted item button, companion, and standalone surface. Run:

       qmltestrunner -input tests/tst_tray_state_policy.qml -o -,txt
       qmltestrunner -input tests/tst_delegate_model_policy.qml -o -,txt
       scripts/with-qml-modules qmllint -E features/tray/*.qml

10. Move control-center services into target paths, add `WifiModelProjection.qml`, and migrate finite command users to `CoreProcesses.TrackedCommand`. Keep only Bluetooth discovery on `TrackedProcess`. Run the existing Wi-Fi policy test against the old policy oracle, compare target exports/formulas exactly, lint target service files, and switch the committed test import only in the final cut; its results must remain identical.

11. Integrate the already-proven notification deadline/store/action-sanitization policies, then add presentation policy, live source, store, deadline controller, activation, sound, facade, toast content, and surface. Never instantiate the target `NotificationLiveSource` while the production server is active. Test policy/store logic with stubs and lint through `scripts/with-qml-modules`.

12. Integrate the already-proven section controller, then add resident `ControlCenterState`, the remaining dedicated controllers, panel, feature components, renamed popovers, and concrete surfaces. Do not instantiate the full host before the cut. Re-run the section controller and all pure policies independently, and use generated module metadata to lint nominal typed dependencies.

13. Before the cut, lint every target and shared production file:

       scripts/with-qml-modules qmllint -E \
         ./features/**/*.qml \
         ./core/**/*.qml \
         ./ui/**/*.qml \
         ./theme/*.qml \
         ./icons/*.qml

   Expect exit zero. No warning indicating an unknown type, missing required property, unqualified controller member, bad enum, or unresolved import is acceptable.

14. Perform one atomic patch that does all of the following:

- Switches `shell.qml` to `qs.features.controlcenter`, `launcher`, `notifications`, `session`, `tray`, and `volume` imports and creates only feature-owned facades/surfaces.
- Switches `gallery.qml` to `qs.features.gallery`.
- Converts `UiText`, `UiSurface`, `Button`, `IconButton`, `MenuItem`, and `QuickTileFrame` selector properties plus every target consumer from strings to the enums in this plan, including gallery tone `{value, label}` records.
- Adds `tests/tst_theme_enums.qml` against the now-existing enum API.
- Updates every existing test import and dynamic component URL to target paths.
- Deletes every old production source listed in the move map.
- Deletes all five `qmldir` files.
- Removes empty `controlcenter/` and `services/` directories.
- Updates `README.md`, `MEMORY.md`, and any current `TODO.md` path references without changing historical ExecPlans.

15. Immediately lint both entrypoints and the full graph:

       scripts/with-qml-modules qmllint -E \
         ./shell.qml ./gallery.qml \
         ./features/**/*.qml \
         ./core/**/*.qml \
         ./ui/**/*.qml \
         ./theme/*.qml \
         ./icons/*.qml \
         ./tests/*.qml

16. Run hard-cut residual checks. First prove every required target exists and every obsolete path is gone; brace expansion is intentional and runs under the system Zsh:

       required_paths=(
         shell.qml gallery.qml scripts/with-qml-modules
         core/models/DelegateModelPolicy.js
         core/processes/{TrackedProcess,TrackedCommand}.qml
         features/controlcenter/{ControlCenter,ControlCenterHost,ControlCenterState,ControlCenterPanel,ControlCenterSurface,ControlCenterBackdropSurface}.qml
         features/controlcenter/controllers/{ControlCenterSectionController,ControlCenterAudioController,ControlCenterBrightnessController,ControlCenterLightingController,ControlCenterWifiController,ControlCenterBluetoothController,ControlCenterProfileController,ControlCenterKeyboardController,ControlCenterPowerController,ControlCenterNotificationsController}.qml
         features/controlcenter/components/{ControlCenterSectionPopup,ControlCenterPopover,HeroClock,NotificationSummaryTile}.qml
         features/controlcenter/popovers/{AudioOutputsPopover,BluetoothDevicesPopover,NotificationHistoryPopover,SessionActionsPopover,WifiNetworksPopover}.qml
         features/controlcenter/policies/NotificationHistoryPolicy.js
         features/controlcenter/services/{BluetoothService,BrightnessService,LightingService,WifiService,WifiModelProjection}.qml
         features/controlcenter/services/WifiModelPolicy.js
         features/gallery/{WidgetGalleryContent,WidgetGalleryWindow}.qml
         features/gallery/components/{GalleryMenu,GalleryQuickTileMenuPanel,GalleryQuickToggleTile,GallerySection,GalleryToggle}.qml
         features/launcher/{Launcher,LauncherWindow,LauncherOskSession,LauncherPagingController,LauncherPager,LauncherResultTile,LauncherSearchModel,FocusedOutputResolver}.qml
         features/launcher/policies/LauncherSearchPolicy.js
         features/notifications/{NotificationCenter,NotificationLiveSource,NotificationStore,NotificationDeadlineController,NotificationActivationController,NotificationSoundController,NotificationToastSurface,NotificationToastStack}.qml
         features/notifications/components/NotificationContentImage.qml
         features/notifications/policies/{NotificationPolicy,NotificationPresentationPolicy,NotificationDeadlinePolicy,NotificationStorePolicy}.js
         features/session/{SessionActionController,SessionActionBanner,SessionActionSurface}.qml
         features/tray/{TrayStateController,TrayItemRegistry,TrayNativeMenu,TrayRail,TrayItemButton,TrayCompanion,TrayStandaloneSurface}.qml
         features/tray/policies/TrayStatePolicy.js
         features/volume/{VolumeOverlayController,VolumeOverlayContent,VolumeOverlaySurface}.qml
         icons/IconResolver.qml theme/Theme.qml
         ui/primitives/{ResolvedIconImage,UiIcon,UiScrim,UiSurface,UiText}.qml
         ui/controls/{Button,Divider,IconButton,MenuItem,PopoverMenuAction,PopoverSurface,Slider,StatusChip}.qml
         ui/patterns/{QuickSelectorTile,QuickTileFrame,QuickToggleMenuTile}.qml
         tests/{tst_control_center_section_controller,tst_launcher_paging_controller,tst_notification_deadline_policy,tst_notification_store_policy,tst_tray_state_policy,tst_tracked_command,tst_theme_enums}.qml
       )
       for path in "${required_paths[@]}"; do
         if [[ ! -e "$path" ]]; then
           printf 'missing required target: %s\n' "$path" >&2
           exit 1
         fi
       done

       obsolete_paths=(
         ControlCenter.qml ControlCenterHost.qml
         Launcher.qml LauncherWindow.qml LauncherPager.qml
         LauncherSearchModel.qml LauncherTile.qml FocusedOutputResolver.qml
         LauncherSearchPolicy.js NotificationCenter.qml
         NotificationToastStack.qml NotificationPolicy.js
         NotificationHistoryPolicy.js TrayStateController.qml TrayRail.qml
         SessionActionController.qml SessionActionBanner.qml
         VolumeOverlay.qml VolumeOverlayController.qml
         WidgetGallery.qml WidgetGalleryWindow.qml DelegateModelPolicy.js
         controlcenter services
         ui/controls/{FocusPopup,HeroClock,Menu,Toggle}.qml
         ui/patterns/{HeroSheetPopover,NotificationContentImage,QuickTileMenuPanel,QuickToggleTile}.qml
       )
       for path in "${obsolete_paths[@]}"; do
         if [[ -e "$path" ]]; then
           printf 'obsolete path remains: %s\n' "$path" >&2
           exit 1
         fi
       done

   Then run source invariants. Every command must produce no matches unless an exception is stated. Quoted production imports are allowed only for relative `.js` files with uppercase aliases; same-directory QML types need no import and every other QML directory uses `qs.*`:

       test -z "$(rg --files -g qmldir .)"
       test -z "$(rg -n 'required property var controller' features)"
       test -z "$(rg -n '\bPanelWindow\b' shell.qml)"
       test "$(rg -l '\bTimer\s*\{' features/notifications)" = \
         "features/notifications/NotificationDeadlineController.qml"
       test -z "$(rg -n 'entry\.notification|notification:\s*notification' \
         features/notifications)"
       test -z "$(rg -n \
         'property\s+string\s+(tone|size|variant|activeStyle|textTone)\b' \
         features core ui shell.qml gallery.qml)"
       legacy_selector_literals='primary|muted|subtle|accent|onAccent|xs|sm|md|lg|xl|panel|panelOverlay|raised|submenu|field|fieldAlt|toggleOff|toggleOn|chip|secondary|filled|minimal|indicator'
       test -z "$(rg -n --glob '*.qml' \
         "['\"](${legacy_selector_literals})['\"]" \
         features ui shell.qml gallery.qml)"
       test -z "$(rg -n --pcre2 \
         "\b(tone|size|variant|activeStyle|textTone)\s*:[^\n]*(?:['\"]|\bString\s*\()" \
         features ui shell.qml gallery.qml)"
       relative_qml_imports="$(
         rg -n --pcre2 \
           '^import\s+"(?![^"]+\.js"\s+as\s+[A-Z][A-Za-z0-9_]*\s*$)[^"]+"' \
           features core ui theme icons shell.qml gallery.qml || true
       )"
       test -z "$relative_qml_imports"
       test -z "$(rg -n 'ep008Validation|Ep008Validation' \
         shell.qml features tests)"

   `tst_theme_enums.qml` and the resident enum harness additionally require each gallery tone-model value to be numeric. Inspect process classifications rather than requiring no matches:

       rg -n '\bTrackedProcess\s*\{|\bProcess\s*\{|\bStdioCollector\s*\{' \
         features core

   Expected raw/interactive process ownership is limited to `TrackedProcess.qml`, `TrackedCommand.qml`, Bluetooth discovery, and launcher OSK. All other finite owners use `TrackedCommand`. Also inspect `rg -n '^\s*required property' features/controlcenter/popovers`; each popover may require only its dedicated typed controller plus presentation-local primitive values explicitly named in its contract, never a facade/service locator.

17. Run focused and complete tests:

       for test_file in tests/tst_*.qml; do
         scripts/with-qml-modules qmltestrunner \
           -input "$test_file" -o -,txt || exit 1
       done
       scripts/with-qml-modules qmltestrunner -input tests -o -,txt

   Require zero failures. First verify every function in `Focused Test Contract` was discovered and that every plugin-independent focused file has zero skips. Record the first complete post-cut aggregate pass/skip totals in `Artifacts and Notes`, immediately rerun the aggregate command, and require exact equality with those recorded totals. Every skip must state the known unavailable-plugin reason or another environment limitation documented in this plan; the original 42-pass total is only the pre-refactor floor, not final acceptance.

18. Verify live reload without restarting Quickshell:

       qs ipc call ui controlCenterLoaded
       qs ipc call ui controlCenterPendingOperations
       qs ipc prop get launcher presentationLoaded
       qs ipc prop get launcher presentationOutput
       qs ipc prop get volume surfaceMapped
       qs ipc prop get volume ready

   If IPC is temporarily unavailable, inspect the journal, repair source forward, and wait for Quickshell's normal reload. Do not restart the service.

19. Add a temporary post-cut resident validation harness, run it, and remove it before continuing. Create `features/validation/Ep008Validation.qml` as an `Item` that imports production theme/UI/gallery/core/notification types, requires the resident `NotificationCenter notificationCenter`, and exposes `readonly property string themeName: Theme.current`, `readonly property int serial`, writable `property string result`, `runThemeEnums()`, `runNotificationSnapshots()`, and asynchronous `runTrackedCommand()`. Every run increments `serial` before doing work, immediately publishes `{"name":"<check>","serial":N,"pending":true}`, and eventually publishes the same name/serial with `pending:false`, `ok`, and `failures`. `runThemeEnums()` performs the same five assertion groups as `tst_theme_enums.qml`, creating and destroying only the minimal hidden gallery fixture needed to inspect its tone model. `runNotificationSnapshots()` recursively walks entries, action arrays, and nested plain records and rejects values for which `Qt.isQtObject(value)` is true. `runTrackedCommand()` uses one production `TrackedCommand` to check exact stdout/stderr, same-turn replacement, running replacement, continuous pending, and invalid-command single failure.

   Temporarily import and instantiate that component in `shell.qml`, and add this IPC shape:

       IpcHandler {
         target: "ep008Validation"
         readonly property string themeName: ep008Validation.themeName
         readonly property int serial: ep008Validation.serial
         readonly property string result: ep008Validation.result
         function runThemeEnums(): void { ep008Validation.runThemeEnums(); }
         function runNotificationSnapshots(): void {
           ep008Validation.runNotificationSnapshots();
         }
         function runTrackedCommand(): void { ep008Validation.runTrackedCommand(); }
       }

   Bind `notificationCenter: notifications` on the temporary component instance in `shell.qml`.

   After live reload, run:

       original_theme="$(qs ipc prop get ep008Validation themeName)"
       case "$original_theme" in graphite|dawn) ;; *) exit 1 ;; esac
       restore_ep008_theme() { qs ipc call theme set "$original_theme"; }
       trap restore_ep008_theme EXIT

       before="$(qs ipc prop get ep008Validation serial)"
       qs ipc call ep008Validation runThemeEnums
       result="$(qs ipc prop get ep008Validation result)"
       jq -e --argjson before "$before" \
         '.name == "theme" and .serial > $before and
          .pending == false and .ok == true and (.failures | length) == 0' \
         <<< "$result" || exit 1

       qs ipc call theme toggle
       before="$(qs ipc prop get ep008Validation serial)"
       qs ipc call ep008Validation runThemeEnums
       result="$(qs ipc prop get ep008Validation result)"
       jq -e --argjson before "$before" \
         '.name == "theme" and .serial > $before and
          .pending == false and .ok == true and (.failures | length) == 0' \
         <<< "$result" || exit 1
       qs ipc call theme set "$original_theme"
       test "$(qs ipc prop get ep008Validation themeName)" = "$original_theme"

       before="$(qs ipc prop get ep008Validation serial)"
       qs ipc call ep008Validation runNotificationSnapshots
       result="$(qs ipc prop get ep008Validation result)"
       jq -e --argjson before "$before" \
         '.name == "snapshots" and .serial > $before and
          .pending == false and .ok == true and (.failures | length) == 0' \
         <<< "$result" || exit 1

       before="$(qs ipc prop get ep008Validation serial)"
       qs ipc call ep008Validation runTrackedCommand
       for attempt in {1..100}; do
         result="$(qs ipc prop get ep008Validation result)"
         if jq -e --argjson before "$before" \
           '.name == "command" and .serial > $before and .pending == false' \
           >/dev/null 2>&1 <<< "$result"; then
           break
         fi
         sleep 0.05
       done
       jq -e --argjson before "$before" \
         '.name == "command" and .serial > $before and
          .pending == false and .ok == true and (.failures | length) == 0' \
         <<< "$result" || exit 1
       restore_ep008_theme
       trap - EXIT

   Both theme results, the snapshot result, and the final command result must contain `"ok":true` and an empty failures array. The second enum run proves both palettes. Restore the original theme even if an assertion fails. Then remove the temporary component, import, instance, and IPC handler in one edit, wait for live reload, and require:

       test -z "$(rg -n 'ep008Validation|Ep008Validation' \
         shell.qml features tests)"

20. Run the non-destructive smoke sequence:

       qs ipc call ui showControlCenter
       qs ipc call ui controlCenterLoaded
       qs ipc call ui hideControlCenter
       qs ipc call tray peek
       qs ipc call tray open
       qs ipc call tray close
       qs ipc call launcher search __ep008_no_match__
       qs ipc call launcher close
       qs ipc call volume flash

   Wait for animations and drains where appropriate. After control-center close, `controlCenterLoaded()` must eventually return false and `controlCenterPendingOperations()` must return zero.

21. Capture and compare the post-cut Niri surface matrix. Set `surface_baseline=/tmp/quickshell-ep008-surfaces-before` and `surface_after=/tmp/quickshell-ep008-surfaces-after`, repeat the exact state/capture and eventual-unload sequence from Step 2 with the latter destination, then compare only the normalized surface contract and terminal IPC state:

       states=(idle tray-peek tray-expanded control-center-open \
         control-center-closed launcher-open volume-visible volume-settled \
         notification-toast)
       for state in "${states[@]}"; do
         diff -u \
           <(jq -S 'map({namespace, output, layer, keyboard_interactivity}) | sort_by(.namespace, .output, .layer, .keyboard_interactivity)' \
             "$surface_baseline/$state.json") \
           <(jq -S 'map({namespace, output, layer, keyboard_interactivity}) | sort_by(.namespace, .output, .layer, .keyboard_interactivity)' \
             "$surface_after/$state.json") || exit 1
       done
       diff -u \
         "$surface_baseline/control-center-settled-ipc.txt" \
         "$surface_after/control-center-settled-ipc.txt"

   For each capture record surface count, namespace, output, layer, and keyboard interactivity. Immediately after control-center close there must be zero mapped control-center layers even if two `PanelWindow` QObjects remain in the loader while commands drain. The separately polled terminal state must be `loaded=false` and `pending=0`; do not compare how many polling attempts it took. The launcher and volume namespaces must match their pre-cut baseline, and no state may add a duplicate feature surface. If unrelated surfaces change between captures, filter only the affected unrelated namespace, explain it in `Surprises & Discoveries`, and retain exact comparison for all Quickshell namespaces.

22. Inspect new runtime diagnostics only. Recover the persisted timestamp rather than relying on shell state from Step 2:

       validation_start_file="/tmp/quickshell-ep008-validation-start"
       test -s "$validation_start_file"
       validation_start="$(< "$validation_start_file")"
       test -n "$validation_start"
       journalctl --user -u quickshell.service \
         --since "$validation_start" --no-pager

   Search the captured output for `QQml`, `Cannot assign`, `is not a type`, `ReferenceError`, `TypeError`, `Binding loop`, failed required properties, and process errors. Explain known unrelated messages; no new source/type/runtime error is acceptable.

23. Verify diff integrity and scope:

       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff --check -- .
       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" status \
         --short --untracked-files=all -- .
       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff --stat -- .
       git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff -- .

   Confirm unrelated pre-existing changes are preserved. Do not commit unless the user explicitly asks.

24. Ask the user to complete `Manual Validation`. Record the response in this plan. If the user reports a regression, keep the relevant progress item open, add the evidence under `Surprises & Discoveries`, repair forward, rerun automated gates, and ask for the affected manual checks again.

## Validation and Acceptance

Static acceptance requires every production and test QML file to pass `scripts/with-qml-modules qmllint -E` without unknown type, missing property, import, enum, or binding-scope errors. Qt 6.11.1's single informational `QML_IMPORT_PATH` banner is permitted; every other lint diagnostic is not. Generated temporary manifests are validation artifacts only; no source `qmldir` may remain. The positive target ledger and negative obsolete-path ledger in Step 16 must both pass. Every quoted production import must be a relative `.js` import with an uppercase alias; all QML directories use `qs.*`. Root `shell.qml` must own composition and IPC coordination but no `PanelWindow` declaration.

Architecture acceptance requires all target files in `Target Tree`, no old production duplicates, and dependency direction matching `Dependency and Import Rules`. Concrete surfaces must be feature-owned and remain concrete. `MenuItem` and `PopoverMenuAction` remain separate. Gallery-only components must not remain under `ui/`. The Wi-Fi service and projection must be separate. Popovers must use dedicated typed controllers. `ControlCenterPanel.qml` must not import or parse a global system service. Theme/style selector APIs must use enums with no in-tree string assignments, no legacy selector literals, and numeric gallery tone-model values.

Process acceptance requires `TrackedCommand` to preserve generation and replacement semantics and capture matching stdout/stderr. Finite commands use it. Bluetooth discovery still accepts `scan on`, `scan off`, and `quit` through interactive `TrackedProcess`; launcher OSK still starts and stops as a session. Control-center `pendingOperationCount` preserves its existing tracked-operation formula and IPC behavior. `readyToUnload` is the broader safety gate that additionally covers process running state, Wi-Fi readiness, commits, confirmation/read/refresh timers, and follow-up work so no process is destroyed mid-completion.

Control-center acceptance requires exact section toggle and notification-return behavior, dismissal focus restoration, Wi-Fi credential clearing, power confirmation clearing, discovery stop, initial load labels, staged volume/brightness commits, persistent completion messages, and delayed unload. Closing while a command is active must hide surfaces immediately but retain the graph until command, refresh, menu, and surface conditions settle. The companion native menu closes while its parent remains valid.

Notification acceptance requires normal/replacement/read/group/action behavior, exact retention caps, transient eviction, critical/sticky and positive-timeout behavior, bounded fields/images, sound suppression on replacement generations, and Niri focus fallback. Snapshots contain no QObjects. One timer schedules both deadline classes. Pausing a toast suspends only toast expiry, never protocol expiry. Simultaneously due items are all processed before rescheduling. Closing an entry removes its toast, clears both deadlines and paused remainder, and makes stale closed-record deadlines invisible to the deadline policy. Toast stack destruction is not used as suspension.

Tray acceptance requires identical hidden/peek/expanded transitions, attention-driven peek, forced peek, pinned behavior, passive expansion, item status partitioning, primary/right-click/hold/menu-only behavior, and separate native menus. Attention changes while expanded must preserve whether the tray was user-pinned or opened by the control center. Both standalone and companion hosts remain, but only the usable host instantiates delegates.

Launcher acceptance requires exact search ordering and usage state, pending-open cancellation, one presentation on the focused output, screen disconnect/handoff behavior, paging and uneven last-page movement, keyboard and pointer activation, touch OSK fallback, and presentation unload on close. Empty, ordinary, and leading-`!` queries must match baseline semantics.

Surface acceptance requires the same normalized Niri layer count and namespace/output/layer/keyboard-interactivity properties for each state: no idle volume surface, one launcher surface only while open, two mapped control-center surfaces only while the panel is open, zero mapped control-center surfaces immediately after close even if both QObjects remain alive while draining, one usable tray host, and toast/session stacking with unchanged offsets. Control-center IPC must eventually reach `loaded=false` and `pending=0`; elapsed drain time is diagnostic rather than an equality gate. No generic base may obscure or alter these declarations.

Automated acceptance requires zero failed tests and no loss of existing cases. Expected plugin skips must remain explicit. Runtime acceptance requires successful IPC calls, eventual control-center unload, original theme restoration, and no new QML errors in the journal. Do not claim memory improvement; this plan targets structure, and strict lifetime preservation should keep memory behavior equivalent rather than lower.

## Manual Validation

After automated gates pass, ask the user to validate the following against the live shell. Do not restart Quickshell for this request.

1. Open and close the control center from the normal keybinding. Confirm focus, backdrop dismissal, Escape behavior, panel position, and animation are unchanged.
2. Open every control-center section: power/session, audio outputs, Wi-Fi, Bluetooth, power profile, lighting, and notifications. Confirm a second activation closes it and notification return restores the prior section.
3. Change audio volume and brightness through their sliders, including a quick drag followed immediately by close. Confirm the final value commits.
4. Open Wi-Fi, rescan, inspect ordering and labels, and cancel a password prompt if safely available. Do not change the active network unless desired.
5. Start and stop Bluetooth discovery and inspect connected/available device rows if hardware is available. Do not pair or disconnect unless desired.
6. Exercise the tray as standalone peek/expanded and as the control-center companion. Open at least one native tray menu, close the control center, and confirm no orphan menu or stuck loaded host remains.
7. Exercise notification classes with the following fixtures, provided the installed `notify-send` supports `-p`, `-r`, `-h`, and `-A`:

       notify-send -a EP008 "EP008 normal" "Default timeout"

       replacement_id="$(notify-send -p -a EP008 "EP008 replace" "generation one")"
       notify-send -r "$replacement_id" -a EP008 \
         "EP008 replace" "generation two"

       notify-send -a EP008 -t 0 \
         "EP008 persistent" "Toast leaves; history remains"
       notify-send -a EP008 -t 0 -h boolean:transient:true \
         "EP008 transient" "Sticky until dismissed or displaced"
       notify-send -a EP008 -t 0 -u critical \
         "EP008 critical" "Sticky critical notification"
       notify-send -a EP008 -A default=Open -A secondary=Secondary \
         "EP008 actions" "Invoke each action from history"

   The normal notification displays and follows default timing. The replacement updates one existing entry without replaying sound or changing read state. The persistent zero-timeout toast leaves after about 6.5 seconds but remains in history. Zero-timeout transient and critical toasts remain until dismissed or displaced according to current queue policy; dismissed transient history does not remain. Action labels, primary selection, read state, grouping, dismissal, and clear behavior must match baseline. To test pause, open the launcher or control center while a finite normal toast is visible, wait, then close the overlay and confirm the remaining duration resumes rather than resetting. If this `notify-send` lacks an option, record the exact unsupported fixture and validate it with another existing notification client rather than silently skipping it.
8. Open the launcher with empty and nonempty queries. Test arrows, PageUp/PageDown, Home/End, swipe if available, activation, Escape, focused-output placement, and touch OSK if available.
9. Trigger the volume HUD from the normal volume keys and IPC. Confirm it maps, updates mute/percent, reverses cleanly if retriggered, and fully unmaps.
10. Open the standalone gallery with `qs -n -d -p "$HOME/.config/quickshell/gallery.qml"`. Confirm all enum-backed examples and gallery-only controls render and interact, then close it with Escape and backdrop click.
11. Toggle both themes and return to the original theme. Confirm no incorrect colors, text sizes, button variants, menu states, or quick-tile tones.
12. Confirm session action labels and confirmation behavior. Destructive actions such as suspend, logout, restart, and poweroff are optional and must never be initiated by the executing agent without explicit approval.
13. During a user-approved safe lock attempt or another naturally occurring session-action banner, show a normal notification and expose the tray. Confirm the toast stack is offset below the taller of the session banner and tray rather than overlapping either, then confirm the offset collapses when the banner leaves. This collision check is required manual evidence when a safe banner can be produced; otherwise record it explicitly as environment/user-action limited rather than marking it passed.

Record unavailable hardware checks rather than treating them as failures. Any visible difference not explicitly approved is a regression under this plan.

## Idempotence and Recovery

Baseline, lint, search, tests, IPC reads, journal reads, and diff checks are safe to repeat. Theme smoke testing is repeatable only if the original theme is captured and restored. Notification and tray manual checks may change ephemeral shell state but not source.

The hard cut itself is not safely repeatable as a blind move operation. Use existence checks and the move ledger. An already-created target file must be reviewed and updated, not overwritten blindly. Deletions happen only after target lint and completeness checks pass.

Quickshell normally retains the last valid configuration when a reload fails. If the cut produces an invalid graph, do not restart, stop, or kill Quickshell. Read the journal, run entrypoint lint, and repair the target graph forward. The pre-cut archive is emergency evidence and recovery material, not permission to overwrite the dirty work tree wholesale.

If forward repair is impossible, inspect the archive and current diff, then restore only EP-008-touched files. Never extract the archive over unrelated user changes without explicit approval. Never use `git reset --hard`, `git checkout --`, or another destructive work-tree command. After recovery, rerun the baseline tests and IPC checks and document the failure in this plan before attempting another cut.

The refactor changes no persisted data schema, so no data migration or rollback is needed. Preserve reloadable IDs and do not delete Quickshell state files.

## Artifacts and Notes

Record implementation evidence here as work proceeds:

- Pre-cut archive: `/tmp/quickshell-ep008-precut-20260720T192114Z.tar.gz` (2.0 MiB).
- Implementation-start status and diff summary: unavailable because `/home/m4rw3r/.cfg` is not mounted in the execution sandbox; no destructive Git operation was attempted.
- Tool versions: Quickshell 0.3.0 (revision `59e9c47b0eb48a9e4bcf9631fa062ee939bd2e83`), Qt/qmllint/qmltestrunner 6.11.1.
- Pre-cut test baseline: 42 passed, 0 failed, 5 skipped at 2026-07-20T19:20Z; full prescribed `qmllint -I .` exited zero with no output.
- Final focused and aggregate test totals: all plugin-independent focused files passed with zero skips; plugin-dependent focused cases skipped explicitly. Two aggregate runs each produced 89 passed, 0 failed, 14 skipped, and 0 blacklisted (only elapsed milliseconds differed).
- Final lint result: `scripts/with-qml-modules qmllint -E` over 103 production/test QML files exited zero with zero diagnostics; Qt emitted the exact permitted import-path banner once per file. `scripts/check` exited zero.
- Source ledgers/invariants: 106 required paths present, 32 obsolete paths absent, no source `qmldir`, no relative QML directory imports, no root `PanelWindow`, no broad popover controller, one notification `Timer`, enum-only selector bindings, and expected process ownership.
- Post-cut battery-boundary correction: `scripts/check` linted 104 QML files with zero diagnostics and reported 89 passed, 0 failed, 14 allowed skips, and 0 blacklisted. The running `quickshell.service` logged `Reloading configuration` followed by `Configuration Loaded`; the only warnings were the existing generated `IpcHandler` notify-signal warnings.
- Post-cut notification-history ownership correction: `scripts/check` linted 104 QML files with zero diagnostics and reported 89 passed, 0 failed, 14 allowed skips, and 0 blacklisted.
- Final IPC and control-center unload evidence: blocked; no live user runtime is mounted in the execution sandbox.
- Final Niri surface comparison: blocked; `NIRI_SOCKET` and the pre-cut surface matrix are unavailable in the execution sandbox.
- Journal validation start file and timestamp: `/tmp/quickshell-ep008-validation-start`, `2026-07-20T19:20:29+00:00`; journal access is unavailable in the sandbox.
- Final journal interval and diagnostic summary: blocked pending execution in the real user session.
- Git integrity evidence: blocked because `/home/m4rw3r/.cfg` is not mounted; archive comparison shows only EP-008-ledger source/docs/tests/tooling paths changed and `AGENTS.md` remained untouched.
- User manual validation report: not yet recorded; request after presenting the code-complete result.

## Revision Note

2026-07-20: Initial runbook authored from the current source tree and the user's resolved architecture decisions. It specifies a single externally visible hard cut, a complete move/removal map, explicit feature interfaces, no-`qmldir` `qs.*` imports, current lifetime and surface invariants, focused automated gates, safe recovery in a dirty work tree, and required manual validation.

2026-07-20: Revised after an adversarial executability review. Added the generated temporary-module wrapper required for stock Qt tooling, corrected IPC property and void-return handling, made enum conversion atomic, removed unsafe pre-cut full-graph harnesses, expanded exact interfaces/tests/probes, assigned notification history scroll restoration, specified top-right geometry and surface matrices, and added current-documentation and notification-fixture ledgers.

2026-07-20: Revised after a second executability review. Preserved tray pin intent through attention transitions, made closed notification records deadline-inert, established `SessionActionController` as the sole action-metadata owner, staged leaf implementations with their focused tests, persisted the journal start marker, separated immediate surface mapping from eventual unload, allowed only Qt's known `qmllint -E` banner, and strengthened target/obsolete/import/enum residual gates.

2026-07-20: Implemented the source hard cut and recorded code-complete static evidence. The execution sandbox lacks the live user session and bare Git repository, so runtime, surface, journal, resident-harness, Git, and manual acceptance remain explicitly open rather than inferred.

2026-07-21: Revised after the post-cut architecture review found one remaining global service dependency in `ControlCenterPanel.qml`. Added the passive typed battery controller to the target tree and panel contract, recorded the normalized UPower percentage behavior and ownership decision, and captured clean aggregate and live-reload evidence.

2026-07-21: Revised after the post-cut architecture review found control-center presentation importing a notification-internal policy. Moved the policy to the consuming feature, updated its focused test and architecture ledgers, and captured clean aggregate evidence.
