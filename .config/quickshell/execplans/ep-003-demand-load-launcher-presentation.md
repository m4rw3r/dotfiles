# Demand-load one launcher presentation on the active output

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This document must be maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`.

## Purpose / Big Picture

After this change, launcher IPC, search ranking, usage history, and focused-output resolution remain ready while the launcher is closed, but no launcher window, pager, tile, icon, blur, or on-screen-keyboard process object remains instantiated. Opening the launcher resolves Niri's focused output first, synchronously creates exactly one presentation for that output, and focuses it on its first usable frame. Closing it destroys the presentation and terminates any launcher-owned on-screen keyboard.

The user-visible launcher behavior must remain unchanged: `launcher open`, `launcher toggle`, and `launcher search` continue to work; typing works immediately without clicking; touch can open the on-screen keyboard; swiping and keyboard navigation retain their animations; and clicking the full-screen scrim closes the launcher. On a multi-output session, only the focused output receives a launcher surface.

## Progress

- [x] (2026-07-14 18:46Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, and `.config/opencode/skills/execplans/SKILL.md`.
- [x] (2026-07-14 18:46Z) Read the current launcher controller, focused-output resolver, search model, pager, tile, shell integration, theme timing, README, memory notes, and relevant Quickshell 0.3 documentation and source.
- [x] (2026-07-14 18:46Z) Confirmed the installed runtime is Quickshell 0.3.0 revision `59e9c47b0eb48a9e4bcf9631fa062ee939bd2e83` and recorded a read-only runtime snapshot.
- [x] (2026-07-14 18:46Z) Resolved the Quickshell 0.3 `LazyLoader` and `Variants` constraints and selected a single-window design without `Variants` inside the loader.
- [x] (2026-07-18 09:29Z) Recorded the controlled pre-change launcher lifecycle, process-memory, DRM-memory, layer-surface, process, and test baseline in this plan.
- [x] (2026-07-18 09:34Z) Extracted the current visual window into `.config/quickshell/LauncherWindow.qml`, verified the intermediate `Variants` version with lint, IPC search, and the service journal, then retained the extracted component for the final design.
- [x] (2026-07-18 09:34Z) Replaced per-output `Variants` with one synchronous demand-loaded `LauncherWindow`; final `qmllint` exits with no output, closed IPC state is false/empty, and no attributed layer surface exists while closed.
- [ ] Verify query ordering, first-frame focus, multi-output movement, OSK teardown, outside-click dismissal, and existing animations. Completed 2026-07-18: cold search, first-frame injected typing, keyboard navigation, Escape, scrim click, pending-toggle cancellation, repeated construction, single-output placement, and closed OSK-process checks. Remaining: real multi-output movement/disconnection, touch OSK, and visual animation/blur checks require hardware or direct observation unavailable in this session.
- [ ] Record live-reload functional evidence and next-natural-start process and DRM measurements. Completed 2026-07-18: live lifecycle evidence, three one-minute closed-idle samples, and a post-crash-supervisor recovery snapshot. Remaining: an equivalently aged measurement after the next normal login or service start; the crash-supervisor recovery is not treated as that clean baseline.
- [x] (2026-07-18 11:29Z) Completed `Outcomes & Retrospective` and appended implementation revision notes, including residual environment-limited acceptance work.

## Surprises & Discoveries

- Observation: `.config/quickshell/Launcher.qml` already keeps the correct nonvisual pieces outside `Variants`, but each output receives a complete hidden launcher tree.
  Evidence: `.config/quickshell/Launcher.qml:164-194` constructs `LauncherSearchModel`, `FocusedOutputResolver`, and the `launcher` IPC handler once, while `.config/quickshell/Launcher.qml:196-647` constructs a `PanelWindow`, pager, up to three rendered pages, tiles, icons, blur source, and OSK process for every value in `Quickshell.screens`.

- Observation: `visible: false` does not destroy those per-output QML trees.
  Evidence: every variant binds `visible: root.launcherOpen` at `.config/quickshell/Launcher.qml:216`; the `Variants` model remains `Quickshell.screens` at `.config/quickshell/Launcher.qml:196-197`.

- Observation: Quickshell 0.3 explicitly warns that `Variants` does not support asynchronous loading inside `LazyLoader`.
  Evidence: the installed version reports Quickshell 0.3.0, and the matching `LazyLoader` documentation says nested `Variants` blocks asynchronous loading. `LazyLoader.active = false` destroys its item, while setting it true completes loading synchronously.

- Observation: the launcher must not activate its loader before applying an IPC search query.
  Evidence: current `finishPendingLauncherOpen()` sets `launcherOpen = true` at `.config/quickshell/Launcher.qml:64` and only then assigns `launcherQuery` at line 65. With a synchronous loader, that order can instantiate the first frame with stale query state.

- Observation: the existing focused-output resolver has useful race protection that must remain resident.
  Evidence: `.config/quickshell/FocusedOutputResolver.qml:125-145` assigns monotonically increasing request IDs, starts a 90 ms deadline, and invalidates pending requests on cancel. `finish()` at lines 117-123 ignores stale process results.

- Observation: the existing fallback order is appropriate for output churn.
  Evidence: `.config/quickshell/FocusedOutputResolver.qml:59-75` prefers an explicitly supplied screen, then a still-connected active screen, remembered output name, remembered index, and finally the first connected output.

- Observation: the current per-output implementation stops the OSK when a window ceases to be active, so a single movable window must preserve that behavior when its target output changes.
  Evidence: `.config/quickshell/Launcher.qml:305-323` calls `stopOsk()` for non-active windows. `stopOsk()` at lines 297-303 stops the fallback timer, terminates `wvkbd-mobintl`, hides Qt's input panel, and clears touch state.

- Observation: destroying a Quickshell `Process` kills a still-running child, but orderly OSK cleanup is still preferable.
  Evidence: the Quickshell 0.3 `Process` destructor kills its `QProcess`; setting `running = false` first sends SIGTERM and preserves the current lifecycle semantics.

- Observation: the existing first-focus path relies on visibility changes that are less reliable when the window is born visible.
  Evidence: `.config/quickshell/Launcher.qml:642-644` calls `syncWindowState()` from `onVisibleChanged`. A lazily created window needs an explicit `Component.onCompleted` plus `Qt.callLater` focus path after all children exist.

- Observation: the current machine had one output during research, so multi-output acceptance cannot be inferred from the local snapshot.
  Evidence: `niri msg -j outputs` returned only `eDP-1`, at logical size 1462 by 914 and scale 1.75.

- Observation: `activeScreen` can become null after the launcher has opened, not only while resolving an initial request.
  Evidence: `.config/quickshell/FocusedOutputResolver.qml:147-153` re-resolves on `Quickshell.screensChanged`, and `resolveScreen()` returns null when no outputs exist. Without an explicit controller handler, `launcherOpen` and the shell's overlay reservation could remain true after the loader loses its target screen.

- Observation: assigning the required `targetScreen` property during `LauncherWindow` construction can emit `onTargetScreenChanged` before child IDs exist.
  Evidence: the proposed handler calls `stopOsk()`, which dereferences the child `oskFallbackTimer` and `oskProcess`. `Component.onCompleted` is the construction boundary after which those children are safe to access.

- Observation: the execution-time test baseline has increased since the research snapshot because tracked-process tests were added, but those tests cannot load the Quickshell plugin under plain `qmltestrunner`.
  Evidence: on 2026-07-18, `QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .` reported `14 passed, 0 failed, 3 skipped`; all three skips explicitly reported that `quickshell-coreplugin` was unavailable.

- Observation: extracting the presentation also extracts its `Quickshell.Io` dependency for the OSK `Process`, but the resident controller still needs the same module for `IpcHandler`.
  Evidence: the extraction-only lint warned that `IpcHandler` was unknown after the import was initially removed; restoring `import Quickshell.Io` to `.config/quickshell/Launcher.qml` made final lint clean.

- Observation: `LazyLoader.item` is statically typed as `QObject`, so direct `item.outputName` access is valid at runtime but causes a `qmllint` missing-property warning.
  Evidence: an initial cast with `launcherPresentation.item as LauncherWindow` made `qmllint` clean but later produced corrupted IPC string bytes under live reload and repeated presentation loading. The final implementation avoids dereferencing the loader item from the resident IPC handler.

- Observation: `presentationOutput` corruption followed cumulative Quickshell live-reload failure rather than one specific output-reporting expression.
  Evidence: non-UTF-8-looking output occurred with direct loader access, a controller string copy, and deferred sampling while `niri msg -j layers` simultaneously reported `eDP-1`. The same process later logged `mprotect failed in ExecutableAllocator::makeWritable` and entered crash-loop recovery. A fresh automatically restarted process returned stable `eDP-1` from the final resident-conversion path. The final path remains defensive: it passes the actual `screen` object to resident `FocusedOutputResolver.screenName()`, so no string originating in the disposable component survives teardown.

- Observation: Quickshell 0.3 emits `closed` while moving a visible proxy window to another output, even though the same window is immediately shown again on the new output.
  Evidence: matching revision `59e9c47b` implements `ProxyWindowBase::setScreen()` by calling `setVisibleDirect(false)` before `QWindow::setScreen()`. The visibility callback sees logical visibility still true, clears it, and emits `closed` before the native screen assignment. A direct `onClosed: controller.closeLauncher()` would therefore turn output handoff into logical close and could reenter a pending open.

- Observation: `ProxyWindowBase::setScreen()` does not emit `windowConnected`, so focus restoration after a simple native screen reassignment cannot rely on that signal alone.
  Evidence: revision `59e9c47b` emits `windowConnected` from initial `createWindow()` and reload connection paths, while `setScreen()` only hides, assigns, and reshows the existing backing window. `onTargetScreenChanged` therefore schedules focus directly; `onWindowConnected` remains useful for initial creation and true backing-window reconnection.

- Observation: after the transient handoff `closed` signal, Quickshell 0.3's private logical-visibility flag remains false even though `setScreen()` directly reshows the native window, but reading `screen` from the `visible` binding is not a safe repair.
  Evidence: `onVisibleChanged()` clears `mVisible`, while the later `setVisibleDirect(true)` does not restore it. An attempted `visible: controller.launcherOpen && screen === targetScreen` repair produced `Binding loop detected for property "visible"`, because native visibility and screen reporting affect each other. The final independent `screenHandoffReady` gate hides logically on target change and reenables visibility on the next event-loop turn without reading `screen` from that binding.

- Observation: read-only QML properties on an `IpcHandler` generate notify signals that Quickshell 0.3 reports through a `qmlDebug` call rendered as `WARN scene` during each configuration load.
  Evidence: the journal reports `Signal detected: "presentationLoadedChanged"` and `Signal detected: "presentationOutputChanged"` once per reload. Matching `ipchandler.cpp` intentionally scans generated notify signals before registering readable properties. The properties work and `qmllint` is clean; these messages are diagnostics, not component errors.

- Observation: validation stress exposed two Quickshell 0.3 process-level failure modes, so repeated live reload plus dense IPC is not a trustworthy long-run acceptance harness.
  Evidence: crash report `.cache/quickshell/crashes/ok1596dit/report.txt` records SIGSEGV for child PID 16495 in `QLocalSocket::~QLocalSocket()` through `QAbstractSocketPrivate::resetSocketLayer()`, with no launcher, QML, scene graph, `LazyLoader`, image, OSK, or window frame in the stack. After many further source reloads, the journal logged `mprotect failed in ExecutableAllocator::makeWritable`; crash-loop protection then stopped the supervisor child and systemd automatically restarted the service as MainPID 20354. The final fresh-process lifecycle was tested once rather than stress-looped and passed.

- Observation: live-reload and GPU caches dominate immediate resource deltas even though presentation destruction is deterministic.
  Evidence: three one-minute closed-idle samples ranged from 121094 to 130086 kB PSS and 65092 to 74084 kB private anonymous memory, while DRM retained about 107100 KiB VRAM and 27176 to 29224 KiB GTT after repeated presentation creation. After crash-supervisor recovery, PSS was 108020 kB and private anonymous memory was 58108 kB, but GTT was 104984 KiB. These allocator and driver values are not lifecycle assertions.

## Decision Log

- Decision: retain `.config/quickshell/Launcher.qml` as the resident controller and create `.config/quickshell/LauncherWindow.qml` as the disposable presentation.
  Rationale: IPC, `LauncherSearchModel`, persistent launch usage, `FocusedOutputResolver`, query state, page state, and selection state must remain addressable when no window exists. The window, pager, tiles, icon images, blur effect, focus objects, OSK timer, and OSK process are presentation lifecycle state.
  Date/Author: 2026-07-14 / OpenCode

- Decision: eliminate `Variants` from the final launcher presentation rather than wrapping it in `LazyLoader`.
  Rationale: only one output should be instantiated, and Quickshell 0.3 does not support asynchronous `Variants` construction inside `LazyLoader`. A single `PanelWindow.screen` property can move the one presentation when the resolved output changes.
  Date/Author: 2026-07-14 / OpenCode

- Decision: use `LazyLoader.active`, not `activeAsync`, after focused-output resolution.
  Rationale: opening must be atomic: query and output state are finalized first, then the complete window is synchronously created. `activeAsync` could leave an interval where the overlay is logically open but cannot receive first-frame keyboard input.
  Date/Author: 2026-07-14 / OpenCode

- Decision: set query, page, selection, and active screen before setting `launcherOpen = true`.
  Rationale: `launcherOpen` activates the loader. All bindings needed by the first frame must already contain the requested state.
  Date/Author: 2026-07-14 / OpenCode

- Decision: keep one movable window alive if focused-output resolution changes while the launcher is already open.
  Rationale: `QsWindow.screen` is writable in Quickshell 0.3. Moving the existing presentation avoids constructing a second output tree and still guarantees at most one launcher surface.
  Date/Author: 2026-07-14 / OpenCode

- Decision: stop the launcher OSK and restore initial grid focus when the window's target output changes.
  Rationale: the old per-output implementation stopped the old active window's OSK. A global `wvkbd-mobintl` process must not remain associated with a presentation that moved to another output.
  Date/Author: 2026-07-14 / OpenCode

- Decision: guard target-screen change handling with a `lifecycleReady` flag set only from `Component.onCompleted`.
  Rationale: initial required-property assignment needs no OSK teardown and can occur before OSK child IDs are constructed. `Component.onCompleted` owns initial focus; later target changes retain teardown and refocus behavior.
  Date/Author: 2026-07-14 / OpenCode

- Decision: add read-only `presentationLoaded` and `presentationOutput` properties to the existing `launcher` IPC target.
  Rationale: these properties make destruction and actual output placement observable without keeping presentation objects alive or adding log noise. `presentationOutput` must come from the loaded `LauncherWindow.screen`, not the controller's desired `activeScreen`, because native screen reassignment can temporarily lag or reconnect.
  Date/Author: 2026-07-14 / OpenCode

- Decision: have `LauncherWindow` publish its actual `outputName` into controller-owned `launcherPresentationOutput` storage, and expose that stable copy while the loader is active.
  Rationale: direct `LazyLoader.item` dereferencing and strings created in the disposable component produced corrupted IPC output under repeated demand-loading. The window publishes its actual native `screen` object after completion and connection events; the resident resolver converts that object to a stable name, so IPC still reports actual placement rather than desired `activeScreen` without retaining presentation-owned string state.
  Date/Author: 2026-07-18 / OpenCode

- Decision: close the launcher whenever `activeScreen` becomes null while it is open.
  Rationale: no output can host a valid layer-shell window. Closing destroys the presentation, stops the OSK, and releases the shell overlay instead of leaving logical open state without a surface. Reconnecting an output does not reopen the launcher automatically; the next user IPC or key action resolves and opens it normally.
  Date/Author: 2026-07-14 / OpenCode

- Decision: assign `WlrLayershell.namespace: "quickshell-launcher"` to the extracted window.
  Rationale: all Quickshell layer surfaces otherwise share the default `quickshell` namespace, which prevents Niri measurements from reliably distinguishing the launcher from volume, toast, tray, gallery, or control-center surfaces.
  Date/Author: 2026-07-14 / OpenCode

- Decision: ignore a `closed` signal only while the loaded window's actual `screen` still differs from its non-null `targetScreen` and the controller remains open.
  Rationale: this exact state identifies Quickshell 0.3's synchronous hide during `screen` reassignment. A stable-screen compositor or graphics-backend close still calls `controller.closeLauncher()`, while a handoff cannot clear and then reenter the pending open sequence.
  Date/Author: 2026-07-18 / OpenCode

- Decision: bind presentation visibility to `controller.launcherOpen && screenHandoffReady`, and cycle `screenHandoffReady` false then true around target changes.
  Rationale: an independent gate prevents mapping during synchronous reassignment and makes the deferred true assignment restore Quickshell's logical visibility. It avoids the binding loop caused by consulting `screen` from `visible`; the loader still determines object lifetime from controller open state and non-null active screen.
  Date/Author: 2026-07-18 / OpenCode

- Decision: do not restart Quickshell for implementation or validation.
  Rationale: `.config/quickshell/AGENTS.md` forbids restarting it. Functional validation uses normal live reload. Clean process-memory comparison waits for the next natural login or service start.
  Date/Author: 2026-07-14 / OpenCode

## Outcomes & Retrospective

The implementation now leaves `Launcher.qml`, `LauncherSearchModel`, `FocusedOutputResolver`, and the `launcher` IPC target resident while one `LazyLoader` owns the complete visual and OSK presentation. Closed IPC state reports `presentationLoaded == false` and no namespaced layer surface. Cold open and search synchronously create one `LauncherWindow`, report its actual output as `eDP-1`, and create exactly one `quickshell-launcher` Overlay surface with on-demand keyboard focus. Close immediately returns the loader to false, removes the surface, and leaves no `wvkbd-mobintl` process.

Automated live checks proved first-frame text focus with the injected string `focusprobe`; Right, Down, Page Down, Home, End, and Escape state transitions; full-screen scrim dismissal; immediate double-toggle cancellation; ten repeated create/destroy cycles; single-surface behavior when search is invoked while already open; clean lint; and entry-baseline test parity at 14 passed, 0 failed, and 3 expected plugin-unavailable skips. The matching Quickshell source review found and fixed a screen-handoff `closed` reentrancy hazard that the initial plan did not account for.

The current session has only `eDP-1` and no touch-validation path, so real multi-output movement/disconnection, touch OSK fallback, and direct visual inspection of pager, indicator, tile, scale, opacity, vertical-position, and blur behavior remain pending. The presentation code for those behaviors was moved without redesign. A normal next-start resource comparison also remains pending; immediate live values demonstrate cache retention rather than a reliable memory delta.

## Context and Orientation

The repository work tree is the user's home directory, and this plan concerns `.config/quickshell`. QML, the Qt Modeling Language, is the declarative language used to define these objects, bindings, signals, and functions. Quickshell is the long-running process that evaluates QML and creates Wayland surfaces. A QObject is Qt's base object with properties, signals, ownership, and deferred destruction; every `LazyLoader.item` in this plan is a QObject even when it is a window rather than a visual `Item`.

A presentation means the window and visible object tree used to render the launcher. Resident means an object remains instantiated while the launcher is closed. An output means a connected display such as `eDP-1`. A mapped surface means a Wayland surface currently shown to Niri. Niri is the running Wayland compositor and supplies focused-output and layer-surface inspection through `niri msg`. Layer-shell is the Wayland protocol used by desktop-shell windows to select a screen edge, stacking layer, keyboard policy, and namespace. A layer-shell namespace is a stable compositor-visible string attached to a surface for attribution; this plan uses `quickshell-launcher`. IPC means inter-process communication; `qs ipc` calls the resident QML `IpcHandler` from another process. OSK means on-screen keyboard; this launcher first asks `Qt.inputMethod` to show one, then starts `wvkbd-mobintl` after 180 ms if Qt reports no input method.

`.config/quickshell/shell.qml` is the shell entry point. Its `Launcher` instance is at `.config/quickshell/shell.qml:168-177`. `launcherOpening` reserves the global overlay slot immediately, and `launcherOpenChanged` or `launcherClosed` releases it.

`.config/quickshell/Launcher.qml` currently mixes the resident controller and disposable presentation. Controller state is at lines 18-38. Opening, closing, selection, and launching functions are at lines 54-156. The resident search model, resolver, and IPC handler are at lines 164-194. The per-output visual implementation is the `Variants` block at lines 196-647.

`.config/quickshell/FocusedOutputResolver.qml` runs `niri msg -j focused-output`, maps the returned output name to `Quickshell.screens`, and falls back safely when Niri is slow or unavailable. Keep the entire component resident and retain its 90 ms deadline.

`.config/quickshell/LauncherSearchModel.qml` ranks `DesktopEntries.applications`, applies hidden-entry curation, and stores usage in `PersistentProperties`. It must remain resident so IPC search and usage state do not depend on a window existing.

`.config/quickshell/LauncherPager.qml` renders at most three adjacent pages and up to 36 `LauncherTile` objects. Its strip animation uses `Theme.motionBase`, currently 170 ms. `.config/quickshell/LauncherTile.qml` creates asynchronous mipmapped icon images. Both belong exclusively to the disposable window.

Quickshell 0.3 `LazyLoader` owns a `QtObject`. Setting `active` true creates it synchronously; setting `active` false schedules destruction and makes `item` null. Accessing `item` while asynchronous loading is in progress forces synchronous completion. This plan does not use `loading` or `activeAsync`.

## Plan of Work

### Milestone 1: Extract the current presentation without changing behavior

Create `.config/quickshell/LauncherWindow.qml`. Its root is the current `PanelWindow` from `.config/quickshell/Launcher.qml:200-645`. Give it required properties `controller` and `targetScreen`. Bind `screen: targetScreen`, and replace references to the old outer `root` with `controller`. Keep the current local IDs, focus handlers, pager, scrim, blur loader, OSK process, OSK timer, input-method connection, keyboard handlers, touch handlers, and animations.

Temporarily keep `Variants` in `.config/quickshell/Launcher.qml`, but make each delegate a `LauncherWindow` with `controller: root` and `targetScreen: modelData`. This milestone deliberately preserves one window per output so extraction errors can be isolated from lifecycle changes.

Move the `withAlpha()` helper into `.config/quickshell/LauncherWindow.qml`, because only presentation colors use it. Remove presentation-only imports from `.config/quickshell/Launcher.qml` only after lint confirms they are unused.

From `/home/m4rw3r/.config/quickshell`, run:

    qmllint Launcher.qml LauncherWindow.qml LauncherPager.qml LauncherTile.qml FocusedOutputResolver.qml

Then exercise open, search, keyboard navigation, pointer activation, touch search, page swipe, and outside-click close. The milestone is accepted when behavior is unchanged and the journal contains no new QML errors. Do not proceed to lifecycle changes until extraction alone is stable.

### Milestone 2: Replace all output variants with one demand-loaded window

Remove the `Variants` block from `.config/quickshell/Launcher.qml`. Add one `LazyLoader` whose active condition is:

    root.launcherOpen && root.activeScreen !== null

Its component is one `LauncherWindow` with `controller: root` and `targetScreen: root.activeScreen`. Do not put `Variants` inside this loader.

Update `finishPendingLauncherOpen()` so it validates the request ID, resolves and stores the screen, applies `pendingLauncherQuery`, resets page and selection, and only then sets `launcherOpen = true`. If no output exists, clear pending state, leave `launcherOpen` false, and emit `launcherClosed()` so `.config/quickshell/shell.qml` releases the overlay reservation.

Add an `onActiveScreenChanged` handler to the resident controller with exact semantics equivalent to:

    onActiveScreenChanged: {
        if (launcherOpen && activeScreen === null)
            closeLauncher();
    }

This handler covers disconnection after a successful open. If another output remains, `FocusedOutputResolver.ensureActiveScreen()` selects it and the single window moves. If no output remains, the controller closes and unloads. A later reconnect changes resolver state but must not reopen the launcher automatically.

Treat a pending focused-output request as open intent. `toggleLauncher()` must call `closeLauncher()` when either `launcherOpen` is true or `pendingOpenRequestId` is nonzero. This lets a second toggle cancel the 90 ms lookup rather than issuing another open.

Bind the extracted window's own `visible` property to `controller.launcherOpen && screenHandoffReady`, even though the loader uses controller open state and a non-null target. This causes immediate unmapping before `LazyLoader`'s deferred QObject deletion completes. On a post-completion target change, set `screenHandoffReady` false before teardown and defer setting it true until the next event-loop turn, after synchronous native screen reassignment. Do not read `screen` from the visibility binding; that creates a Quickshell binding loop.

Simplify `.config/quickshell/LauncherWindow.qml` for a single active presentation. Remove `modelData`, `isActiveWindow`, and all inactive-window branches. Set `WlrLayershell.keyboardFocus` to `WlrKeyboardFocus.OnDemand` and `WlrLayershell.namespace` to `"quickshell-launcher"` while the window exists. Search bindings no longer need to test whether another output is active.

Add `readonly property string outputName: screen && screen.name ? String(screen.name) : ""` to `.config/quickshell/LauncherWindow.qml`. This reports the window's actual `QsWindow.screen`, not `targetScreen`.

Add `property bool lifecycleReady: false`, `scheduleInitialFocus()`, and `activateInitialFocus()` in `.config/quickshell/LauncherWindow.qml`. `activateInitialFocus()` resets the pager strip and focuses `launcherContent` only when `lifecycleReady`, `visible`, `controller.launcherOpen`, `targetScreen !== null`, and `screen !== null` are all still true. `scheduleInitialFocus()` uses `Qt.callLater` to invoke that guarded function.

Use lifecycle handlers equivalent to:

    onTargetScreenChanged: {
        if (!lifecycleReady)
            return;
        screenHandoffReady = false;
        publishOutputScreen(null);
        stopOsk();
        Qt.callLater(launcherWindow.finishScreenHandoff);
    }

    Component.onCompleted: {
        lifecycleReady = true;
        scheduleOutputNameSync();
        scheduleInitialFocus();
    }
    onScreenChanged: scheduleOutputNameSync()
    onWindowConnected: {
        scheduleOutputNameSync();
        scheduleInitialFocus();
    }
    Component.onDestruction: {
        stopOsk();
        publishOutputScreen(null);
    }

The initial `targetScreen` assignment is intentionally ignored while `lifecycleReady` is false, so it cannot call `stopOsk()` before `oskFallbackTimer` and `oskProcess` exist. `Component.onCompleted` crosses the lifecycle boundary and handles initial focus and actual-screen reporting. Later `onTargetScreenChanged` emissions hide the presentation through `screenHandoffReady`, clear output reporting, and stop any OSK before native reassignment. `finishScreenHandoff()` reenables visibility and schedules reporting and focus on the next event-loop turn. Multiple scheduled calls are harmless because all functions are guarded and there is still one loader item. Niri may show zero `quickshell-launcher` surfaces briefly while the same QObject moves; it must never show two.

Keep `controller.hideInputPanel()` in `closeLauncher()`. The Quickshell `Process` destructor remains a final kill fallback if `wvkbd-mobintl` ignores SIGTERM.

Handle the window's `closed` signal by calling `controller.closeLauncher()` unless the controller remains open, `targetScreen` is non-null, and the loaded window's actual `screen` still differs from `targetScreen`. That mismatch is the synchronous Quickshell 0.3 screen-handoff interval: schedule focus and let the same proxy window finish moving. This prevents overlay state from remaining stuck after a stable-screen Niri or graphics-backend close without mistaking native output reassignment for user-visible closure.

Add controller-owned `property string launcherPresentationOutput: ""` and `setLauncherPresentationScreen(screen)`, which stores `focusedOutput.screenName(screen)`. `LauncherWindow` must defer publishing its actual `screen` object with `Qt.callLater` after completion, `screenChanged`, and `windowConnected`, and publish null during handoff and destruction. Its read-only `outputName` reflects the controller's stable copy. Reset the controller property before each successful creation and in `closeLauncher()`. Then add these read-only properties inside the existing `IpcHandler { target: "launcher" }`:

    readonly property bool presentationLoaded: launcherPresentation.active
    readonly property string presentationOutput: launcherPresentation.active ? root.launcherPresentationOutput : ""

From `/home/m4rw3r/.config/quickshell`, run:

    qmllint shell.qml Launcher.qml LauncherWindow.qml LauncherPager.qml LauncherTile.qml LauncherSearchModel.qml FocusedOutputResolver.qml

The milestone is accepted when lint exits successfully, `qs ipc prop get launcher presentationLoaded` prints `false` while closed, `true` while open, and `false` again after closing. Once `windowConnected` has run, `presentationOutput` must match the loaded window's row in `niri msg -j layers` filtered to namespace `quickshell-launcher`; it may be empty during native reconnection and must not be synthesized from `activeScreen`.

Test initial construction separately from output movement. Recreate the disposable presentation ten times and inspect only the resulting journal interval:

    since="$(date --iso-8601=seconds)"
    for attempt in {1..10}; do
        qs ipc call launcher open
        sleep 0.2
        qs ipc call launcher close
        sleep 0.2
    done
    journalctl --user-unit=quickshell.service --since="$since" --no-pager -p warning

Expect no `ReferenceError`, undefined child ID, or attempted access to `oskFallbackTimer` or `oskProcess` during creation. Then perform the existing multi-output movement test after completion to prove the guarded handler still stops the OSK and restores focus on a real target change.

### Milestone 3: Verify lifecycle, output behavior, and resource evidence

First verify all current commands remain resident while the presentation is absent:

    qs ipc show
    qs ipc prop get launcher presentationLoaded
    qs ipc call launcher search alacritty
    qs ipc prop get launcher presentationOutput
    qs ipc call launcher close
    qs ipc prop get launcher presentationLoaded

The first property read must be `false`. Search must open a filtered launcher without requiring an earlier warm-up. The open property must be `true`; the final property must return to `false`.

On a session with at least two outputs, focus each output in turn and run `qs ipc call launcher open`. Compare `niri msg -j focused-output`, `presentationOutput`, and this attributed layer query:

    niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-launcher")]'

Opening the launcher must produce exactly one `quickshell-launcher` Overlay surface, and its `output` must equal `presentationOutput` after connection. No launcher surface may appear on the other output. Repeat with `launcher search terminal` while the launcher is already open after moving compositor focus. During movement, the namespaced count may transition from one to zero to one, and `presentationOutput` may briefly be empty; the count must never exceed one.

Test output disconnection and reconnection. With two outputs, disconnect or disable the active launcher output while another remains. The OSK must stop, the namespaced layer count may briefly be zero, and the same presentation must reconnect on the fallback output without ever producing two surfaces. With the sole output disconnected, `activeScreen` must become null, `closeLauncher()` must run, `presentationLoaded` must become false, and the shell overlay must clear. Reconnecting an output must leave the launcher closed; a subsequent explicit open must resolve the reconnected output and restore first-frame focus.

Verify first-frame focus by closing the launcher, opening it through the normal key binding or IPC, and immediately typing without clicking. The query must receive those keystrokes through the grid's existing edit-forwarding path. Arrow, Page Up, Page Down, Home, End, Enter, and Escape must retain current behavior.

Verify the OSK on a touch-capable session. Tap the search field, wait beyond the 180 ms fallback deadline, and observe either the compositor input method or `wvkbd-mobintl`. Close by Escape, scrim click, launching an entry, and IPC. After each close, no launcher-started `wvkbd-mobintl` process may remain:

    pgrep -a wvkbd-mobintl

If a separate pre-existing instance exists, record its PID before the test and verify that no additional PID remains afterward. Reopen the launcher and repeat to prove the OSK can be created again after presentation destruction.

Verify the pager slide, indicator-width, tile-selection, launcher vertical-position, opacity, and scale animations separately. They must retain their current timing and easing. Then verify the blur effect separately: it renders behind launcher content while the presentation is loaded and its `MultiEffect` object is destroyed with `LauncherWindow`; blur is a visual effect, not one of the animations being timed. Destroying the presentation on close must not introduce a new exit animation because the current launcher has no window-level close animation to preserve.

Finally record process and DRM observations. Process memory is measured from `/proc`; PSS means proportional set size and apportions shared mappings, while private anonymous memory better approximates QML and heap allocations. DRM is the kernel graphics subsystem. AMDGPU exports resident buffer memory through `/proc/<pid>/fdinfo`.

Use:

    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    systemctl --user show quickshell.service -p MemoryCurrent -p MemoryPeak -p MemorySwapCurrent -p TasksCurrent
    grep -E '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
    grep -E '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"
    amdgpu_top -p --no-pc

For exact DRM fields on this machine, inspect the first DRM fdinfo entry:

    pid="$(systemctl --user show quickshell.service -p MainPID --value)"
    for fdinfo in /proc/"$pid"/fdinfo/*; do
        if grep -q '^drm-client-id:' "$fdinfo"; then
            grep -E '^(drm-driver|drm-pdev|drm-client-id|drm-memory-|drm-engine-)' "$fdinfo"
            break
        fi
    done

Multiple file descriptors can report the same `drm-client-id`. Do not sum duplicate records. During research, descriptors 23, 24, and 25 all reported AMDGPU client ID 8 and identical values.

For a controlled workload, record closed idle values after one minute, open the launcher and visit several pages, close it, wait one minute, and record again. Repeat three times. Immediate RSS or DRM release is supporting evidence only because Qt, the QML engine, the icon cache, the scene graph, AMDGPU, and the allocator may retain reusable resources.

Do not restart Quickshell to improve the measurement. Record clean post-change values after the next natural login or service start and compare them with an equivalently aged pre-change session.

The milestone is accepted when the complete behavior matrix passes, the running service has no new relevant warnings, and process and DRM observations are recorded with their limitations.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell` unless a command specifies another directory.

