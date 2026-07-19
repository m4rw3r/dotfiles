# Reduce popup and overlay surface cost with measured consolidation

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This document must be maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`.

## Purpose / Big Picture

After this change, control-center popups use native windows sized only to their content instead of full-screen transparent popup buffers. The volume HUD maps its layer-shell surface only while appearing, visible, or completing its exit animation; it leaves no idle layer surface. The two full-screen control-center layer surfaces are consolidated only if Niri proves that doing so removes one surface and the complete focus, popup, scrim, tray, and dismissal behavior matrix passes.

The user should see no loss of behavior. Popups remain aligned over their current spacers and tiles, clicking outside dismisses the popup before the control center, Escape retains the same two-stage behavior, dynamic Wi-Fi and notification content can resize, the volume HUD completes its fade and slide before unmapping, and control-center animations and focus remain intact.

## Progress

- [x] (2026-07-14 18:46Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, and `.config/opencode/skills/execplans/SKILL.md`.
- [x] (2026-07-14 18:46Z) Read the shell windows, `FocusPopup`, all seven current popup call sites, popup content components, volume controller and HUD, control-center composition, theme timings, README, memory notes, and relevant Quickshell 0.3 documentation and source.
- [x] (2026-07-14 18:46Z) Confirmed Quickshell 0.3 popup anchoring, native outside-click dismissal, resize repositioning, and hidden-popup backing-window behavior from the matching source revision.
- [x] (2026-07-14 18:46Z) Recorded read-only process, DRM, Niri layer-surface, QML lint, and test research baselines without modifying implementation files or restarting Quickshell.
- [x] (2026-07-14 18:46Z) Resolved a content-sized `FocusPopup` design, an animation-aware volume mapping predicate, and a go/no-go gate for control-center consolidation.
- [x] (2026-07-19 07:58Z) Recorded the execution-time 14-pass test baseline, closed and open process/DRM snapshots, persistent idle/active volume layer evidence, control-center layer evidence, and the existing full-screen popup geometry baseline.
- [x] (2026-07-19 08:07Z) Converted `FocusPopup` and all seven callers to content-sized item anchoring; clean lint, live geometry, seven-section Escape behavior, and popup-first outside-click behavior passed.
- [x] (2026-07-19 08:14Z) Added volume presentation-lifecycle tests; the standalone runner records two explicit static-plugin skips, while the equivalent widened-duration lifecycle and reactivation assertions passed in the resident Quickshell process.
- [x] (2026-07-19 08:14Z) Bound the volume `PanelWindow` to animation-aware presentation visibility; live IPC and attributed Niri evidence prove the complete animation maps one surface and idle maps none.
- [x] (2026-07-19 08:18Z) Classified `ControlCenterHost.qml` as the sole baseline owner, added stable namespaces, and measured the exact required two-surface open delta, so consolidation may proceed.
- [x] (2026-07-19 08:21Z) Applied and measured the reversible consolidation candidate, then rejected it because median VRAM rose 14336 KiB above baseline, exceeding the 5 MiB gate; the candidate-only reverse patch dry-run passed.
- [x] (2026-07-19 08:41Z) Completed the mandatory popup and volume interaction checks plus final process, DRM, namespace, lint, test, diff, and journal evidence; the candidate-only behavior matrix became inapplicable after its resource-gate rejection.
- [x] (2026-07-19 08:41Z) Completed `Outcomes & Retrospective` and appended the final revision note.

## Surprises & Discoveries

- Observation: each current `FocusPopup` is a full-parent-size `PopupWindow`, and its actual content is manually offset inside that window.
  Evidence: `.config/quickshell/ui/controls/FocusPopup.qml:28-29` binds popup size to `parentWindow.width` and `parentWindow.height`; lines 75-108 create a full-window item and mouse area, while `popupContent` is positioned at `popupX` and `popupY`.

- Observation: the current custom `parentWindow` property shadows a deprecated property on `PopupWindow`.
  Evidence: `qmllint` reports `.config/quickshell/ui/controls/FocusPopup.qml:14:16: Property "parentWindow" already exists in base type "ProxyPopupWindow"`.

- Observation: Quickshell's native popup already supplies the required outside-click behavior.
  Evidence: `.config/quickshell/ui/controls/FocusPopup.qml:26` sets `grabFocus: true`. Quickshell 0.3 documents that a grabbed `PopupWindow` changes `visible` to false when the user clicks outside or the popup is otherwise closed.

- Observation: hidden Quickshell popups do not retain native backing windows, so content sizing primarily reduces active buffer area rather than idle native-surface count.
  Evidence: the matching Quickshell 0.3 `ProxyPopupWindow::deleteOnInvisible()` returns true. The seven QML popup object trees remain allocated, but an invisible popup's native window is deleted.

- Observation: item anchoring directly supports the desired placement.
  Evidence: Quickshell 0.3 `PopupAnchor.item` maps a user anchor rectangle from an item's coordinates into its containing Quickshell window immediately before showing. Top-left anchor edges with bottom-right gravity place the popup's top-left at the anchor rectangle's top-left.

- Observation: popup width, height, and anchor-rectangle changes trigger repositioning.
  Evidence: Quickshell 0.3 connects backing-window width and height changes plus `PopupAnchor.windowRectChanged` to `ProxyPopupWindow::reposition()`. Wayland uses `xdg_popup_reposition` when supported.

- Observation: current popup bodies can change height while open.
  Evidence: `.config/quickshell/controlcenter/WifiPopover.qml:145-224` adds a password form; `.config/quickshell/controlcenter/NotificationsPopover.qml:478-509` animates group height; Wi-Fi, Bluetooth, output, and notification models can also change their implicit heights.

- Observation: `popupDismissInProgress` already exists to prevent an outside click from dismissing both a popup and the control center.
  Evidence: `.config/quickshell/ControlCenter.qml:220-225` holds the guard through one event-loop turn. `.config/quickshell/shell.qml:31-38` checks the guard before dismissing a section or closing the panel.

- Observation: the idle volume window is currently the only Quickshell layer surface in a clean closed snapshot.
  Evidence: `.config/quickshell/shell.qml:290-320` sets `volumeOverlayWindow.visible: true`. During research, `niri msg -j layers` showed one Quickshell `Overlay` surface with keyboard interactivity `None` while launcher, gallery, tray, control center, toast, and session-action surfaces were absent.

- Observation: the HUD's fade ends before its slide.
  Evidence: `.config/quickshell/VolumeOverlay.qml:26-38` uses `Theme.motionFast` for opacity and `Theme.motionBase` for horizontal offset. `.config/quickshell/theme/Theme.qml:146-147` defines those as 120 ms and 170 ms. Unmapping when opacity reaches zero would cut off the final 50 ms of slide state.

- Observation: the control center currently maps two full-screen layer surfaces when open.
  Evidence: `.config/quickshell/shell.qml:324-353` defines a Top-layer backdrop window, and `.config/quickshell/shell.qml:356-422` defines an Overlay-layer content window. The content window already has a full-screen mask and outside-click `MouseArea`.

- Observation: the backdrop window contributes only scrim rendering and duplicate outside-click handling.
  Evidence: its sole visual child is `UiScrim` at `.config/quickshell/shell.qml:344-351`. The Overlay window separately handles outside click at `.config/quickshell/shell.qml:381-384`.

- Observation: process and DRM measurements can double count if DRM file descriptors are summed naively.
  Evidence: research found descriptors 23, 24, and 25 all reporting the same `drm-client-id: 8` and identical memory. The kernel DRM fdinfo specification requires grouping by client ID and device.

- Observation: another checked-in ExecPlan may move control-center window ownership out of `shell.qml` before this plan is implemented.
  Evidence: `.config/quickshell/execplans/ep-002-demand-load-control-center.md` prescribes `.config/quickshell/ControlCenterHost.qml` as the demand-loaded owner of both control-center windows. Consolidation must inspect the execution-time tree and edit whichever of `.config/quickshell/shell.qml` or `.config/quickshell/ControlCenterHost.qml` actually owns the topology.

- Observation: the demand-loaded host migration is complete in the execution-time tree, and the closed host graph unloads before measurement.
  Evidence: `.config/quickshell/shell.qml:359-376` owns one active `LazyLoader` containing `ControlCenterHost`; `.config/quickshell/ControlCenterHost.qml:77-182` is the sole owner of both control-center windows; `qs ipc call ui controlCenterLoaded` returned `false` after closing and waiting two seconds.

- Observation: the execution-time standalone test suite is already above the researched baseline and retains known static-plugin skips.
  Evidence: before this plan's source edits, `QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .` reported `14 passed, 0 failed, 3 skipped`; all three skips belong to `TrackedProcess` and report the unavailable statically packaged Quickshell plugin.

- Observation: `qmllint` has incomplete qmltype metadata for the three `PopupAnchor` enum properties even though Quickshell exposes them at runtime.
  Evidence: the first post-migration lint warned `No type found for property` on `anchor.edges`, `anchor.gravity`, and `anchor.adjustment`; a narrow `missing-type` suppression around exactly those assignments makes the full Milestone 1 lint clean, and all seven live popups rendered with the requested placement.

- Observation: `VolumeOverlay.qml` transitively imports the statically embedded Quickshell plugin through `Theme.qml`, so plain `qmltestrunner` cannot instantiate the production component on this package.
  Evidence: both volume test functions explicitly skip with `Theme.qml:4:1: module "Quickshell" plugin "quickshell-coreplugin" not found`. The suite reports 16 passes, zero failures, and five skips; a temporary `volumeTest` IPC harness in the already-running process passed the same widened-duration assertions and was removed afterward.

- Observation: the EP-002 demand-loaded host adds the removed backdrop window to its unload-readiness predicate.
  Evidence: `.config/quickshell/ControlCenterHost.qml:20-26` requires both `!controlCenterWindow.visible` and `!controlCenterBackdropWindow.visible`. A one-window candidate must remove the backdrop term with the backdrop object or it retains an invalid identifier.

## Decision Log

- Decision: rewrite `.config/quickshell/ui/controls/FocusPopup.qml` around `anchor.item` and remove its full-screen internal click catcher.
  Rationale: item anchoring is the canonical Quickshell 0.3 mechanism, supplies the same top-left placement with offsets, and lets the native window dimensions equal popup content dimensions.
  Date/Author: 2026-07-14 / OpenCode

- Decision: remove the custom `parentWindow` property rather than renaming it.
  Rationale: `anchor.item` discovers the containing Quickshell window, eliminating the shadowed deprecated property and all seven redundant caller assignments.
  Date/Author: 2026-07-14 / OpenCode

- Decision: suppress only `qmllint`'s `missing-type` diagnostic around `PopupAnchor.edges`, `PopupAnchor.gravity`, and `PopupAnchor.adjustment`.
  Rationale: the installed Quickshell 0.3 qmltypes omit those property types, while runtime behavior and the matching API support the assignments. Keeping the suppression local preserves lint coverage for the rest of `FocusPopup`.
  Date/Author: 2026-07-19 / OpenCode

- Decision: retain `grabFocus: true` and the existing `onVisibleChanged` to `dismissed` signal path.
  Rationale: native popup dismissal is required for a content-sized surface. The existing control-center guard prevents the same click from also closing the parent panel.
  Date/Author: 2026-07-14 / OpenCode

- Decision: use explicit `Edges.Top | Edges.Left`, `Edges.Bottom | Edges.Right`, and `PopupAdjustment.Slide`.
  Rationale: this reproduces the current interpretation of `popupX` and `popupY` as the desired popup top-left. Sliding keeps the complete content size and prevents a popup near an edge from being placed off-screen.
  Date/Author: 2026-07-14 / OpenCode

- Decision: do not add popup loaders in this plan.
  Rationale: hidden popups already release their native windows. Loading popup bodies separately would complicate implicit-height spacers, Wi-Fi password focus, and animated notification groups; that is a QML-memory optimization with a different risk profile.
  Date/Author: 2026-07-14 / OpenCode

- Decision: expose `VolumeOverlay.presentationVisible` and bind the `PanelWindow` to it.
  Rationale: the controller's `active` state begins the exit animation but becomes false before the animation finishes. The view is the correct owner of animation completion.
  Date/Author: 2026-07-14 / OpenCode

- Decision: define volume presentation visibility from active state and actual animated property positions, not a separate guessed timer.
  Rationale: `active || opacity > epsilon || offsetX is not at hiddenOffsetX` remains true through the longest real animation, follows future duration changes automatically, and reverses correctly if another flash occurs during exit.
  Date/Author: 2026-07-14 / OpenCode

- Decision: expose injectable `fadeDurationMs` and `slideDurationMs` properties on `VolumeOverlay`, with production defaults `Theme.motionFast` and `Theme.motionBase`.
  Rationale: production behavior remains 120 ms and 170 ms, while tests can create a wide timing gap that does not depend on scheduling inside the narrow 50 ms difference between the defaults.
  Date/Author: 2026-07-14 / OpenCode

- Decision: retain the two production-component tests with explicit dynamic-load skips and require an equivalent temporary in-process harness on this statically linked package.
  Rationale: extracting or duplicating the animation predicate solely to make plain `qmltestrunner` pass would test a surrogate rather than `VolumeOverlay`. The resident process contains the actual statically registered plugin and exercises the production component; removing the temporary harness leaves no diagnostic-only runtime code.
  Date/Author: 2026-07-19 / OpenCode

- Decision: leave the volume controller and PipeWire tracking resident.
  Rationale: only the small visual layer surface is idle waste. Volume changes and `volume.flash()` IPC must remain observable while no window is mapped.
  Date/Author: 2026-07-14 / OpenCode

- Decision: make control-center consolidation a gated third milestone that is independently rejectable.
  Rationale: popup sizing and volume unmapping are independent improvements. Consolidation is retained only if Niri shows the open control center uses one fewer layer surface and all interaction checks pass. Rejecting it must not revert or block the first two milestones.
  Date/Author: 2026-07-14 / OpenCode

- Decision: consolidation, if accepted, moves `UiScrim` into `controlCenterWindow` before its existing outside-click `MouseArea`.
  Rationale: the Overlay window is already full-screen, fully masked, focusable, and the parent of all popups. It can render the scrim below companion tray and panel content without changing input ownership. The candidate scrim has stable ID `consolidatedControlCenterScrim` so reruns can distinguish a completed candidate from baseline or partial edits.
  Date/Author: 2026-07-14 / OpenCode

- Decision: include removal of `&& !controlCenterBackdropWindow.visible` in the candidate-only patch when `ControlCenterHost.qml` is the owner.
  Rationale: the term exists only because EP-002 retained two windows. The remaining `!controlCenterWindow.visible` term fully represents one-window presentation readiness, and reversing the candidate patch restores the two-window predicate exactly.
  Date/Author: 2026-07-19 / OpenCode

- Decision: reject and reverse the one-window control-center candidate before the behavior matrix.
  Rationale: the candidate's exact one-surface reduction passed, and median PSS, Private_Dirty, and GTT decreased, but median VRAM rose from 17236 KiB to 31572 KiB. The 14336 KiB increase exceeds the plan's explicit 5 MiB no-go threshold, so functional testing cannot make the candidate retainable.
  Date/Author: 2026-07-19 / OpenCode

- Decision: preserve the detected owner's existing open-state binding and outside-click callback during consolidation.
  Rationale: permanent ownership in `shell.qml` uses `root.shadeOpen` and `root.dismissControlCenterBackdrop()`, while demand-loaded ownership in `ControlCenterHost.qml` uses `panelOpen` and `dismissBackdrop()` or an equivalent existing host callback. Normalizing either owner to the other's names would break its lifecycle contract.
  Date/Author: 2026-07-14 / OpenCode

- Decision: assign stable layer-shell namespaces `quickshell-volume`, `quickshell-control-center-backdrop`, and `quickshell-control-center` before attributed measurements.
  Rationale: Niri otherwise reports unrelated Quickshell surfaces under the same namespace. Stable namespaces allow exact volume and control-center counts even if toasts, tray, launcher, or session-action windows are mapped.
  Date/Author: 2026-07-14 / OpenCode

- Decision: classify the control-center source topology as baseline, candidate, or mixed before every consolidation measurement or edit.
  Rationale: implementation can be interrupted, naturally restarted, or reordered with the demand-loaded control-center plan. A candidate must resume validation rather than be applied twice, and a mixed state must be recovered before measurements can be trusted.
  Date/Author: 2026-07-14 / OpenCode

- Decision: a deterministic one-surface reduction is sufficient measurable benefit; PSS and DRM changes are supporting evidence and must not regress materially.
  Rationale: compositor surface count is exact. Process and GPU allocators may cache buffers, making immediate memory release noisy even when the native topology is improved.
  Date/Author: 2026-07-14 / OpenCode

- Decision: do not restart Quickshell.
  Rationale: `.config/quickshell/AGENTS.md` forbids it. Use live reload for behavior and wait for the next natural start for clean process comparisons.
  Date/Author: 2026-07-14 / OpenCode

## Outcomes & Retrospective

The two mandatory optimizations are complete. All seven control-center popups now use content-sized native windows anchored directly to their existing spacer or tile. Live screenshots covered power, outputs, Wi-Fi, Bluetooth, profile, lighting, and notifications; every popup retained the panel on first Escape, and power additionally passed popup-first outside click followed by panel dismissal. The full-screen popup click catcher and custom shadowing `parentWindow` property are gone, and final lint is clean.

The volume controller remains resident, but its layer-shell window now follows `VolumeOverlay.presentationVisible`. Production defaults remain the theme's 120 ms fade and 170 ms slide. Attributed Niri evidence shows no `quickshell-volume` surface while idle, exactly one Overlay/None surface 200 ms after a flash, and none after exit. Reflashing during exit remained mapped and reversed cleanly. The widened 40/400 ms in-process gate proved presentation survives the completed fade until the slide endpoint and survives reactivation. Plain `qmltestrunner` cannot instantiate the production component because this Gentoo package statically embeds Quickshell's plugin; the committed tests report explicit skips rather than false passes.

Control-center consolidation was evaluated and correctly rejected. Baseline opening mapped one Overlay content surface and one Top backdrop surface. The candidate mapped only the Overlay surface, but median VRAM rose 14336 KiB, above the explicit 5 MiB no-go threshold. The candidate-only reverse patch dry-run passed, reversal restored `ControlCenterHost.qml` byte-for-byte to its pre-candidate SHA-256, and final measurement again showed the two namespaced baseline surfaces. Stable namespaces remain because they improve attribution without changing topology.

Final accepted closed-idle state reports `ui.controlCenterLoaded() == false`, `volume.surfaceMapped == false`, and no volume or control-center namespaced layers. No Quickshell restart occurred. Final lint and `git diff --check` pass, the suite reports 16 passes, zero failures, and five documented static-plugin skips, and the journal has no warnings. Live data did not provide a password-required Wi-Fi connection or expandable notification group, so those two dynamic-resize paths remain residual manual coverage; Quickshell's source-confirmed resize-reposition path and asynchronous Wi-Fi list growth were exercised.

## Context and Orientation

The repository work tree is the user's home directory, and this plan concerns `.config/quickshell`. QML, the Qt Modeling Language, declares the objects, properties, bindings, signals, and functions in this configuration. A QObject is Qt's owned runtime object; a QML `PopupWindow` object can remain allocated while its native backing window is absent. IPC means inter-process communication; `qs ipc` calls a resident QML `IpcHandler`. Quickshell creates Qt Quick windows that become Wayland surfaces under Niri, the running Wayland compositor.

A native surface is a compositor-visible Wayland surface. A GPU buffer is memory containing pixels rendered for a native surface. A transparent full-screen window can still require full-screen buffers even when only a small child is opaque. A popup is an `xdg_popup` child of another window. Layer-shell is the Wayland protocol used by desktop-shell windows to select a stacking layer, keyboard behavior, and namespace. A layer surface is a layer-shell window assigned to Niri's Background, Bottom, Top, or Overlay layer. A namespace is a stable compositor-visible string used here to attribute a Niri layer row to a specific window purpose.

PipeWire is the session audio graph used by `VolumeOverlayController`; a ready default sink means `trackedReady` is true and the volume HUD has valid audio state. An injectable duration is a QML property whose production default is a theme token but which a test instance may override. A topology is the set and nesting of control-center windows and scrims in source. Baseline topology means separate backdrop and content windows. Candidate topology means one content window containing `consolidatedControlCenterScrim`. Mixed topology means both markers, neither marker, split ownership, or duplicate owners; it is unsafe for measurement. A candidate-only reverse patch is a unified diff captured after only the consolidation edit, so reversing it cannot undo accepted popup, volume, or demand-loading changes.

`.config/quickshell/ui/controls/FocusPopup.qml` is shared by seven control-center popups. The call sites are `.config/quickshell/ControlCenter.qml:1324-1517`: power, outputs, Wi-Fi, Bluetooth, profile, lighting, and notifications. Every call currently passes `popupParentWindow`, an anchor item, dimensions, and a dismissal handler.

The anchor items are deliberate spacers or tiles. `powerPopoverSpacer` is at `.config/quickshell/ControlCenter.qml:1036-1041`, `outputsPopoverSpacer` at lines 1136-1141, `quickTileSection` at lines 1207-1246, `profileTile` at lines 1260-1268, `lightingTile` at lines 1270-1281, and `notificationSection` at lines 1295-1308. Profile and lighting additionally calculate vertical offsets from popup height.

The panel-local `UiScrim` at `.config/quickshell/ControlCenter.qml:1311-1321` dims and catches clicks inside the panel while a popup is open. Shell-level outside clicks are handled by the full-screen control-center window and the `popupDismissInProgress` guard.

`.config/quickshell/VolumeOverlayController.qml` tracks the default PipeWire audio sink permanently. It sets `active = true` on a relevant volume change or `flash()`, then resets it after 1100 ms. `.config/quickshell/VolumeOverlay.qml` animates `opacity` for 120 ms and `offsetX` for 170 ms. `.config/quickshell/shell.qml:290-320` currently keeps the hosting `PanelWindow` visible permanently.

The control center uses two windows. `controlCenterBackdropWindow` is a full-screen Top-layer scrim. `controlCenterWindow` is a full-screen Overlay-layer input and content host with `WlrKeyboardFocus.OnDemand`. Because Overlay is above Top, the content, companion tray, and popups appear above the scrim.

DRM means Direct Rendering Manager, the Linux kernel graphics interface. AMDGPU reports resident VRAM and GTT memory in `/proc/<pid>/fdinfo`. GTT is GPU-accessible system memory. PSS means proportional set size and is a better process comparison than RSS when Qt libraries are shared.

## Plan of Work

### Milestone 1: Make every FocusPopup content-sized and item-anchored

Edit `.config/quickshell/ui/controls/FocusPopup.qml`. Keep its root type `PopupWindow`, default content alias, `open`, `section`, `anchorItem`, anchor offsets, anchor rectangle dimensions, popup dimensions, and `dismissed(section)` signal.

Remove `parentWindow`, `popupX`, `popupY`, `syncPosition()`, the parent-sized `implicitWidth` and `implicitHeight`, the full-screen outer `Item`, the full-screen outside-click `MouseArea`, and the manually positioned `popupContent`.

Set:

    implicitWidth: popupWidth
    implicitHeight: popupHeight
    grabFocus: true
    color: "transparent"

Use the native anchor:

    anchor.item: root.anchorItem
    anchor.rect.x: Math.round(root.anchorOffsetX)
    anchor.rect.y: Math.round(root.anchorOffsetY)
    anchor.rect.width: Math.max(1, Math.round(root.anchorRectWidth))
    anchor.rect.height: Math.max(1, Math.round(root.anchorRectHeight))
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.adjustment: PopupAdjustment.Slide

Make `contentHost` fill the popup window and retain `focus: true` plus `Keys.onEscapePressed`. Its implicit size still derives from `childrenRect`.

`syncVisible()` should show the popup only when `open` is true and `anchorItem` is non-null. When becoming visible, defer focus with an explicit closure and guard it again:

    Qt.callLater(function () {
        if (root.visible && root.open)
            contentHost.forceActiveFocus();
    });

The guard prevents a deferred callback from reclaiming focus after an outside click or section close. A Wi-Fi password field can subsequently claim focus during its own visibility handling. When native outside-click dismissal makes the popup invisible while `open` is still true, emit `dismissed(section)` exactly as the current implementation does.

In `.config/quickshell/ControlCenter.qml`, remove `property var popupParentWindow` at line 43 and remove `parentWindow: root.popupParentWindow` from all seven `FocusPopup` instances. Keep every existing `anchorItem`, offset, dimension, and dismissal handler.

Search `.config/quickshell/shell.qml` and `.config/quickshell/ControlCenterHost.qml` for the `ControlCenter` instance. Remove `popupParentWindow: controlCenterWindow` from whichever file owns that instance at execution time. If both files contain active host definitions, classify the control-center topology as mixed and resolve ownership according to `.config/quickshell/execplans/ep-002-demand-load-control-center.md` before continuing.

From `/home/m4rw3r/.config/quickshell`, run:

    lint_inputs=(
        shell.qml
        ControlCenter.qml
        ui/controls/FocusPopup.qml
        controlcenter/PowerPopover.qml
        controlcenter/OutputsPopover.qml
        controlcenter/WifiPopover.qml
        controlcenter/BluetoothPopover.qml
        controlcenter/NotificationsPopover.qml
    )
    if [[ -f ControlCenterHost.qml ]]; then
        lint_inputs+=(ControlCenterHost.qml)
    fi
    qmllint "${lint_inputs[@]}"

The previous `parentWindow` property-override warning must disappear. Every post-edit lint in this plan must include `ControlCenterHost.qml` when that file exists, even when `shell.qml` remains the active topology owner, so a staged or demand-loaded host cannot retain stale bindings unnoticed.

Manually verify every popup. Power and outputs must replace their spacer areas. Wi-Fi and Bluetooth must align with `quickTileSection`. Profile and lighting must remain vertically centered over their tile. Notifications must align over the footer area. Wi-Fi password appearance and notification group animation must resize the native popup without detaching it from the intended anchor.

The milestone is accepted only when lint passes, a first outside click dismisses the popup but leaves the control center open, a second outside click closes the control center, Escape behaves the same way, and clicks inside popup content never dismiss it accidentally.

### Milestone 2: Unmap the volume surface only after its exit animation

Edit `.config/quickshell/VolumeOverlay.qml`. Keep the existing opacity and offset behaviors, but make their durations injectable. Add:

    property int fadeDurationMs: Theme.motionFast
    property int slideDurationMs: Theme.motionBase
    readonly property real hiddenOffsetX: hud.implicitWidth * 0.7
    readonly property bool presentationVisible: active
        || opacity > 0.001
        || Math.abs(offsetX - hiddenOffsetX) > 0.01

Bind:

    offsetX: active ? 0 : hiddenOffsetX
    visible: presentationVisible

Bind the opacity `NumberAnimation.duration` to `root.fadeDurationMs` and the offset `NumberAnimation.duration` to `root.slideDurationMs`. Do not override either property in the production `VolumeOverlay` instance, so production defaults remain `Theme.motionFast` and `Theme.motionBase`, currently 120 ms and 170 ms.

This predicate maps immediately because `active` becomes true before the entrance animation. On exit, opacity remains nonzero for up to 120 ms and offset remains away from its final hidden position for up to 170 ms. The predicate becomes false only after both have reached their endpoints. If `active` becomes true during exit, it immediately remains mapped and both existing `Behavior` animations reverse from their current values.

Edit `.config/quickshell/shell.qml:290-320` so:

    visible: volumeHud.presentationVisible
    WlrLayershell.namespace: "quickshell-volume"

Do not lazy-load or destroy `VolumeOverlayController`; it must continue tracking PipeWire and servicing IPC.

Add a read-only property to the existing `IpcHandler { target: "volume" }`:

    readonly property bool surfaceMapped: volumeOverlayWindow.visible
    readonly property bool ready: volumeOverlayController.trackedReady

Add `.config/quickshell/tests/tst_volume_overlay.qml`. Import `QtQuick`, `QtTest`, `..` as the shell module, and `../theme` as a named theme module. Instantiate `VolumeOverlay` from a `Component`.

The test must cover two functions. The first verifies production defaults by comparing `fadeDurationMs` with `Theme.motionFast` and `slideDurationMs` with `Theme.motionBase`. It then creates or configures a lifecycle test instance with a deliberately wide gap such as `fadeDurationMs: 40` and `slideDurationMs: 300`, activates it, waits for entrance completion, deactivates it, waits at least 120 ms, verifies `presentationVisible` is still true after fade but comfortably before slide completion, and finally uses `tryCompare` with at least a 600 ms timeout to verify it becomes false. The second function uses the same widened durations, reactivates during exit, and verifies presentation remains visible, opacity returns to one, offset returns to zero, and a later complete exit becomes invisible. Do not make test correctness depend on sampling the production durations' narrow 50 ms gap.

From `/home/m4rw3r/.config/quickshell`, run:

    lint_inputs=(shell.qml VolumeOverlay.qml VolumeOverlayController.qml tests/tst_volume_overlay.qml)
    if [[ -f ControlCenterHost.qml ]]; then
        lint_inputs+=(ControlCenterHost.qml)
    fi
    qmllint "${lint_inputs[@]}"
    QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .

Record the test-suite entry baseline before adding this file. It is 12 in the researched tree but was 14 passes and three skips at execution time. On this Gentoo package, dynamically load `VolumeOverlay.qml` in the test so both functions explicitly skip when the statically embedded Quickshell plugin is unavailable to plain `qmltestrunner`; initialization and cleanup add two passes. Require zero failures and run the same assertions through a temporary in-process IPC harness. On a package exposing a loadable plugin, both test functions must run normally and contribute four passes including initialization and cleanup.

Exercise the live surface only after establishing safe preconditions. Close user-controlled overlays and wait for earlier volume animation:

    qs ipc call launcher close
    qs ipc call ui hideControlCenter
    qs ipc call gallery close
    qs ipc call tray close
    sleep 2
    qs ipc prop get volume ready
    qs ipc prop get volume surfaceMapped

Proceed only when `volume.ready` is `true`, meaning PipeWire and its default audio sink are ready, and `volume.surfaceMapped` is `false`, proving the HUD is idle. If no default sink exists, PipeWire is unavailable, session policy blocks the overlay, or the surface is already mapped and does not become idle after another two-second wait, record a safe environmental skip for the live flash portion. Unit tests, lint, and namespace inspection remain mandatory, and the skip is not a functional failure.

When both preconditions pass, run:

    qs ipc call volume flash
    sleep 0.2
    qs ipc prop get volume surfaceMapped
    niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-volume")]'
    sleep 2
    qs ipc prop get volume surfaceMapped
    niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-volume")]'

At approximately 200 ms, `surfaceMapped` must be `true` and exactly one `quickshell-volume` Overlay surface must be present. This sample is after the 170 ms entrance animation but still about 900 ms before the controller's 1100 ms active display interval ends, avoiding an assertion during animation startup. At two seconds it must be `false`, and that namespace must have zero surfaces.

Observe the HUD while flashing normally and while flashing again during exit. It must not pop, truncate the slide, or remain mapped indefinitely. The milestone is independently accepted when its tests, surface lifecycle, and animation checks pass, regardless of whether Milestone 3 is attempted or retained.

### Milestone 3: Measure and conditionally consolidate control-center windows

This milestone is an independently rejectable optimization. Complete its evaluation only after Milestones 1 and 2 pass. Rejecting or reverting this milestone must leave those accepted milestones intact and does not make the plan incomplete.

First locate the execution-time topology owner. Inspect both possible files:

    grep -n -E 'id: (controlCenterBackdropWindow|controlCenterWindow|consolidatedControlCenterScrim)' shell.qml ControlCenterHost.qml 2>/dev/null
    grep -n -E 'ControlCenterHost|sourceComponent|LazyLoader|Loader' shell.qml ControlCenterHost.qml 2>/dev/null

The owner is `.config/quickshell/ControlCenterHost.qml` if the demand-loaded host plan has moved the active windows there; otherwise it is `.config/quickshell/shell.qml`. Apply all namespace, measurement, candidate, and reverse-patch instructions to that owner. Do not use stale line numbers. If active window definitions exist in both files, the topology is mixed and must be resolved before measurement.

Classify source topology before every measurement or edit:

    Baseline: exactly one controlCenterBackdropWindow and one controlCenterWindow in the active owner, with no consolidatedControlCenterScrim.
    Candidate: exactly one controlCenterWindow and one consolidatedControlCenterScrim in the active owner, with no controlCenterBackdropWindow.
    Mixed: both backdrop and candidate scrim, neither marker, duplicate markers, split ownership, or active definitions in both files.

If topology is mixed, perform no measurement and no new candidate edit. If both baseline and candidate markers exist, use the recorded candidate-only reverse patch to return to baseline. If that patch is unavailable, use the exact pre-candidate backdrop block and original top-level insertion anchor as described below; if either is unavailable, stop without editing. If neither marker exists or ownership is split, stop and inspect the living record from `.config/quickshell/execplans/ep-002-demand-load-control-center.md`, the current diff, and this plan's `Artifacts and Notes`; do not guess which block to synthesize. Record the recovery in `Decision Log`, then reclassify.

Once topology is baseline or candidate, ensure the active windows have stable namespaces. In baseline topology, assign `WlrLayershell.namespace: "quickshell-control-center-backdrop"` to the backdrop window and `WlrLayershell.namespace: "quickshell-control-center"` to the content window. In candidate topology, verify the remaining content window has `WlrLayershell.namespace: "quickshell-control-center"`; do not recreate a backdrop merely to namespace it. These namespace assignments are retained whether consolidation is accepted or rejected. After the namespace edit, lint `shell.qml` and, whenever present, `ControlCenterHost.qml`; allow live reload and reclassify before measurement:

    lint_inputs=(shell.qml)
    if [[ -f ControlCenterHost.qml ]]; then
        lint_inputs+=(ControlCenterHost.qml)
    fi
    qmllint "${lint_inputs[@]}"

If topology is already candidate on a rerun, do not reapply consolidation and do not attempt to recreate a new baseline by restarting. Confirm that `Artifacts and Notes` contains the pre-candidate two-surface measurement, exact pre-candidate backdrop block and original top-level insertion anchor, and exact candidate-only reverse patch, then resume candidate lint, namespace measurement, process and DRM comparison, and the behavior matrix. If the unified patch text is missing but the exact block and anchor are present, reconstruct only the candidate reverse by removing the explicit `consolidatedControlCenterScrim` block and reinserting the recorded backdrop block at its recorded top-level anchor. Dry-run that patch, return to baseline, and record the reconstructed patch before continuing. If the exact block or anchor is also missing, stop without editing because recovery would require guessing.

If topology is baseline, close launcher, gallery, tray, and control center, then wait for animations. Capture attributed closed state, open the control center, and capture attributed open state:

    qs ipc call launcher close
    qs ipc call ui hideControlCenter
    qs ipc call gallery close
    qs ipc call tray close
    sleep 2
    niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-control-center" or .namespace == "quickshell-control-center-backdrop")]'
    qs ipc call ui showControlCenter
    sleep 0.25
    niri msg -j layers | jq '[.[] | select(.namespace == "quickshell-control-center" or .namespace == "quickshell-control-center-backdrop")]'

Baseline opening must add exactly one Top `quickshell-control-center-backdrop` surface with keyboard interactivity `None` and one Overlay `quickshell-control-center` surface with keyboard interactivity `OnDemand`. If that exact delta is not observable, do not edit topology. Record a no-go decision and reject consolidation independently.

Before a baseline-to-candidate source edit, paste the exact current `controlCenterBackdropWindow` block, including its surrounding comments or lint directives, into the recovery artifact placeholder in `Artifacts and Notes`. Also record its original top-level insertion anchor, including the declaration or unique lines that immediately follow it. The candidate scrim insertion point remains explicitly before the content window's existing full-screen `MouseArea`. This baseline recovery artifact must exist before source changes.

Then preserve an exact candidate-only recovery path. Set `owner` to the detected owner path, copy its accepted pre-candidate contents, and record a hash:

    owner="shell.qml"
    cp -- "$owner" /tmp/opencode/quickshell-control-center-before-consolidation.qml
    sha256sum "$owner" /tmp/opencode/quickshell-control-center-before-consolidation.qml

Use `owner="ControlCenterHost.qml"` instead when that file owns the windows. Make no other source edit between this copy and candidate patch capture.

Apply the candidate in the detected owner. Remove the complete `controlCenterBackdropWindow` block. Insert this explicit reversible block as the first visual child of `controlCenterWindow`, before its existing full-screen `MouseArea`:

    UiScrim {
        id: consolidatedControlCenterScrim
        anchors.fill: parent
    }

Do not add another mouse area or rewrite its callback. Keep `controlCenterWindow` full-screen, fully masked, transparent, Overlay-layer, namespaced `quickshell-control-center`, and `WlrKeyboardFocus.OnDemand`. Keep the companion tray and `ControlCenter` after the scrim and outside-click area so declaration order places them above both.

Preserve owner-specific lifecycle lines exactly. When `shell.qml` is the owner, retain `visible: root.shadeOpen` and the existing outside-click call to `root.dismissControlCenterBackdrop()`. When `ControlCenterHost.qml` is the owner, retain its `panelOpen` visibility binding, normally `visible: root.panelOpen`, and its existing outside-click call to `root.dismissBackdrop()` or the equivalent host callback already present at execution time. Do not introduce shell-only state or helper names into the host.

Immediately capture the candidate-only unified diff before making any other source change:

    diff -u --label "$owner.before-consolidation" --label "$owner" /tmp/opencode/quickshell-control-center-before-consolidation.qml "$owner" > /tmp/opencode/quickshell-control-center-consolidation.patch

`diff` normally exits 1 because differences exist. Read the patch, verify it contains only backdrop removal and candidate scrim insertion, and paste the exact patch plus owner path and pre-candidate hash into `Artifacts and Notes` before stopping or proceeding. This living artifact survives a natural restart even if `/tmp` does not.

To reject the candidate, use the preserved patch against the same owner, first as a dry run:

    patch --dry-run -R "$owner" < /tmp/opencode/quickshell-control-center-consolidation.patch
    patch -R "$owner" < /tmp/opencode/quickshell-control-center-consolidation.patch

If `/tmp` is unavailable on a rerun, recreate the patch file exactly from the patch text recorded in `Artifacts and Notes`, then perform the same dry run. Never reverse a whole-file diff containing Milestones 1 or 2 or demand-loading changes.

Repeat the attributed closed/open layer measurements. The candidate passes the resource gate only if opening adds exactly one Overlay `quickshell-control-center` surface and zero `quickshell-control-center-backdrop` surfaces.

Run the complete behavior matrix before retaining the candidate:

1. Open and close the control center through IPC and the normal compositor binding.

2. Verify the scrim has the same color and covers the same area.

3. Verify clicking outside the panel closes it.

4. Open each of the seven popups and verify the first outside click closes only that popup.

5. Press Escape in every popup and verify the first press closes the popup and the second closes the control center.

6. Verify Wi-Fi password input, notification actions, notification group animation, power confirmation, audio output selection, profile selection, and lighting selection.

7. Open the companion tray, activate a normal tray item, and open a native tray menu.

8. Verify standalone tray behavior after the control center closes.

9. Trigger session-action and notification surfaces if safely available and verify Overlay ordering remains correct.

10. Inspect the journal for popup-parent, focus, layer-shell, or resource-loss warnings.

Retain consolidation only if the one-surface reduction and all behavior checks pass. If any check fails, reverse the preserved candidate-only patch after a successful dry run. Preserve the accepted popup, volume, namespace, and demand-loading changes.

Process PSS and DRM memory must be recorded before and after the candidate under the same open and closed workloads. They need not decrease enough to be statistically significant, but a repeatable material increase is a no-go even if surface count decreases. Define material for this controlled comparison as a median increase greater than 5 MiB in PSS, private dirty memory, VRAM, or GTT across three same-session repetitions with the same panel state.

The milestone is accepted either with a documented rejection before editing because the baseline was not measurable, with a documented candidate-only reverse because a post-edit gate failed, with resumed and completed validation of an already-candidate topology, or with a retained consolidation that passes every gate. In every outcome, record topology classification, owner path, namespace evidence, reverse artifact, and decision.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell` unless a command specifies another directory.

