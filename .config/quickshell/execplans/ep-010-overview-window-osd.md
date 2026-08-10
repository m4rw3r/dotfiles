# EP-010: Show the focused window identity during Niri Overview

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, Niri Overview will show a persistent bottom-center card containing the selected window's application icon and title. The card appears only while Overview is open and a focused window exists, updates immediately as Overview focus changes, reserves no space, and captures no pointer or keyboard input.

The feature remains part of the existing Quickshell process and `features/windowosd/` architecture. The existing short-lived focus OSD is suppressed for the entire Overview session, preventing two cards from overlapping. No standalone Quickshell configuration, subprocess, service, or Niri binding wrapper is introduced.

## Progress

- [x] (2026-07-29T13:19:24Z) Confirmed the current 116-file lint, 87 ordinary tests, and 23 integration behaviors pass before implementation.
- [x] (2026-07-29T13:19:24Z) Verified installed `Socket`, `SplitParser`, desktop-entry, layer-shell APIs and captured Niri's live initial event-stream shape.
- [x] (2026-07-29T13:27:16Z) Added the socket-backed Niri Overview/window event-state controller and six integration behaviors; focused lint and all 29 integration behaviors pass.
- [x] (2026-07-29T13:29:56Z) Extracted the shared compact identity card and added the immediate-lifecycle per-output Overview surface; focused lint and all 29 integration behaviors pass.
- [x] (2026-07-29T13:49:16Z) Composed shared suppression, updated documentation, and passed the complete suite: 120 QML files linted, 87 ordinary tests passed, and 30 integration behaviors passed.
- [x] (2026-07-29T14:11:35Z) Repositioned the Overview card beneath the centered focused-workspace rectangle after direct visual feedback showed the output-bottom position was too low.
- [x] (2026-07-29T14:16:56Z) Confirmed from the user's live screenshot that the focused tile ends near physical `y=938` and the card begins near `y=962`, matching the intended 16-logical-pixel gap after output scaling.
- [x] (2026-07-29T14:20:31Z) Centered the card in Niri's inter-workspace Overview gap after a second screenshot showed its lower edge overlapping the next workspace.
- [x] (2026-07-29T14:25:17Z) Reduced only the Overview card to roughly 40 logical pixels high so it fits comfortably inside the approximately 46-pixel inter-workspace gap.
- [x] (2026-07-29T15:12:37Z) Added a restrained 120-millisecond fade-and-scale entry animation while preserving immediate unmapping when Overview closes.
- [x] (2026-07-29T15:17:33Z) Replaced entry scaling with a 12-logical-pixel upward slide from below while retaining the 120-millisecond fade.
- [x] (2026-07-29T19:01:16Z) Replaced terminal failed-socket state with disposable connection generations, capped exponential reconnect backoff, and real local-socket recovery coverage; all 31 integration behaviors pass.
- [x] (2026-07-30T08:05:34Z) Demoted the persistent Overview presentation to the shared 32-pixel-high caption, narrowed its title, and reduced entry translation from 12 to four logical pixels. Focused lint and the complete 120-file, 87-ordinary-test, 31-integration-behavior suite pass, and the latest natural reload has no window-OSD diagnostics.
- [ ] Complete remaining live acceptance (completed: natural reload, real Overview open/close, target-output overlay mapping, keyboard interactivity `None`, immediate idle unmapping, and no transient OSD overlap; remaining: direct title/icon observation during navigation, selected-window close, pointer pass-through, reconnect, and multi-output hardware).

## Surprises & Discoveries

- Observation: Niri replicates complete state when an event-stream connection opens.
  Evidence: the live stream first emitted `WindowsChanged` with the focused window record, then `OverviewOpenedOrClosed`, followed by unrelated variants. The controller can initialize without issuing separate window or Overview queries.

- Observation: Niri window records do not include an output name.
  Evidence: the installed `niri-ipc` `Window` structure contains `workspace_id` but no output. `WorkspacesChanged` supplies each workspace's output, so the controller tracks workspace output names and uses the foreign-toplevel screen only as a fallback.