1. Confirm the worktree without modifying it:

       git --git-dir=/home/m4rw3r/.cfg/ --work-tree=/home/m4rw3r status --short --untracked-files=all -- .

2. Record the installed versions and current output set:

       quickshell --version
       niri --version
       qmllint --version
       niri msg -j outputs
       niri msg -j focused-output

3. Close unrelated user-controlled overlays before surface measurements:

       qs ipc call launcher close
       qs ipc call ui hideControlCenter
       qs ipc call gallery close
       qs ipc call tray close

   Do not dismiss user notifications or session-action errors merely to obtain a cleaner number. Instead, record any unavoidable surfaces and compare open-minus-closed deltas.

4. Record the process, PSS, private-anonymous, DRM, and layer-surface baseline using the commands in Milestone 3.

   Record the launcher-attributed layer baseline separately:

       niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-launcher")]'

   Before any source edit, run the full test suite and record its entry pass count:

       QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .

   The researched count is 12, but the execution-time count may be higher.

5. Create `.config/quickshell/LauncherWindow.qml` by extracting the current `PanelWindow` presentation and temporarily keep `Variants` as described in Milestone 1.

6. Run extraction-only lint and manual behavior checks.

7. Replace `Variants` with one `LazyLoader`, reorder controller opening state, add pending-toggle cancellation, add first-frame focus and teardown hooks, and expose the two read-only IPC properties.

