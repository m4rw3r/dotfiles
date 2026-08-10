# EP-009: Show a window icon and title when focus changes

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, changing the focused window in Niri will briefly show a compact on-screen display containing that window's application icon and title. It will work without changing Niri keybindings: keyboard navigation, Niri's built-in touchpad gestures, pointer focus, and application-driven focus changes all converge on the same compositor focus signal and therefore produce the same display.

The display will appear near the bottom center of the output containing the newly focused window, update in place during rapid navigation, and disappear after about 700 milliseconds. It will not accept pointer or keyboard input, reserve screen space, appear when Quickshell first starts, or compete with the launcher and control center. A user can see the result by repeatedly pressing the existing `Mod+H`, `Mod+J`, `Mod+K`, or `Mod+L` bindings, using the three-finger horizontal touchpad gesture, or clicking another window.

## Progress

- [x] (2026-07-29T12:07:58Z) Inspected the Niri configuration, installed Niri and Quickshell versions, Niri focus protocols, Quickshell feature architecture, icon resolver, overlay patterns, and test harness.
- [x] (2026-07-29T12:07:58Z) Confirmed the pre-change baseline: `scripts/check` linted 111 QML files, reported 87 ordinary test passes with no failures or skips, and reported 16 Quickshell integration test passes with no failures or skips.
- [x] (2026-07-29T12:07:58Z) Resolved the trigger policy with the user: reveal the display on every focused-toplevel change because Niri does not expose whether focus came from a gesture, keybinding, pointer action, or application request.
- [x] (2026-07-29T12:34:43Z) Added the resident focus-change controller and five embedded-plugin integration behavior tests; focused lint and integration validation pass.
- [x] (2026-07-29T12:36:43Z) Added the animated icon-and-title presentation and two lifecycle tests; focused lint passes and integration now reports 23 behavior passes.
- [x] (2026-07-29T12:42:59Z) Added per-output overlay-layer surfaces, composed the resident feature in `shell.qml`, and confirmed a clean natural reload.
- [x] (2026-07-29T12:42:59Z) Updated current documentation and passed the complete suite: 116 QML files linted, 87 ordinary tests passed, and 23 integration behaviors passed with no failures, skips, or blacklisted tests.
- [x] (2026-07-29T12:50:42Z) Reduced the card footprint, contrast, and motion distance after live user feedback requested a subtler OSD.
- [x] (2026-07-29T12:53:59Z) Made only the panel background translucent while retaining full-opacity icon and title rendering.
- [x] (2026-07-30T08:05:34Z) Further demoted both window-identity presentations with a 32-pixel-high shared caption, quieter typography and fill, less width, and restrained motion; shortened and lowered the transient OSD. Focused lint and the complete 120-file, 87-ordinary-test, 31-integration-behavior suite pass, and the latest natural reload has no window-OSD diagnostics.
- [ ] Complete live visual acceptance (completed: natural reload has no feature errors, initial focus produced no surface, and idle Niri layers contain no `quickshell-window-osd`; remaining: direct keyboard, pointer, touchpad, fullscreen, overlay-blocking, input, and multi-output observations).

## Surprises & Discoveries

- Observation: no Niri IPC subprocess or keybinding wrapper is necessary on this machine.
  Evidence: installed Quickshell 0.3.0 exposes `ToplevelManager.activeToplevel`, and Niri's `zwlr-foreign-toplevel-management-v1` implementation marks only the keyboard-focused window active. The exposed toplevel includes its `title`, `appId`, and `screens`.

- Observation: Niri cannot identify the cause of a focus change through either foreign-toplevel management or its IPC event stream.
  Evidence: Niri IPC emits `WindowFocusChanged { id }` without gesture, keyboard, pointer, or application-origin metadata. Exact filtering would require a Niri protocol change or compositor patch. The user selected all focus changes instead.

- Observation: Niri deliberately reports the old foreign toplevel inactive before reporting the new one active.
  Evidence: `src/protocols/foreign_toplevel.rs` in the local Niri checkout saves the focused window for last so it first deactivates the previous window and then activates the new focused window. Quickshell may therefore expose a transient null `activeToplevel`; the controller must ignore null transitions rather than erase a valid display snapshot.