- Observation: Niri clears ordinary window focus while Overview is open.
  Evidence: live `WindowsChanged` replication while Overview was open marked every window `is_focused: false`, while the focused workspace retained its selected `active_window_id`. Overview navigation therefore requires `WorkspacesChanged`, `WorkspaceActiveWindowChanged`, and `WorkspaceActivated` in addition to the original handover's window-focus variants. Workspace output names also provide exact multi-output placement.

- Observation: stock `qmltestrunner` cannot load Quickshell's statically linked C++ modules on this machine.
  Evidence: EP-009 recorded `quickshell-coreplugin not found` outside the `qs` executable. Controller tests therefore run in the existing embedded-plugin integration suite; ordinary state tests disable socket I/O, while reconnect coverage uses an in-process `SocketServer`.

- Observation: Quickshell 0.3 retains the native socket after an initial connection failure.
  Evidence: `Socket::onSocketError()` emits only `error`; it does not clear the retained `QLocalSocket` or emit `connectionStateChanged`. Retrying the same QML `Socket` instance is therefore ineffective after `ServerNotFoundError`.

- Observation: this icon theme does not provide a loadable `application-x-executable` fallback.
  Evidence: the natural reload logged `Could not load icon "application-x-executable?fallback=application-x-executable"`. The existing `IconResolver` already maps that fallback name to the local generic application glyph, so missing desktop entries use that source after a checked theme lookup.

- Observation: Niri IPC does not expose a tiled window's transformed Overview rectangle.
  Evidence: `WindowLayout.tile_pos_in_workspace_view` is always null for scrolling-layout tiles in the installed Niri source. Niri centers the active workspace at configured Overview zoom `0.5`, so its lower edge can still be computed exactly from output height even though arbitrary stacked-window edges cannot.

- Observation: Niri's Overview workspace gap is `10%` of output height multiplied by Overview zoom.
  Evidence: installed Niri computes `gap = view_size.h * 0.1 * zoom`. The shared card is approximately as tall as that gap, so centering it is more stable than adding a positive offset below the focused workspace.

## Decision Log

- Decision: integrate the Overview OSD into the existing `features/windowosd/` feature and default `shell.qml`.
  Rationale: one QML engine can directly share Overview state with the transient OSD, eliminating cross-process coordination and duplicate visual state.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: use one resident Niri `EventStream` socket as the authoritative Overview/window source.
  Rationale: `OverviewOpenedOrClosed` is available only through Niri IPC, and the same stream supplies complete window metadata and focus changes without polling.
  Date/Author: 2026-07-29 / OpenCode

- Decision: extract the visual card but retain separate transient and persistent surface lifecycles.
  Rationale: both OSDs should have identical icon/title styling, but the existing focus card animates after a timer while the Overview card must map and unmap directly with Overview state.
  Date/Author: 2026-07-29 / OpenCode

- Decision: clear replicated state and replace the complete `Socket` object after every error or disconnect, retrying after 1, 2, 4, 8, 16, then 30 seconds.
  Rationale: stale Overview state is worse than temporary absence, and recreating the QML object releases Quickshell's retained failed native socket. Capped exponential backoff avoids persistent one-second warning churn while every successful connection resets the delay and receives a complete state snapshot.
  Date/Author: 2026-07-29 / OpenCode

- Decision: honor explicit machine aliases, then use checked desktop-entry theme icons, then the local generic-app fallback.
  Rationale: this preserves the existing Alacritty alias instead of loading its warning-producing desktop SVG, retains `DesktopEntries.heuristicLookup` for ordinary applications, and avoids a broken image-provider URL when the freedesktop generic icon is absent.
  Date/Author: 2026-07-29 / OpenCode

- Decision: treat the focused workspace's active window as the Overview selection.
  Rationale: this is the state Niri preserves and updates during Overview; `WindowFocusChanged` becomes null when Overview takes focus and cannot satisfy immediate display or navigation updates on this installed version.
  Date/Author: 2026-07-29 / OpenCode