8. Run final lint:

       qmllint shell.qml Launcher.qml LauncherWindow.qml LauncherPager.qml LauncherTile.qml LauncherSearchModel.qml FocusedOutputResolver.qml

   Expect exit status 0. Resolve unknown-property, broken-binding, and import warnings before proceeding.

9. Run the existing tests:

       QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .

   Compare against the pass count recorded in step 4. This plan adds no tests, so final acceptance requires the same pass count as that entry baseline and zero failures.

10. Inspect only the running service's recent journal; do not restart it:

        journalctl --user-unit=quickshell.service --since=-10min --no-pager -p warning

    Expect no new QML exceptions, failed component creation, binding loops, invalid output assignments, or process warnings.

11. Exercise repeated initial presentation construction, IPC, first-frame keyboard focus, outside click, touch OSK, page animations, and post-completion multi-output behavior as described in `Validation and Acceptance`.

12. Record live process and DRM observations, then leave the clean-start comparison pending until the next natural service start. Update every living-document section before stopping.

## Validation and Acceptance

Acceptance is behavioral and lifecycle-based.

1. `qs ipc show` still lists `launcher.open`, `launcher.close`, `launcher.toggle`, and `launcher.search`. It additionally lists read-only `presentationLoaded` and `presentationOutput` properties.