- Observation: the built-in Niri recent-windows switcher is not the requested display.
  Evidence: Niri 26.04 can show live previews and titles while a modifier-backed switcher remains open, but it does not show application icons and does not accompany ordinary spatial gesture navigation.

- Observation: the existing icon resolver already handles the important fallback chain.
  Evidence: `ui/primitives/ResolvedIconImage.qml` forwards an icon, desktop-entry identifier, application name, and fallback to `icons/IconResolver.qml`. The resolver recognizes the machine-specific Alacritty alias, freedesktop theme icons, direct sources, and the `application-x-executable` fallback alias.

- Observation: the installed Quickshell package statically links its QML plugins into the `qs` executable, so stock `qmltestrunner` cannot instantiate any component importing `Quickshell` or `Quickshell.Wayland`.
  Evidence: the planned ordinary controller test failed to compile with `module "Quickshell" plugin "quickshell-coreplugin" not found`; the same test passes inside the existing `qs`-hosted integration runner. The controller must import those modules to retain direct `ToplevelManager.activeToplevel` and `Quickshell.screens` production defaults.

## Decision Log

- Decision: reveal the OSD on every focused-toplevel change.
  Rationale: this is the only robust policy that covers both Niri's built-in touchpad gestures and direct compositor actions without replacing bindings or patching Niri. It also gives consistent feedback regardless of input device.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: implement the OSD as a Quickshell feature under `features/windowosd/`.
  Rationale: Quickshell is already the resident shell, owns the existing volume and notification overlays, exposes the required Wayland focus protocol, and has the theme and icon-resolution infrastructure needed by the presentation. A separate daemon would duplicate all of those facilities.
  Date/Author: 2026-07-29 / OpenCode

- Decision: use `ToplevelManager.activeToplevel` rather than `niri msg --json event-stream`.
  Rationale: the foreign-toplevel signal is typed, event-driven, and already available inside the QML process. It avoids a child process, JSON state replication, restart handling, and a second mapping from Niri window IDs to icons.
  Date/Author: 2026-07-29 / OpenCode

- Decision: snapshot title, application ID, and target screen in the controller.
  Rationale: foreign-toplevel objects are compositor-owned and may change or disappear while the exit animation is still visible. Plain snapshot values make the presentation lifetime independent of the source object's lifetime.
  Date/Author: 2026-07-29 / OpenCode

- Decision: create one normally-unmapped overlay surface per output with `Variants`.
  Rationale: the active toplevel already supplies output membership. Stable per-output surfaces avoid changing a mapped `PanelWindow.screen` during rapid cross-output focus changes, while `visible: false` keeps every non-target surface unmapped when idle.
  Date/Author: 2026-07-29 / OpenCode

- Decision: use the Wayland overlay layer and an empty input region.
  Rationale: Niri places fullscreen windows above the top layer, so the OSD must use the overlay layer to remain visible in fullscreen. An empty input region and no keyboard focus guarantee that feedback cannot interfere with applications.
  Date/Author: 2026-07-29 / OpenCode

- Decision: suppress the initial active toplevel and do not reveal stale state after an overlay blocker closes.
  Rationale: starting or hot-reloading Quickshell is not a user navigation action. Likewise, a focus change hidden behind the launcher or control center should not appear later after its context is gone.
  Date/Author: 2026-07-29 / OpenCode

- Decision: run the five controller behavior tests in the embedded-plugin integration suite rather than stock `qmltestrunner`.
  Rationale: separating the state machine from its three-line production protocol wrapper solely to accommodate the statically linked package would add a production abstraction with no runtime value. Integration exercises the real controller and plugin environment while retaining injected fixture toplevels and short timers.
  Date/Author: 2026-07-29 / OpenCode

- Decision: use a compact, low-contrast card after initial live feedback.
  Rationale: the original 48-pixel icon, large title, strong border, and 12-pixel translation made routine focus feedback too prominent. A 36-pixel icon, medium title, subtle border, tighter insets, 90% panel-background alpha, and four-pixel translation preserve recognition while keeping the icon and title crisp and competing less with application content.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: supersede the first compact treatment with a lightweight shared caption and a shorter transient lifetime.
  Rationale: a 24-pixel icon, 12-pixel medium-weight title, 72% panel fill, 12-pixel radius, and tighter bounds reduce visual mass without lowering content opacity. A 700-millisecond lifetime and 16-pixel output inset make routine focus changes less persistent and peripheral while preserving legibility.
  Date/Author: 2026-07-30 / User and OpenCode