- Decision: position the card 16 logical pixels below the focused Overview workspace's lower edge.
  Rationale: the focused workspace is centered by Niri and uses the configured 0.5 Overview zoom. This puts the card immediately beneath the selected application region on the controlled machine instead of near the physical output edge, while retaining a safe bottom-margin clamp for small outputs.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: supersede the fixed 16-pixel offset by centering the card in Niri's computed inter-workspace gap.
  Rationale: direct visual feedback showed the fixed offset pushed the card's lower edge over the following workspace. Mirroring Niri's `height * 0.1 * zoom` gap formula moves the card up about 19 logical pixels and balances any unavoidable overlap when the card is slightly taller than the gap.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: make shared card dimensions configurable and use a compact Overview variant.
  Rationale: the transient OSD already has the desired size, while the Overview gap is narrower than its 52-pixel card. A tokenized 32-pixel icon, four-pixel vertical padding, eight-pixel content gap, and 400-pixel title cap reduce the Overview card to about 40 pixels without duplicating its visual component.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: animate only Overview-card entry with opacity and a four-percent scale change.
  Rationale: a 120-millisecond `0.96` to `1.0` scale plus fade softens initial mapping without distracting motion. Keeping the surface visibility bound directly to Overview state preserves immediate exit and strict Overview-only visibility.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: supersede entry scaling with a short upward slide from below.
  Rationale: fading while translating from a 12-logical-pixel downward offset communicates where the card enters more clearly than scaling, while the 120-millisecond duration remains subtle.
  Date/Author: 2026-07-29 / User and OpenCode

- Decision: supersede the Overview-specific 40-pixel card with the quieter shared caption and reduce its entry travel.
  Rationale: the identity display remains present throughout Overview, so reducing it to a 24-pixel icon, 12-pixel medium-weight title, 72% fill, and four-pixel translation lowers persistent salience while retaining crisp content and the established inter-workspace placement.
  Date/Author: 2026-07-30 / User and OpenCode

## Outcomes & Retrospective

The implementation is Code complete. One resident Niri socket now maintains copied window and workspace maps; a shared lightweight identity caption appears persistently on the selected workspace's output during Overview, and the transient focus OSD is blocked for the same interval. Automated validation is clean, natural reload succeeded, and live layer inspection proved the Overview namespace maps alone as an input-free overlay and unmaps on close. Direct visual navigation, close-window, pointer, reconnect, and multi-output observations remain before marking the plan Implemented.

## Context and Orientation

The Quickshell source root is `.config/quickshell/`. Use `git --git-dir=$HOME/.cfg/ --work-tree=$HOME` for Git inspection and do not restart the resident shell; it reloads source changes automatically. Preserve unrelated worktree changes.

`shell.qml` composes the transient `WindowOverlayController`, the resident `NiriOverviewController`, and both per-output surfaces from `features/windowosd/`. `WindowIdentityCard.qml` owns their shared compact icon/title visual. `WindowOverlayContent.qml` wraps that card with the transient timer animation, while `OverviewOverlaySurface.qml` maps it directly from persistent Overview state.

Niri IPC is a newline-delimited JSON protocol over the Unix socket named by `NIRI_SOCKET`. Sending the JSON string `"EventStream"` followed by a newline switches that connection into a read-only stream. Each event is an object with one variant key, such as `{ "OverviewOpenedOrClosed": { "is_open": true } }`. Unknown variants are expected and must be ignored.

## Plan of Work

Add `features/windowosd/NiriOverviewController.qml` as a nonvisual resident `Item`. It owns a loader-created `Socket` generation connected to `Quickshell.env("NIRI_SOCKET")`, writes and flushes `"EventStream"\n` after connection, and parses complete lines with `SplitParser`. Expose a `socketEnabled` property so ordinary integration tests can disable real I/O while calling `handleEvent` and `handleLine` directly.

The controller stores `overviewOpen`, `windowsById`, `focusedWindowId`, and copied active-window/output maps keyed by workspace ID. Every handled event creates and assigns copied maps rather than mutating current objects. Derive `focusedWindow`, bounded `title` and `appId`, an alias/desktop-entry/generic icon source, and `targetScreen` from the focused workspace output with an overridable foreign-toplevel fallback. Window and workspace replacement events replace all relevant state; incremental open/change, close, focus, activation, and active-window events update it. Unknown or malformed events do nothing. Errors and disconnects reset all state, unload the current socket generation, and retry with exponential backoff capped at 30 seconds; connection resets the backoff.