2. While closed, `qs ipc prop get launcher presentationLoaded` returns `false`. Search and focused-output resolver objects remain available despite that result.

3. `qs ipc call launcher search alacritty` opens directly with the requested query already applied on its first visible frame.

4. Immediately typed text, arrows, paging keys, Home, End, Enter, and Escape work without first clicking the window.

5. Clicking outside the launcher content closes the launcher exactly once and releases `.config/quickshell/shell.qml`'s `"launcher"` overlay state.

6. Closing through Escape, outside click, launching an entry, or IPC returns `presentationLoaded` to `false`.

7. At most one launcher `PanelWindow` QObject is instantiated. On multiple outputs, filtering `niri msg -j layers` for namespace `quickshell-launcher` yields zero during a permitted native reconnect or one stable Overlay surface on the output named by `presentationOutput`; it never yields more than one.

8. If the focused output changes and launcher IPC is invoked again while open, the single presentation moves to the newly resolved output without duplicating its window.

9. If no output is available during opening, the request terminates cleanly, no presentation loads, and the global overlay reservation is released. If `activeScreen` becomes null after opening, the launcher closes, unloads, and releases the overlay. Reconnecting an output does not reopen it; the next explicit open succeeds and restores focus.

10. Ten repeated closed-to-open presentation constructions produce no child-ID or `stopOsk()` startup error. Initial target assignment is ignored until `lifecycleReady` becomes true, while a later target change still stops the OSK and restores focus.