1. Inspect the current worktree:

       git --git-dir=/home/m4rw3r/.cfg/ --work-tree=/home/m4rw3r status --short --untracked-files=all -- .

2. Record versions and current output geometry:

       quickshell --version
       niri --version
       qmllint --version
       niri msg -j outputs

3. Record baseline process memory:

       pid="$(systemctl --user show quickshell.service -p MainPID --value)"
       systemctl --user show quickshell.service -p MainPID -p ActiveEnterTimestamp -p MemoryCurrent -p MemoryPeak -p MemorySwapCurrent -p TasksCurrent
       grep -E '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
       grep -E '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"

4. Record baseline DRM memory:

       pid="$(systemctl --user show quickshell.service -p MainPID --value)"
       amdgpu_top -p --no-pc
       for fdinfo in /proc/"$pid"/fdinfo/*; do
           if grep -q '^drm-client-id:' "$fdinfo"; then
               grep -E '^(drm-driver|drm-pdev|drm-client-id|drm-memory-|drm-engine-)' "$fdinfo"
               break
           fi
       done

   This machine currently exposes one Quickshell AMDGPU client through several duplicate file descriptors. Do not sum duplicate `drm-client-id` records.

5. Capture closed, popup-open, volume-active, volume-idle, and control-center-open surface and resource states. Record the commands and concise output in `Artifacts and Notes`.

   Before any source edit, run the full test suite and record its entry pass count:

       QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .

   The researched count is 12, but the execution-time count may be higher. Final test acceptance is relative to this count.

6. Implement the content-sized `FocusPopup` milestone and update all seven callers.

7. Run the Milestone 1 lint and manual popup behavior checks before changing volume or control-center windows.

8. Implement injectable volume durations and `VolumeOverlay.presentationVisible`, bind and namespace the window, expose `volume.surfaceMapped` and `volume.ready`, and add `.config/quickshell/tests/tst_volume_overlay.qml`.

9. Run the Milestone 2 lint, tests, IPC, layer-surface, and animation checks. Do not proceed until Milestones 1 and 2 independently pass.

10. Detect the active topology owner and classify baseline, candidate, or mixed topology before editing. Recover mixed topology first; for baseline or candidate, add or verify stable control-center namespaces, lint, reclassify, and follow the corresponding Milestone 3 branch. Apply a new candidate only from a measured baseline.

11. Before applying a consolidation candidate, inspect the existing accepted changes in both possible owners:

        git --git-dir=/home/m4rw3r/.cfg/ --work-tree=/home/m4rw3r diff -- shell.qml ControlCenterHost.qml

    Then record the exact backdrop block and original top-level anchor before editing, preserve the owner snapshot, and capture the candidate-only reverse patch exactly as Milestone 3 requires.

12. If the candidate is applied, run:

        lint_inputs=(shell.qml ControlCenter.qml TrayRail.qml ui/controls/FocusPopup.qml)
        if [[ -f ControlCenterHost.qml ]]; then
            lint_inputs+=(ControlCenterHost.qml)
        fi
        qmllint "${lint_inputs[@]}"
        QT_QPA_PLATFORM=offscreen qmltestrunner -input tests -import .

    `ControlCenterHost.qml` must be in this lint whenever it exists, regardless of which file owns the active topology.

13. Run the complete control-center behavior matrix and repeat the surface measurement. Retain the candidate only if the delta is exactly one Overlay surface and behavior is unchanged.

14. Inspect the running service without restarting:

        journalctl --user-unit=quickshell.service --since=-15min --no-pager -p warning

    Expect no new popup-anchor, failed-window, binding-loop, focus, or graphics-resource warnings.

15. Repeat process and DRM measurements three times for closed idle, popup open, volume active, volume idle, and control center open. Record medians and avoid summing duplicate DRM client records.

16. Wait for the next natural login or service start for the clean process comparison. Never call `systemctl restart`, stop the service, kill Quickshell, or launch a second Quickshell instance for measurement.

17. Update all living-document sections and append a new revision note before stopping.

## Validation and Acceptance

The first two milestones are mandatory; control-center consolidation is conditional and independently rejectable.

1. `.config/quickshell/ui/controls/FocusPopup.qml` no longer declares `parentWindow`, no longer sizes itself from the parent window, and no longer contains a full-screen outside-click mouse area.

2. Every popup's native window uses `popupWidth` by `popupHeight`, with its top-left derived from the existing anchor item and offsets.

3. Power, outputs, Wi-Fi, Bluetooth, profile, lighting, and notification popups appear in the same user-visible positions as before.

4. Dynamic Wi-Fi password content, Bluetooth device changes, output changes, and notification group animation resize without clipping, stale placement, or loss of input.

5. Clicking inside a popup does not dismiss it. Clicking outside dismisses the popup and leaves the control center open. A second outside click closes the control center.

6. Escape follows the same popup-first, panel-second order.

7. `qmllint` no longer reports the `parentWindow` override warning, and every relevant post-edit lint includes `ControlCenterHost.qml` whenever it exists.

8. `VolumeOverlay.fadeDurationMs` defaults to `Theme.motionFast` and `slideDurationMs` defaults to `Theme.motionBase`; the production instance does not override them. `qs ipc prop get volume surfaceMapped` is false when idle, true throughout entrance, display, and the complete production exit, and false afterward.

9. When `volume.ready` is true, the approximately 200 ms sample safely inside the 1100 ms active display interval shows `surfaceMapped == true` and exactly one `quickshell-volume` Overlay surface; after exit completes, both become zero or false. If PipeWire or its default sink is unavailable, the live flash check is recorded as an environmental skip rather than faked by changing audio state.

10. A second flash during exit reverses smoothly and does not briefly unmap the surface.

11. The production volume HUD defaults retain the current 120 ms fade, 170 ms slide, and `Easing.OutCubic` easing. Tests override durations only on test instances and use a widened timing gap.

12. The QML test suite reports 16 passes, zero failures, and five explicit static-plugin skips: the pre-existing three `TrackedProcess` skips plus two `VolumeOverlay` skips. The widened-duration lifecycle and reactivation assertions pass through a temporary in-process harness using the production component, and the harness is absent from the final source. On an installation with a loadable Quickshell plugin, the two volume functions run rather than skip.

13. Process PSS, private anonymous memory, private dirty memory, AMDGPU VRAM, and AMDGPU GTT observations are recorded with duplicate DRM clients excluded.

14. Before control-center measurement, source is classified as baseline or candidate in exactly one detected owner. Mixed topology is recovered first. If baseline cannot be measured, the no-go result is documented and this plan still completes successfully. If candidate is found on rerun, validation resumes without reapplying the edit.

15. If consolidation is retained, the owner contains `id: consolidatedControlCenterScrim`, no backdrop window, and opening adds exactly one `quickshell-control-center` Overlay surface and no `quickshell-control-center-backdrop` surface. The owner keeps its original lifecycle bindings: `root.shadeOpen` plus `root.dismissControlCenterBackdrop()` in `shell.qml`, or `panelOpen` plus `dismissBackdrop()` or the execution-time equivalent callback in `ControlCenterHost.qml`.

16. If consolidation is retained, scrim appearance, focus acquisition, outside clicks, popup-first dismissal, Escape, native tray menus, companion tray placement, notification actions, Wi-Fi password focus, and all control-center controls pass the behavior matrix.

17. Consolidation is rejected with the preserved candidate-only reverse patch if any functional regression occurs or if median PSS, private dirty, VRAM, or GTT rises by more than 5 MiB in the controlled three-run comparison. Reversal does not alter popup, volume, namespace, or demand-loading work.

18. No validation step restarts Quickshell.

## Idempotence and Recovery

Lint, tests, IPC reads, IPC `volume.flash()`, Niri queries, `/proc` reads, `amdgpu_top`, and journal reads are repeatable. `volume.flash()` changes only transient UI state and does not change audio volume.

The popup migration has no persisted data. Reapplying the same anchor properties is stable. Opening and closing sections repeatedly should always converge to `expandedSection === ""` and invisible popup windows.

If a popup appears detached or clipped, restore its existing `anchorItem`, `anchorOffsetX`, `anchorOffsetY`, `popupWidth`, and `popupHeight` bindings first. Do not restore the full-screen window merely to mask a caller-specific dimension bug. Use `anchor.item`, and let the current Quickshell resize-reposition path handle dynamic content.

If outside click closes both popup and panel, do not add a full-screen popup again. Inspect whether `popupDismissInProgress` is set synchronously from the popup's `dismissed` signal and remains true until `Qt.callLater`. Fix that ordering while retaining native `grabFocus`.

If the volume surface remains mapped, inspect `presentationVisible`, `opacity`, `offsetX`, and `hiddenOffsetX`. Ensure the panel binds to `volumeHud.presentationVisible`, not controller `active` and not a fixed timer. If the animation cuts off, ensure presentation visibility remains true until both animated values reach their hidden endpoints.

The consolidation candidate is intentionally reversible independently of the mandatory work and may live in `.config/quickshell/shell.qml` or `.config/quickshell/ControlCenterHost.qml`. Before applying it, capture the exact accepted owner file and then generate and record a candidate-only unified diff containing only backdrop removal and `consolidatedControlCenterScrim` insertion. On failure, reverse that patch after a dry run. Do not reset, check out, or restore the whole owner file because unrelated work may exist.

On rerun, always classify topology before acting. Baseline starts measurement, candidate resumes validation using recorded artifacts, and mixed stops all measurement until recovered. A natural restart changes runtime surfaces but not this source classification.

A failed or unmeasurable consolidation is a valid completed outcome. Record the rejected candidate and retain the popup and volume milestones.

Live reload can retain stale Qt or GPU allocations. Do not restart to clear them; wait for a natural service start.

## Artifacts and Notes

Read-only research snapshot from 2026-07-14:

    Quickshell 0.3.0 revision 59e9c47b0eb48a9e4bcf9631fa062ee939bd2e83
    Niri 26.04
    Output eDP-1 logical size: 1462 x 914
    Output scale: 1.75
    Physical framebuffer size: 2560 x 1600

    Quickshell PID: 2056
    PSS: 161499 kB
    Pss_Anon: 91320 kB
    Private_Dirty: 91324 kB
    drm-client-id: 8
    drm-memory-vram: 57816 KiB
    drm-memory-gtt: 20508 KiB

The three DRM fdinfo descriptors reported identical client ID and memory. They represent one client and must be counted once.

The clean closed Niri layer list contained:

    namespace: quickshell
    output: eDP-1
    layer: Overlay
    keyboard_interactivity: None

Inspection of `.config/quickshell/shell.qml` and the absence of other active overlays identify this as the permanently visible volume window. After Milestone 2, an equivalently clean idle list should contain no Quickshell surface.

At the current output size, a full-screen popup buffer is 4,096,000 physical pixels. One single-buffer 32-bit RGBA allocation is approximately 15.6 MiB before compositor copies, double or triple buffering, alignment, and scene-graph resources. A content-sized popup around the control center's roughly 312 logical-pixel content width requires substantially fewer pixels. Actual AMDGPU savings remain empirical because buffers can be pooled or retained.

Current lint result:

    Warning: ui/controls/FocusPopup.qml:14:16:
    Property "parentWindow" already exists in base type "ProxyPopupWindow"

This warning must be absent after Milestone 1.

Current test result:

    Researched authoring baseline: 12 passed, 0 failed, 0 skipped, 0 blacklisted

Execution-time pre-change test result from 2026-07-19:

    Totals: 14 passed, 0 failed, 3 skipped, 0 blacklisted

The three skips are the pre-existing `TrackedProcess` static-plugin packaging skips documented by EP-002. The expected execution-time result after adding the two-function volume test is 18 passes, zero failures, and the same three skips.

Execution-time pre-change surface and resource baseline from 2026-07-19, without restarting Quickshell:

    Versions: Quickshell 0.3.0 revision 59e9c47; Niri 26.04-36-g49fc6117; qmllint 6.11.1
    Service PID: 24997
    Closed and unloaded control center: ui.controlCenterLoaded() == false
    Closed layer state after transient toasts settled: one quickshell Overlay/None layer, the permanently mapped volume window
    Closed PSS: 114100 kB
    Closed Pss_Anon and Private_Dirty: 60044 kB
    Closed DRM client: amdgpu client 41, VRAM 36648 KiB, GTT 92376 KiB

    Open control center: ui.controlCenterLoaded() == true
    Open layers: quickshell Overlay/None volume, quickshell Overlay/OnDemand content, quickshell Top/None backdrop
    Open PSS: 129274 kB on the first controlled open
    Open Pss_Anon and Private_Dirty: 75188 kB
    Open DRM client: amdgpu client 41, VRAM 42792 KiB, GTT 161556 KiB

    Volume flash at 200 ms: the same quickshell Overlay/None layer remained present
    Volume idle after two seconds: the same quickshell Overlay/None layer remained present

The generic pre-namespace layer samples were affected once by a persistent Top toast while closed; opening the control center suppresses toast presentation. The settled closed sample and source topology still identify the permanent Overlay/None row as the volume window. Stable namespaces are required before attributed consolidation measurements.

The execution-time popup baseline remains the existing full-screen native geometry: `FocusPopup.implicitWidth` and `implicitHeight` bind to the 1462 by 914 logical parent window, corresponding to the 2560 by 1600 physical output. A controlled open control-center screenshot was captured at `/tmp/opencode/ep004-baseline-control-center.png`; popup buffer cost is therefore the source-proven 4,096,000 physical pixels recorded above.

Milestone 1 execution evidence from 2026-07-19:

    qmllint shell.qml ControlCenter.qml ui/controls/FocusPopup.qml ... ControlCenterHost.qml
    exit 0, no output

    Seven live section checks:
    power, outputs, wifi, bluetooth, profile, lighting, notifications
    each opened with its requested section, then Escape produced section "" while ui.controlCenterLoaded() remained true

    Two-stage Escape: first Escape closed the power popup and retained the panel; second Escape unloaded the closed panel host.
    Two-stage outside click: first outside click closed the power popup and retained the panel; second outside click unloaded the closed panel host.
    Journal warnings during migration and live checks: none.

Screenshots `/tmp/opencode/ep004-popup-{power,outputs,wifi,bluetooth,profile,lighting,notifications}.png` show each native popup bounded to its visible content and aligned over its existing spacer or tile. Wi-Fi populated asynchronously with the current network list while remaining anchored. The environment had no notifications and no password-required connection was safely selected, so password-form and notification-group resize checks remain part of final residual manual coverage rather than fabricated evidence.

Execution-time result after adding the two-function volume test case:

    Totals: 16 passed, 0 failed, 5 skipped, 0 blacklisted
    New skips: VolumeOverlay::test_presentationOutlivesFade and VolumeOverlay::test_reactivationKeepsPresentationMapped
    Cause: the Gentoo package statically embeds quickshell-coreplugin, so plain qmltestrunner cannot load Theme.qml

Milestone 2 in-process and live-surface evidence from 2026-07-19:

    Production defaults: fadeDurationMs 120; slideDurationMs 170
    Settled inactive test item: presentationVisible false; opacity 0; offsetX 42; hiddenOffsetX 42
    Settled active test item: presentationVisible true; opacity 1; offsetX 0
    140 ms after exit with 40/400 ms durations: presentationVisible true; opacity 0; offsetX 36.6709; hiddenOffsetX 42
    Settled exit: presentationVisible false; opacity 0; offsetX 42
    Reactivation during exit: visible before and immediately after reactivation; settled opacity 1 and offsetX 0; later complete exit false

    Production preconditions: volume.ready true; idle volume.surfaceMapped false; zero quickshell-volume layers
    200 ms after volume.flash(): volume.surfaceMapped true; exactly one quickshell-volume Overlay/None layer
    Two seconds after flash: volume.surfaceMapped false; zero quickshell-volume layers
    Reflash 100 ms into the 170 ms exit: mapped before, immediately after, and 200 ms after reflash; false after the later complete exit
    Final Milestone 2 qmllint: exit 0, no output
    Final Milestone 2 journal warnings: none

Execution-time control-center baseline and recovery artifact from 2026-07-19:

    Topology classification: baseline
    Topology owner: ControlCenterHost.qml
    Pre-candidate SHA-256: 3bec85e17479ae926f36e9c9e064df4d3943c6a587a0e897d26f53b81f0474ad
    Closed attributed surfaces: []
    Open attributed surfaces:
        namespace: quickshell-control-center
        output: eDP-1
        layer: Overlay
        keyboard_interactivity: OnDemand

        namespace: quickshell-control-center-backdrop
        output: eDP-1
        layer: Top
        keyboard_interactivity: None

    Open baseline three-sample medians after explicitly reopening and verifying both rows:
        PSS: 139085 kB
        Private_Dirty: 87464 kB
        VRAM: 17236 KiB
        GTT: 169628 KiB

    Exact pre-candidate controlCenterBackdropWindow block:
        PanelWindow {
          id: controlCenterBackdropWindow

          visible: root.panelOpen
          anchors {
            left: true
            right: true
            top: true
            bottom: true
          }
          exclusionMode: ExclusionMode.Ignore
          aboveWindows: true
          color: "transparent"
          mask: Region {
            width: controlCenterBackdropWindow.width
            height: controlCenterBackdropWindow.height
          }
          WlrLayershell.layer: WlrLayer.Top
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
          WlrLayershell.namespace: "quickshell-control-center-backdrop"

          onVisibleChanged: root.requestReleaseWhenReady()

          UiScrim {
            anchors.fill: parent

            MouseArea {
              anchors.fill: parent
              onClicked: root.dismissBackdrop()
            }
          }
        }

    Original top-level insertion anchor immediately following the backdrop block:
        PanelWindow {
          id: controlCenterWindow

    Candidate scrim insertion anchor: immediately before the existing full-screen MouseArea in controlCenterWindow.
    Candidate-only reverse patch:
        --- ControlCenterHost.qml.before-consolidation
        +++ ControlCenterHost.qml
        @@ -23,7 +23,6 @@
             && !companionTray.nativeMenuOpen
             && !companionTray.nativeMenuClosePending
             && !controlCenterWindow.visible
        -    && !controlCenterBackdropWindow.visible
           property bool releaseCheckScheduled: false

           signal closeRequested
        @@ -75,39 +74,6 @@

           // qmllint disable uncreatable-type
           PanelWindow {
        -    id: controlCenterBackdropWindow
        -
        -    visible: root.panelOpen
        -    anchors {
        -      left: true
        -      right: true
        -      top: true
        -      bottom: true
        -    }
        -    exclusionMode: ExclusionMode.Ignore
        -    aboveWindows: true
        -    color: "transparent"
        -    mask: Region {
        -      width: controlCenterBackdropWindow.width
        -      height: controlCenterBackdropWindow.height
        -    }
        -    WlrLayershell.layer: WlrLayer.Top
        -    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        -    WlrLayershell.namespace: "quickshell-control-center-backdrop"
        -
        -    onVisibleChanged: root.requestReleaseWhenReady()
        -
        -    UiScrim {
        -      anchors.fill: parent
        -
        -      MouseArea {
        -        anchors.fill: parent
        -        onClicked: root.dismissBackdrop()
        -      }
        -    }
        -  }
        -
        -  PanelWindow {
             id: controlCenterWindow

             visible: root.panelOpen
        @@ -134,6 +100,12 @@
               root.requestReleaseWhenReady();
             }

        +    UiScrim {
        +      id: consolidatedControlCenterScrim
        +
        +      anchors.fill: parent
        +    }
        +
             MouseArea {
               anchors.fill: parent
               onClicked: root.dismissBackdrop()

Candidate measurement before reversal:

    Topology classification: candidate
    Closed attributed surfaces: []
    Open attributed surfaces:
        namespace: quickshell-control-center
        output: eDP-1
        layer: Overlay
        keyboard_interactivity: OnDemand
    quickshell-control-center-backdrop surfaces: zero

    Open candidate three-sample medians after explicitly reopening and verifying the row:
        PSS: 137078 kB
        Private_Dirty: 86584 kB
        VRAM: 31572 KiB
        GTT: 119028 KiB

    Candidate minus baseline:
        PSS: -2007 kB
        Private_Dirty: -880 kB
        VRAM: +14336 KiB
        GTT: -50600 KiB

The candidate deterministically removed one native layer but failed the resource gate because VRAM increased by more than 5 MiB in all three same-session samples. `patch --dry-run -R ControlCenterHost.qml < /tmp/opencode/quickshell-control-center-consolidation.patch` passed before reversal. The complete behavior matrix was intentionally not run because no functional result could override the failed resource gate.

Post-reversal and final accepted-state evidence:

    Restored ControlCenterHost.qml SHA-256: 3bec85e17479ae926f36e9c9e064df4d3943c6a587a0e897d26f53b81f0474ad
    Preserved snapshot SHA-256: 3bec85e17479ae926f36e9c9e064df4d3943c6a587a0e897d26f53b81f0474ad
    Final closed attributed volume/control-center surfaces: []
    Final open control center: one quickshell-control-center Overlay/OnDemand row and one quickshell-control-center-backdrop Top/None row
    Final closed ui.controlCenterLoaded(): false
    Final closed volume.surfaceMapped: false
    Final closed PSS: 122699 kB
    Final closed Pss_Anon and Private_Dirty: 72232 kB
    Final DRM client: amdgpu client 41, VRAM 31568 KiB, GTT 94224 KiB
    Final qmllint: exit 0, no output
    Final qmltestrunner: 16 passed, 0 failed, 5 skipped, 0 blacklisted
    Final git diff --check: exit 0
    Final journal warnings over the implementation window: none

Quickshell and kernel facts required by this plan are embedded above. Reference documentation is available at:

    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/PopupWindow/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/PopupAnchor/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/PopupAdjustment/
    https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell/QsWindow/
    https://www.kernel.org/doc/html/latest/gpu/drm-usage-stats.html

## Interfaces and Dependencies

Define the final `.config/quickshell/ui/controls/FocusPopup.qml` interface as:

    PopupWindow {
        default property alias content

        property bool open: false
        property string section: ""
        property Item anchorItem: null
        property real anchorOffsetX: 0
        property real anchorOffsetY: 0
        property real anchorRectWidth: anchorItem ? anchorItem.width : 1
        property real anchorRectHeight: anchorItem ? anchorItem.height : 1
        property int popupWidth: contentHost.implicitWidth
        property int popupHeight: contentHost.implicitHeight

        signal dismissed(string section)

        grabFocus: true
        implicitWidth: popupWidth
        implicitHeight: popupHeight
    }

Its native anchor contract is:

    anchor.item == anchorItem
    anchor.rect == anchor-local offset and dimensions
    anchor.edges == Edges.Top | Edges.Left
    anchor.gravity == Edges.Bottom | Edges.Right
    anchor.adjustment == PopupAdjustment.Slide

`.config/quickshell/ControlCenter.qml` must no longer expose `popupParentWindow`. All seven popup instances retain their existing `open`, `section`, `anchorItem`, offsets, dimensions, content component, and `onDismissed` behavior.

Define the final `.config/quickshell/VolumeOverlay.qml` lifecycle interface as:

    property bool active
    property int fadeDurationMs: Theme.motionFast
    property int slideDurationMs: Theme.motionBase
    readonly property real hiddenOffsetX
    readonly property bool presentationVisible

The contract is:

    presentationVisible == true while active
    presentationVisible == true while opacity is not at zero
    presentationVisible == true while offsetX is not at hiddenOffsetX
    presentationVisible == false only when inactive and both animations reached hidden endpoints

In `.config/quickshell/shell.qml`, the volume host contract is:

    volumeOverlayWindow.visible == volumeHud.presentationVisible
    WlrLayershell.namespace == "quickshell-volume" on volumeOverlayWindow

The resident volume IPC contract becomes:

    target: "volume"
    readonly property bool surfaceMapped
    readonly property bool ready
    function flash(): void

Detect whether `.config/quickshell/shell.qml` or `.config/quickshell/ControlCenterHost.qml` owns the windows at execution time. The separate baseline windows, wherever owned, use namespaces `quickshell-control-center-backdrop` and `quickshell-control-center`.

If and only if consolidation passes every gate, the detected owner has the following common one-window structure. The omitted `visible` and `onClicked` lines remain owner-specific and are defined immediately after the common structure:

    PanelWindow {
        id: controlCenterWindow
        full-screen anchors
        full-screen mask
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        WlrLayershell.namespace: "quickshell-control-center"

        UiScrim {
            id: consolidatedControlCenterScrim
            anchors.fill: parent
        }

        MouseArea {
            anchors.fill: parent
        }

        TrayRail { ... }
        ControlCenter { ... }
    }

The owner-specific contract is:

    shell.qml:
        controlCenterWindow.visible == root.shadeOpen
        outside click calls root.dismissControlCenterBackdrop()

    ControlCenterHost.qml:
        controlCenterWindow.visible == root.panelOpen or its existing panelOpen binding
        outside click calls root.dismissBackdrop() or its existing equivalent host callback

Consolidation must preserve whichever pair already exists in the detected owner; it must not rename, redirect, or replace those lifecycle bindings.

If consolidation is rejected, the final interface instead retains the existing separate `controlCenterBackdropWindow` and `controlCenterWindow` in the detected owner; that outcome does not alter the final popup, volume, namespace, or demand-loaded host interfaces.

No new runtime dependency is required. Continue using `QtQuick`, `Quickshell`, `Quickshell.Wayland`, Niri IPC, the existing PipeWire controller, `qmllint`, `qmltestrunner`, `/proc`, `jq`, and `amdgpu_top`.

Revision note: initial plan written on 2026-07-14 after reading the complete current popup, volume, and control-center surface paths plus matching Quickshell 0.3 source behavior. It resolves item anchoring, dynamic popup resizing, native outside-click ordering, animation-aware volume unmapping, process and DRM accounting, duplicate DRM client IDs, and an explicit measured go/no-go gate that makes control-center consolidation independently rejectable.

Revision note: revised on 2026-07-14 to make consolidation topology detection and rollback restart-safe, support either `shell.qml` or demand-loaded `ControlCenterHost.qml` ownership without replacing owner-specific visibility or dismissal callbacks, include `ControlCenterHost.qml` in every relevant post-edit lint when present, require classification before namespace edits, preserve an exact pre-edit recovery block and candidate-only patch, add a stable candidate scrim ID and attributed layer namespaces, make volume durations injectable with production defaults and wider tests, gate live flashing before invocation and sample mapping at a scheduler-safe 200 ms point, guard deferred popup focus, retain the entry test baseline plus four passes, define runtime jargon, and fix worktree status coverage for untracked files.

Revision note: updated on 2026-07-19 before implementation to record the execution-time demand-loaded host owner, 14-pass plus three-skip suite baseline, current versions, controlled open/closed process and DRM snapshots, persistent volume layer evidence, and source-proven full-output popup geometry. This preserves the pre-change state needed for attributed post-change comparison without restarting Quickshell.

Revision note: updated on 2026-07-19 after Milestone 1 to record the completed item-anchored popup migration, the narrow installed-qmltype lint suppression, clean lint and journal output, screenshots of all seven content-sized popup placements, and automated Escape and outside-click ordering evidence. Dynamic password-form and notification-group resizing were unavailable in current live data and remain explicitly identified rather than assumed.

Revision note: updated on 2026-07-19 after Milestone 2 to record animation-aware volume surface unmapping, the attributed active/idle layer delta, production reflash behavior, clean lint and journal output, and the package-specific static-plugin test adaptation. The committed tests skip explicitly under plain `qmltestrunner`, while an equivalent temporary harness passed inside the resident Quickshell process and was removed.

Revision note: updated on 2026-07-19 before the control-center candidate to record sole ownership and baseline topology classification, stable namespace evidence, an exact two-surface open delta, three controlled open-state resource samples, the pre-candidate owner hash, and the complete backdrop recovery block plus insertion anchors. The candidate can now be applied and reversed without guessing or affecting Milestones 1 and 2.

Revision note: updated on 2026-07-19 immediately after applying the control-center candidate to preserve the exact candidate-only unified patch before validation. The patch contains only the one-window consolidation, its required EP-002 readiness-term removal, and the consolidated scrim insertion.

Revision note: updated on 2026-07-19 after candidate measurement to record the exact one-surface reduction, controlled three-sample candidate medians, metric deltas, failed VRAM gate, no-go decision, and successful reverse-patch dry run. Consolidation is rejected independently; the mandatory popup and volume milestones remain accepted.

Revision note: completed on 2026-07-19 after restoring and revalidating the accepted topology. This revision records byte-identical candidate reversal, final closed/open namespace evidence, final process and DRM state, clean lint/diff/journal checks, the 16-pass zero-failure suite with five explicit packaging skips, completed outcomes, and the two live-data-dependent dynamic popup checks that remain residual manual coverage.