## Outcomes & Retrospective

The implementation is Code complete. The resident controller snapshots the compositor's focused toplevel, the lightweight low-contrast caption resolves the application icon and title, and normally-unmapped per-output overlay surfaces present it without input or layout reservations. The complete automated suite passes, the resident shell reloaded naturally without feature diagnostics, and idle Niri layer inspection confirms the OSD is absent after settling. Direct visual, input, fullscreen, and multi-output observations remain before this plan can be marked Implemented. No Niri configuration, Niri source, systemd unit, external package, process, IPC target, or keybinding changed.

## Context and Orientation

The relevant work tree is the home-directory dotfiles tree. Quickshell source lives at `.config/quickshell/`; when Git inspection is needed, run `git --git-dir=$HOME/.cfg/ --work-tree=$HOME` rather than ordinary `git` from that directory. Do not restart the resident Quickshell process. Quickshell automatically reloads changed QML, and this repository explicitly requires preserving the running session.

`shell.qml` is the production composition root. It creates resident feature controllers and concrete feature surfaces. User-visible capabilities live under `features/<feature>/`; shared visual primitives live under `ui/`; theme tokens live in `theme/Theme.qml`; and icon lookup lives in `icons/IconResolver.qml`. Cross-directory QML imports use `qs.*`, and source directories intentionally contain no `qmldir` manifests.

The closest existing feature is the volume overlay:

- `features/volume/VolumeOverlayController.qml` snapshots state and owns reveal timing.
- `features/volume/VolumeOverlayContent.qml` keeps its surface mapped until opacity and slide animations finish.
- `features/volume/VolumeOverlaySurface.qml` uses a noninteractive Wayland overlay-layer `PanelWindow`.

The new feature should follow those lifecycle conventions without introducing a generic overlay base class. Window focus has different source state, output placement, dimensions, and content, so direct components remain clearer than conditional shared infrastructure.

In this plan, “toplevel” means an ordinary application window advertised by the compositor through Wayland's foreign-toplevel protocol. `ToplevelManager.activeToplevel` is Quickshell's current focused toplevel or null. The toplevel's `screens` property lists the outputs on which Niri reports the window. An “OSD” is the short-lived, noninteractive on-screen display created by this feature.

Current Niri bindings in `.config/niri/config.kdl` use `focus-column-left`, `focus-window-down`, `focus-window-up`, and `focus-column-right` for `Mod+H/J/K/L` and the arrow keys. Niri also implements its horizontal three-finger touchpad gesture internally. The new feature observes the resulting focus state, so none of these bindings should be edited or wrapped.

The pre-change toolchain is Quickshell 0.3.0, Niri `26.04 (v26.04-36-g49fc6117-modified)`, Qt 6.11.1, and qmllint 6.11.1. Before implementation, `.config/quickshell/scripts/check` passes with 111 linted QML files, 87 ordinary test passes, and 16 integration scenario passes.

## Plan of Work

First add `features/windowosd/WindowOverlayController.qml` as a resident, nonvisual `Item`. Give it an overridable `focusedToplevel` property whose production default is `ToplevelManager.activeToplevel`; this keeps production wiring direct while allowing tests to inject plain fixture objects. The controller must expose snapshot properties `title`, `appId`, and `targetScreen`, plus `active` and `overlayBlocked` state. It must own a single-shot hide timer with a production interval of 700 milliseconds.

On construction, the controller must snapshot an already-focused toplevel without revealing the OSD, then mark itself initialized. On every later non-null `focusedToplevel` change, snapshot bounded strings and choose the first advertised screen. If no screen is advertised, use the first current `Quickshell.screens` entry when available. Use the application ID when the title is blank, and use `Untitled window` only when both are blank. If `overlayBlocked` is false, set `active` and restart the hide timer. If blocked, update the snapshot but remain inactive. A null transition must neither clear the snapshot nor restart the timer. Changing `overlayBlocked` to true must immediately deactivate the OSD and stop its timer; changing it back must not reveal old state.