11. Touch search shows Qt's input panel or starts the existing `wvkbd-mobintl` fallback. Closing or moving the presentation terminates the launcher fallback. Reopening can start it again.

12. The search field's clear-button refocus behavior, page swipe, page snap, selected-tile animation, indicator animation, opacity, scale, and keyboard-inset movement remain visually unchanged. Separately, the blur renders while loaded and is absent after presentation destruction.

13. `qmllint` exits successfully, the test suite retains the recorded entry-baseline pass count, currently 12 but potentially higher, with zero failures, and the running service journal has no new relevant warnings.

14. Process and DRM measurements are recorded, but no fixed memory threshold is required for functional acceptance. The deterministic acceptance is that the closed `LazyLoader` reports no item and multi-output presentation count is one, not the immediate behavior of caches.

## Idempotence and Recovery

The extraction and loader edits are source changes with no data migration. Lint, tests, IPC property reads, Niri queries, `/proc` reads, and DRM reads are safe to repeat.

Repeated launcher open calls replace the pending focused-output request ID. Repeated close calls clear pending state, stop the deadline timer, hide the input panel, reset query, page, and selection, and leave the loader inactive. A late `niri msg` result is ignored because its request ID no longer matches.

If the extraction milestone fails, fix `.config/quickshell/LauncherWindow.qml` while leaving the temporary `Variants` wrapper in place. This isolates reference and binding mistakes from loader behavior.