Add `tests/integration/case_niri_overview_controller.qml`. Cover complete replication, copied incremental updates, selected-window closure, workspace active-window navigation, Overview visibility, unknown/malformed input, icon/text fallbacks, aliases, target-screen selection, repeated connection refusal, capped backoff, state reset, and recovery. Register eight behaviors, a socket-disabled subject, and a test-only local `SocketServer` in `integration.qml`, then update `scripts/check-integration` to 31 total behaviors.

Extract `features/windowosd/WindowIdentityCard.qml` from `WindowOverlayContent.qml`. The shared caption accepts `title`, a resolved `iconSource`, and optional dimension overrides. Its defaults use a 24-pixel icon, four-pixel vertical padding, eight-pixel horizontal padding and content gap, a 12-pixel medium-weight title, 72% panel fill, and a 12-pixel radius. `WindowOverlayContent.qml` keeps all current animation properties and default caption dimensions. The Overview surface narrows the title cap to 300 pixels so it fits comfortably inside Niri's inter-workspace gap.

Add `features/windowosd/OverviewOverlaySurface.qml` with `Variants` over `Quickshell.screens`. Each delegate is a bottom-anchored, overlay-layer `PanelWindow` with ignored exclusion, no keyboard focus, and an empty input region. It is visible only for the controller's target screen while `overviewOpen` and `focusedWindow` are both present. Compute its bottom inset from output height, configured Overview zoom, and Niri's `0.1` workspace-gap ratio so the caption is centered between the focused and following workspaces. Animate entry over `Theme.motionFast` by fading while translating upward from a `Theme.nudge` downward offset, but retain immediate unmapping on exit. It uses namespace `quickshell-overview-window-osd`.