Add `tests/integration/case_window_overlay_controller.qml` before composing any Wayland surface. Use injected fixture objects with `title`, `appId`, and `screens` properties and an overridable short hide interval. Cover initial-focus suppression, a later focus snapshot and reveal, rapid focus replacement with timer restart, blocker behavior, null-transition preservation, blank-title fallbacks, snapshot bounds, and target-screen selection. Run this case in the embedded-plugin integration suite because the controller's production `Quickshell` imports cannot be loaded by the installed package's stock `qmltestrunner`.

Next add `features/windowosd/WindowOverlayContent.qml`. Its public properties must be plain snapshot values: `title`, `appId`, and `active`. Follow the volume content's lifecycle pattern by exposing `presentationVisible`, which remains true while either the controller is active or an exit animation has not settled. Use opacity and a small downward translation for entrance and exit; use `Theme.motionFast` and `Theme.motionBase` rather than new timing tokens.

The visual should be a bottom-center horizontal caption built from `Ui.UiSurface`, with a 72%-opaque `Theme.panelOverlay`-derived background, `Theme.radiusSm`, `Theme.stroke`, and `Theme.borderSubtle`. Keep icon and text opacity independent from the translucent background. Use a 24 logical-pixel icon, four-pixel vertical padding, and one `Ui.UiText` title at `Size.Small` with medium weight. Cap the title area near 360 logical pixels, force one line, and use `Text.ElideRight`. Resolve the icon through `Ui.ResolvedIconImage` with the snapshot application ID supplied as `icon`, `desktopEntry`, and `appName`, and use `application-x-executable` as the fallback so the existing alias resolves to the local generic application glyph. Do not display the application ID as redundant secondary text.

Add `tests/integration/case_window_overlay.qml` to characterize content lifecycle. It must prove that `presentationVisible` outlives the fade after `active` becomes false and that reactivation during the exit animation keeps the presentation mapped. Add both new cases to `integration.qml`, increase `expectedTestCount` from 16 to 23, and change the expected marker in `scripts/check-integration` from 16 to 23. The seven added behaviors are five controller tests and two content-lifecycle tests.

Then add `features/windowosd/WindowOverlaySurface.qml` with a `Variants` root over `Quickshell.screens`. Each delegate is a `PanelWindow` whose `modelData` is its screen and whose required controller is the shared `WindowOverlayController`. Anchor each window left, right, and bottom; keep its height content-sized plus bottom margin; use a transparent color, `ExclusionMode.Ignore`, `aboveWindows: true`, `WlrLayer.Overlay`, `WlrKeyboardFocus.None`, and namespace `quickshell-window-osd`. Set an empty `Region` as the input mask. A delegate is visible only when its screen equals the controller's retained `targetScreen` and its content's `presentationVisible` is true. Place content at horizontal center with `Theme.gapMd` below it.

Modify `shell.qml` to import `qs.features.windowosd as WindowOsdFeature`, create one resident `WindowOverlayController`, and set `overlayBlocked` whenever `root.activeOverlay` is nonempty. Create one `WindowOverlaySurface` using that controller alongside the other feature surfaces. Keep protocol observation inside the feature and keep `shell.qml` limited to composition and cross-feature overlay coordination. Do not add an IPC target, spawn a process, or touch `.config/niri/config.kdl`.

Update `.config/quickshell/README.md` after the implementation. Add the window-focus OSD to the capability summary, architecture list, and relevant behavior documentation. State that it follows every focused-toplevel change, is suppressed during shell-owned overlays, and needs no Niri binding wrappers.

Finally run the complete automated suite, inspect only the intended dotfile changes, allow the resident Quickshell instance to reload naturally, and perform live acceptance. Update this plan's living sections and `execplans/README.md` with actual timestamps, counts, discoveries, and final status. Do not mark the plan Implemented until the visual and input behavior has been observed in the real Niri session.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell` unless a command says otherwise. Before editing implementation files, inspect current unrelated changes without modifying them:

    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" status --short -- . ../niri
    ./scripts/check

The first implementation milestone adds the controller and its integration test. Run:

    ./scripts/with-qml-modules qmllint -E \
      features/windowosd/WindowOverlayController.qml \
      tests/integration/case_window_overlay_controller.qml \
      integration.qml
    ./scripts/check-integration