If the final loader fails to create the window, inspect `qmllint` and the user-service journal, then restore the last working `Variants` wrapper manually without reverting unrelated work. Do not use `git reset`, `git checkout`, or restart Quickshell.

If the OSK survives unexpectedly, first call `qs ipc call launcher close`, inspect `pgrep -a wvkbd-mobintl`, and fix `stopOsk()` plus `Component.onDestruction`. Do not add a broad `pkill` outside the launcher lifecycle because that could terminate an independently owned keyboard.

If an output disappears while open, the resident resolver should select its remembered-name or index fallback. The one loaded QObject may temporarily have no native surface while reconnecting, but a second loader item must not be created. If no output remains, the `onActiveScreenChanged` handler closes the launcher and unloads the presentation. Reconnecting an output permits the next IPC open to resolve normally but does not reopen automatically.

Live reload can retain old Qt or GPU allocations and is not a reason to restart. Defer clean resource comparison to the next natural start.

## Artifacts and Notes

The target lifecycle is:

    Closed:
      Launcher.qml resident
      LauncherSearchModel resident
      FocusedOutputResolver resident
      IpcHandler target "launcher" resident
      LazyLoader.active == false
      no LauncherWindow, pager, tiles, icon images, blur, OSK timer, or OSK Process

    Opening:
      launcherOpening()
      reserve shell overlay
      request Niri focused output
      apply resolved output and requested query
      set launcherOpen = true
      synchronously create one LauncherWindow
      ignore initial targetScreen change while lifecycleReady == false
      Component.onCompleted sets lifecycleReady = true
      focus launcherContent on the next event-loop turn

    Open:
      exactly one full-screen launcher window
      lifecycleReady == true
      screen == focusedOutput.activeScreen
      keyboard focus OnDemand
      WlrLayershell.namespace == "quickshell-launcher"
      outputName == screen.name
      presentationOutput == loader.item.outputName

    Output handoff:
      stop launcher OSK
      keep one LauncherWindow QObject
      ignore the transient closed signal while screen != targetScreen
      permit namespaced native surface count to become zero transiently
      reconnect the same window on the fallback output
      restore focus from targetScreenChanged or windowConnected
      never expose two quickshell-launcher surfaces

    Closing:
      stop pending lookup
      hide Qt input panel
      set launcherOpen = false
      unmap window
      LazyLoader destroys LauncherWindow
      Component.onDestruction stops fallback OSK
      release shell overlay