Modify `shell.qml` to create one `NiriOverviewController`, add `overviewController.overviewOpen` to the transient controller's blocker expression, and instantiate `OverviewOverlaySurface`. Update `README.md`, this plan, and `execplans/README.md`. Do not create `niri-overview/shell.qml` or modify Niri configuration.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`. Validate focused files while implementing:

    ./scripts/with-qml-modules qmllint -E \
      features/windowosd/*.qml \
      tests/integration/case_niri_overview_controller.qml \
      integration.qml shell.qml
    ./scripts/check-integration
    ./scripts/check

Inspect the natural reload and layer state without restarting Quickshell:

    qs log -t 100 --no-color
    niri msg --json layers

Open Overview with the existing `Mod+O` binding. Verify the persistent card appears immediately, follows focus, clears when the focused window closes, receives no input, and disappears immediately when Overview closes. Confirm the transient `quickshell-window-osd` never overlaps it.

## Validation and Acceptance

Automated acceptance requires `./scripts/check` to report 120 linted QML files, 87 ordinary passes, and `QS_INTEGRATION_RESULT: PASS tests=31 failures=0 skips=0`. Tests prove map reassignment, every required window/workspace event variant, stale-focus removal, ignored unknown/malformed events, icon/text fallbacks, alias precedence, target-screen selection, repeated failed retries, capped backoff, disconnect reset, and recovery.

Live acceptance requires the Overview card to be absent outside Overview, present whenever Overview has a focused window, updated on focus changes, and removed when focus or Overview disappears. It must reserve no space, capture no input, remain above Overview content, use the generic icon for missing entries, and coexist with the transient OSD only through mutual exclusion. Disconnecting and reconnecting the socket must not retain stale content.

The plan is Code complete when automated checks and natural reload pass. It is Implemented after live visual, input, close-window, and reconnect behavior is observed.

## Idempotence and Recovery

All source and test changes are additive except the card extraction and small composition/count/documentation edits. Validation commands are safe to repeat. The controller resets state and destroys the failed socket generation before reconnecting, so retries cannot accumulate stale window records or native sockets.

Do not restart Quickshell to recover from errors. Remove only the new Overview surface instantiation if needed, fix and lint the source, then restore composition. Never reset or overwrite unrelated user changes.

## Artifacts and Notes

Pre-change evidence:

    check: linting 116 QML files
    Totals: 87 passed, 0 failed, 0 skipped, 0 blacklisted
    QS_INTEGRATION_RESULT: PASS tests=23 failures=0 skips=0
    check: PASS

The live initial stream contained `WindowsChanged`, `OverviewOpenedOrClosed`, and unrelated variants such as `KeyboardLayoutsChanged`, confirming both complete replication and the need to ignore unknown events.

Post-change evidence:

    check: linting 120 QML files
    Totals: 87 passed, 0 failed, 0 skipped, 0 blacklisted
    QS_INTEGRATION_RESULT: PASS tests=30 failures=0 skips=0
    check: PASS
    {"namespace":"quickshell-overview-window-osd","output":"eDP-1","layer":"Overlay","keyboard_interactivity":"None"}

Reconnect-hardening evidence:

    QS_INTEGRATION_RESULT: PASS tests=31 failures=0 skips=0

While Overview was open, `niri msg --json layers` contained the Overview namespace and no `quickshell-window-osd`; after `close-overview`, neither OSD namespace remained.

The user's post-adjustment screenshot shows the card immediately below the centered selected tile rather than near the output edge. The observed roughly 24-physical-pixel separation matches the configured 16-logical-pixel gap at the output's 1.75 scale, within screenshot scaling and border rounding.

## Interfaces and Dependencies

`NiriOverviewController.qml` must expose at least:

    property bool socketEnabled: true
    property bool overviewOpen: false
    property var windowsById: ({})
    property var focusedWindowId: null
    property var activeWindowByWorkspace: ({})
    property var outputByWorkspace: ({})
    property var focusedWorkspaceId: null
    property var availableScreens: Quickshell.screens
    readonly property var focusedWindow: ...
    readonly property string title: ...
    readonly property string appId: ...
    readonly property string iconSource: ...
    readonly property var targetScreen: ...
    function handleLine(line: string): void
    function handleEvent(event: var): void
    function resetState(): void

`WindowIdentityCard.qml` must accept `title`, `iconSource`, `iconSize`, padding, spacing, and title-width-cap properties. `OverviewOverlaySurface.qml` must require a `NiriOverviewController` and use namespace `quickshell-overview-window-osd`.

Dependencies remain limited to installed QtQuick, Quickshell, `Quickshell.Io`, `Quickshell.Wayland`, `Quickshell.Widgets`, and existing local theme/icon modules.

Revision note, 2026-07-29: Initial integrated plan created after rejecting a standalone second Quickshell configuration and validating the live Niri event stream.

Revision note, 2026-07-29: Implementation completed through automated, natural-reload, and layer-lifecycle acceptance. The plan now records the required workspace-active-window semantics, atomic icon fallback chain, exact test counts, observed surface evidence, and remaining direct manual checks.

Revision note, 2026-07-29: Direct visual feedback moved the card from the output edge to 16 logical pixels below Niri's centered 0.5-zoom focused-workspace rectangle; the plan records the tiled-window geometry limitation that shaped this placement.

Revision note, 2026-07-29: A second screenshot showed the fixed offset overlapping the next workspace, so placement now mirrors Niri's inter-workspace gap calculation and centers the card within it.

Revision note, 2026-07-29: The shared card now exposes dimension overrides, allowing a roughly 40-pixel-high Overview variant while preserving the transient OSD's established size.

Revision note, 2026-07-29: Overview-card mapping now uses a short fade-and-scale entry animation; exit remains immediate to preserve Overview-only visibility.

Revision note, 2026-07-29: Entry scaling was replaced by a 12-logical-pixel upward slide from below while preserving the short fade and immediate exit.

Revision note, 2026-07-29: Socket errors now destroy the failed Quickshell socket generation and retry with capped exponential backoff; a real local-socket integration behavior proves repeated refusal, recovery, state replication, disconnect cleanup, and reconnection.

Revision note, 2026-07-30: The Overview presentation now uses the quieter 32-pixel-high shared caption, a 300-pixel title cap, and four pixels of entry travel while preserving its exact gap-centered geometry and immediate exit.