Expect no lint diagnostics except the wrapper's permitted `QML_IMPORT_PATH` informational line. In the completed tree, integration includes this case and must report all 23 behaviors passing.

The second milestone adds content and integration coverage. Run:

    ./scripts/with-qml-modules qmllint -E \
      features/windowosd/WindowOverlayContent.qml \
      tests/integration/case_window_overlay.qml \
      integration.qml
    ./scripts/check-integration

Expect the final integration marker to be:

    QS_INTEGRATION_RESULT: PASS tests=23 failures=0 skips=0

The third milestone adds the surface, root composition, and documentation. Run:

    ./scripts/with-qml-modules qmllint -E \
      features/windowosd/*.qml shell.qml
    ./scripts/check

The ordinary aggregate remains 87 passes because all seven new behaviors require the statically linked Quickshell plugins and run in integration. With five new QML files, lint rises from 111 to 116 files. Integration must report exactly 23 behavior tests. The authoritative acceptance is zero failures, zero skips, and zero blacklisted tests.

After the resident shell reloads the change, inspect its recent runtime log without restarting it:

    qs log -t 200 --no-color
    niri msg --json layers

The log must contain no new QML binding, type, import, or destroyed-object error from `windowosd`. While the OSD is visible, Niri's layer output should include `quickshell-window-osd` on the target output; after the exit animation, the corresponding surface must be unmapped rather than continuously rendered.

Exercise the feature with the existing Niri session:

    1. Press `Mod+H` and `Mod+L` repeatedly across several windows.
    2. Press `Mod+J` and `Mod+K` in a column containing multiple windows.
    3. Use the three-finger horizontal touchpad gesture.
    4. Click another window.
    5. Repeat with a fullscreen window focused.
    6. If more than one output is connected, move focus across outputs.
    7. Open the launcher and control center while an OSD is visible.

Record observations in this plan. The icon and title must update to the newly focused window, rapid changes must extend the timeout rather than stack cards, and the card must appear on the destination output. It must remain visible above fullscreen content, accept no input, reserve no layout space, disappear after the timeout and animation, and hide rather than overlap the launcher or control center.

Inspect the final diff:

    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff --check -- \
      .
    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff -- \
      shell.qml \
      features/windowosd \
      tests/integration/case_window_overlay_controller.qml \
      tests/integration/case_window_overlay.qml \
      integration.qml \
      scripts/check-integration \
      README.md \
      execplans/ep-009-window-focus-osd.md \
      execplans/README.md

Preserve unrelated worktree changes. Do not use reset, checkout, or another destructive Git command.

## Validation and Acceptance

Automated acceptance requires `./scripts/check` to exit zero. The lint phase must report 116 QML files, the unchanged plugin-independent ordinary suite must report 87 passes, and the integration phase must report exactly `tests=23 failures=0 skips=0`.

Behavioral acceptance requires all of the following observations in the live Niri session:

- The first active window observed during Quickshell startup or hot reload does not produce an OSD.
- Every later focused-window change shows one card with the destination window's icon and title.
- Blank titles fall back to application ID, and unresolved icons use the generic application glyph rather than an empty image.
- Repeated navigation updates one card and restarts its approximately 700 millisecond lifetime.
- Keyboard, touchpad gesture, pointer, fullscreen, and application-driven focus paths behave consistently.
- The card appears only on the newly focused window's output and remains above fullscreen content.
- The card neither receives keyboard focus nor intercepts pointer/touch input and does not alter tiled layout dimensions.
- Opening the launcher or control center suppresses the card; closing either does not reveal stale focus information.
- The `quickshell-window-osd` surface is unmapped after its exit animation.
- Quickshell's runtime log contains no new errors attributable to the feature.

The implementation is Code complete if all automated checks pass but live-session or suitable multi-output evidence cannot be collected. It is Implemented only after the available live checks pass and any unavailable hardware-dependent check is explicitly recorded rather than assumed.

## Idempotence and Recovery

All planned source changes are additive except small composition, test-count, and documentation updates. Lint and test commands are safe to repeat. Quickshell's module wrapper creates temporary manifests outside the source tree and removes them after each command.

Do not restart Quickshell to recover from a QML error. Fix the source and let the resident process reload it. If a partially written surface prevents reload, temporarily remove only the new `WindowOverlaySurface` instantiation from `shell.qml`, fix and lint the feature files, then restore the instantiation. Do not delete or reset unrelated user changes.

If `ToplevelManager.activeToplevel` proves unreliable in the live session despite the installed protocol support, record the exact runtime evidence before changing design. The fallback is one resident `niri msg --json event-stream` process that maintains window metadata and reacts to `WindowFocusChanged`; it is not to wrap every keybinding. Switching to that fallback is a plan-level decision and must update the Decision Log, interfaces, tests, and recovery instructions before implementation continues.

## Artifacts and Notes

Pre-change automated evidence from 2026-07-29:

    check: linting 111 QML files
    check: lint PASS
    Totals: 87 passed, 0 failed, 0 skipped, 0 blacklisted
    QS_INTEGRATION_RESULT: PASS tests=16 failures=0 skips=0
    check: PASS

Post-change automated and runtime evidence from 2026-07-29:

    check: linting 116 QML files
    check: lint PASS
    Totals: 87 passed, 0 failed, 0 skipped, 0 blacklisted
    QS_INTEGRATION_RESULT: PASS tests=23 failures=0 skips=0
    check: PASS
    INFO: Reloading configuration...
    INFO: Configuration Loaded

After the natural reload, `niri msg --json layers` listed only the wallpaper background and bottom-layer surfaces. The absence of `quickshell-window-osd` confirms initial-focus suppression and idle unmapping; a visible-to-settled transition still requires direct live observation.

Installed versions:

    Quickshell 0.3.0 (revision 59e9c47b0eb48a9e4bcf9631fa062ee939bd2e83, distributed by Gentoo GURU)
    niri 26.04 (v26.04-36-g49fc6117-modified)
    qmllint 6.11.1

## Interfaces and Dependencies

`features/windowosd/WindowOverlayController.qml` must expose at least these properties, with equivalent narrow types where QML permits them:

    property var focusedToplevel: ToplevelManager.activeToplevel
    property bool overlayBlocked: false
    property bool active: false
    property string title: ""
    property string appId: ""
    property var targetScreen: null
    property int hideDelayMs: 700

It must expose behavior equivalent to `snapshotToplevel(toplevel)` and `revealFocusedToplevel()`, though exact private function names are not compatibility contracts. The test must be able to inject fixture toplevels and shorten `hideDelayMs` without changing production defaults.

`features/windowosd/WindowOverlayContent.qml` must expose:

    property string title: ""
    property string appId: ""
    property bool active: false
    property int fadeDurationMs: Theme.motionFast
    property int slideDurationMs: Theme.motionBase
    readonly property bool presentationVisible: ...

`features/windowosd/WindowOverlaySurface.qml` must require a `WindowOverlayController`, create delegates from `Quickshell.screens`, and use `quickshell-window-osd` as its Wayland layer namespace.

Production dependencies are limited to installed QtQuick, Quickshell, `Quickshell.Wayland`, `qs.theme`, `qs.ui.primitives`, and the existing feature import mechanism. Do not add a package, shell script, Niri config stanza, systemd service, IPC handler, polling loop, source `qmldir`, or generic overlay abstraction.

Revision note, 2026-07-29: Initial plan created after inspecting the live machine configuration and resolving the focus-trigger policy with the user. It chooses Quickshell's typed foreign-toplevel signal over Niri IPC and records the pre-change automated baseline.

Revision note, 2026-07-29: Implementation completed through automated and natural-reload acceptance. Controller tests moved to the embedded-plugin suite after stock `qmltestrunner` proved unable to load the statically linked Quickshell modules; counts, commands, outcomes, and remaining live acceptance were updated accordingly.

Revision note, 2026-07-29: The presentation specification was reduced in size, contrast, and motion distance in response to the user's initial live feedback that the OSD should be subtler.

Revision note, 2026-07-29: Panel transparency now applies to the surface fill rather than the entire card so application content can show through without reducing icon or title clarity.

Revision note, 2026-07-30: The shared identity visual became a 32-pixel-high caption with a 24-pixel icon, small medium-weight title, 72% fill, and narrower bounds. The transient presentation now lasts 700 milliseconds and sits 16 pixels from the output edge.