Read-only research snapshot from 2026-07-14:

    Quickshell 0.3.0
    Niri 26.04
    Outputs: eDP-1 only
    Quickshell service PID: 2056
    PSS: 161499 kB
    Pss_Anon: 91320 kB
    Private_Dirty: 91324 kB
    AMDGPU client ID: 8
    drm-memory-vram: 57816 KiB
    drm-memory-gtt: 20508 KiB

These values describe one live session and are not acceptance thresholds.

The current test transcript was:

    Totals: 12 passed, 0 failed, 0 skipped, 0 blacklisted

Execution-time pre-change baseline from 2026-07-18, after closing launcher, control center, gallery, and tray:

    Quickshell service PID: 2040
    MemoryCurrent: 143626240 bytes
    MemoryPeak: 146178048 bytes
    MemorySwapCurrent: 0 bytes
    TasksCurrent: 36
    VmRSS: 184024 kB
    VmHWM: 184024 kB
    PSS: 125352 kB
    Pss_Anon: 70340 kB
    Private_Dirty: 70340 kB
    AMDGPU client ID: 8
    drm-memory-vram: 59348 KiB
    drm-memory-gtt: 20500 KiB
    quickshell-launcher layer surfaces: 0
    wvkbd-mobintl processes: 0
    Tests: 14 passed, 0 failed, 3 skipped

The three skipped tests require the Quickshell QML plugin, which plain `qmltestrunner` could not load. The baseline remains valid if the final run has the same explicit skips and no failures.

Post-change functional transcript from the live single-output session:

    closed presentationLoaded: false
    cold search presentationLoaded: true
    cold search presentationOutput: eDP-1
    attributed surfaces while open: 1 Overlay, eDP-1, OnDemand
    presentationLoaded after close: false
    attributed surfaces after close: 0
    injected first-frame text: focusprobe
    initial page/selection: 0/0
    after Right, Down, Page Down: 1/17
    after Home: 0/0
    after End: 2/27
    after Escape: false
    after full-screen scrim click: false
    after immediate double toggle: false
    after ten create/destroy cycles: false
    wvkbd-mobintl after close: no process
    final qmllint diagnostics: none
    final tests: 14 passed, 0 failed, 3 expected skips

Post-change one-minute closed-idle samples after opening and closing the presentation, without a manual service restart:

    2026-07-18 10:01:55Z: PSS 130086 kB, private anonymous 74084 kB, VRAM 107800 KiB, GTT 27176 KiB
    2026-07-18 10:02:55Z: PSS 121094 kB, private anonymous 65092 kB, VRAM 107100 KiB, GTT 27176 KiB
    2026-07-18 10:03:56Z: PSS 126262 kB, private anonymous 70260 kB, VRAM 107100 KiB, GTT 29224 KiB

The Quickshell crash supervisor first recovered an IPC-client teardown crash without changing systemd MainPID 2040. A closed snapshot after that recovery reported PSS 108020 kB, private anonymous 58108 kB, VRAM 24656 KiB, and GTT 104984 KiB. Further live reload exhausted the executable allocator and systemd automatically restarted the service. After one final open/close and one minute closed, MainPID 20354 reported PSS 106090 kB, private anonymous 56208 kB, VRAM 15180 KiB, GTT 110360 KiB, and zero attributed surfaces. These are evidence of cache variability and automatic recovery, not the pending normal-start comparison.

Quickshell 0.3 facts used by this plan are embedded above. Reference documentation is available at:

    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/LazyLoader/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/Variants/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/QsWindow/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell.Io/Process/

## Interfaces and Dependencies

`.config/quickshell/Launcher.qml` remains the shell-facing controller. Preserve:

    signal launcherOpening
    signal launcherClosed

    property bool launcherOpen
    property string launcherQuery
    property string launcherPresentationOutput
    property int launcherPage
    property int launcherSelectedIndex
    readonly property var launcherResults
    readonly property var activeScreen

    function openLauncher(query): void
    function closeLauncher(): void
    function toggleLauncher(): void
    function launchEntry(entry): void
    function setLauncherPresentationScreen(screen): void

Its final resident children are:

    LauncherSearchModel {
        id: launcherSearch
    }

    FocusedOutputResolver {
        id: focusedOutput
    }

    IpcHandler {
        target: "launcher"

        readonly property bool presentationLoaded
        readonly property string presentationOutput

        function toggle(): void
        function open(): void
        function close(): void
        function search(query: string): void
    }

    LazyLoader {
        id: launcherPresentation
        active: root.launcherOpen && root.activeScreen !== null

        LauncherWindow {
            controller: root
            targetScreen: root.activeScreen
        }
    }

Define `.config/quickshell/LauncherWindow.qml` with this final external interface:

    PanelWindow {
        required property var controller
        required property var targetScreen
        property bool lifecycleReady: false
        property bool screenHandoffReady: true
        readonly property string outputName

        screen: targetScreen
        visible: controller.launcherOpen && screenHandoffReady
        WlrLayershell.namespace: "quickshell-launcher"

        function focusSearch(fromTouch): void
        function focusGrid(): void
        function stopOsk(): void
        function scheduleInitialFocus(): void
        function activateInitialFocus(): void
        function publishOutputScreen(actualScreen): void
        function scheduleOutputNameSync(): void
        function syncOutputName(): void
        function finishScreenHandoff(): void
        function handleClosed(): void
    }

`.config/quickshell/LauncherWindow.qml` owns all presentation-local state:

    property bool lifecycleReady
    property bool screenHandoffReady
    property bool oskFromTouch
    property bool refocusSearch
    readonly property real keyboardInset

It also owns `Process { id: oskProcess }`, `Timer { id: oskFallbackTimer }`, the input-method `Connections`, `UiScrim`, outside-click `MouseArea`, launcher content, blur `Loader`, `TextInput`, and `LauncherPager`.

Use existing dependencies only: `QtQuick`, `QtQml`, `QtQuick.Effects`, `Quickshell`, `Quickshell.Io`, `Quickshell.Wayland`, `.config/quickshell/theme`, and `.config/quickshell/ui/primitives`. Do not add another service, daemon, singleton, or external process.

Revision note: initial plan written on 2026-07-14 after reading the complete current launcher path and Quickshell 0.3 implementation constraints. It resolves the single-output loader architecture, state ordering, pending-request cancellation, output migration, OSK teardown, first-frame focus, outside-click behavior, animation preservation, process measurement, and DRM measurement.

Revision note: revised on 2026-07-14 to close on a null active output, validate disconnect and reconnect behavior, report the loaded window's actual output, guard initial target assignment with a component-completion lifecycle flag before OSK child access, test repeated initial construction separately from post-completion output movement, prescribe native reconnection and focus handlers, namespace launcher surfaces for Niri attribution, retain the entry test baseline, distinguish blur from animations, define runtime terms, and fix worktree status coverage for untracked files.

Revision note: revised on 2026-07-18 before implementation to record the execution-time worktree, runtime, process-memory, DRM-memory, layer-surface, OSK-process, and test baselines. The test expectation now distinguishes the 14 passing tests from three explicit plugin-unavailable skips.

Revision note: revised on 2026-07-18 during implementation to record extraction and final-loader completion, clean lint, IPC typing/navigation/scrim and repeated-lifecycle evidence, single-output surface attribution, live memory and DRM samples, and environment-limited validation gaps. Source inspection added a guarded `closed` handler because Quickshell 0.3 emits `closed` during visible screen reassignment and does not emit `windowConnected` from that path.

Revision note: revised on 2026-07-18 after validation stress exposed a Quickshell IPC `QLocalSocket` teardown crash. The plan records the crash artifact and supervisor recovery, distinguishes generated IpcHandler notify-signal diagnostics from component failures, excludes the recovery from the future normal-start baseline, and records the successful spaced-IPC lifecycle rerun.

Revision note: revised on 2026-07-18 after further live reload exposed a visibility binding loop and eventually exhausted Quickshell's executable allocator. The final visibility design uses an independent deferred handoff gate, output reporting converts the actual screen in the resident resolver, systemd's automatic restart is recorded rather than represented as a requested restart, and the final fresh-process lifecycle, lint, tests, journal, process, and DRM evidence are recorded.
