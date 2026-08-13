# ExecPlan Index

This index is the authoritative status summary for Quickshell ExecPlans. Detailed plans preserve implementation history, including pre-change descriptions that are no longer descriptions of the current tree.

## Status meanings

- `Implemented`: implementation and automated validation are complete.
- `Code complete`: implementation is complete, but environment-dependent or clean-start acceptance evidence remains unrecorded.
- `Planned`: implementation has not started.
- `Partial`: implementation work remains.
- `Historical`: retained implementation history with no active work.
- `Retired`, `Obsolete`, or `Invalidated`: must not be executed without re-scoping.

## Current state

EP-012 has implemented unified notification lifecycle ownership. EP-011, EP-010, EP-009, and EP-008 are code complete in the source tree; live-session and manual acceptance remain environment-limited. EP-001 through EP-007 have all been implemented. Earlier open work is limited to acceptance evidence that requires the real user session, a natural service start, or unavailable hardware.

Completed plans are historical instructions, not a queue. Do not execute them again; create a new ExecPlan for new work.

## Planned implementation

No implementation plans are currently queued.

## Completed implementation

Implementation timestamps are UTC and identify the recorded final implementation or validation event.

| Implementation timestamp | ExecPlan | Status | Current result |
| --- | --- | --- | --- |
| 2026-08-13T11:47:23Z | [EP-012: Unify notification lifecycle state in one repository](ep-012-unify-notification-repository.md) | Implemented | One generation-safe repository owns native notification sessions, coherent immutable records, actions, retention, toasts, and deadlines; stale deferred work is rejected at exception-safe command side-effect boundaries. |
| 2026-08-11T01:34:37Z | [EP-011: Stabilize notification history updates without rebuilding visible rows](ep-011-stabilize-notification-history-model.md) | Code complete | Notification groups reconcile through a tested stable keyed model; unchanged loaders and branches survive revisions, while direct visual scroll and expansion acceptance remains. |
| 2026-07-29T19:01:16Z | [EP-010: Show the focused window identity during Niri Overview](ep-010-overview-window-osd.md) | Code complete | The integrated Niri event stream drives a tested persistent Overview card with failure-safe backoff and suppresses the transient focus OSD; direct visual navigation, close-window, pointer, live compositor reconnect, and multi-output acceptance remains. |
| 2026-07-29T12:42:59Z | [EP-009: Show a window icon and title when focus changes](ep-009-window-focus-osd.md) | Code complete | Focus changes drive a tested per-output icon-and-title OSD; direct visual, input, fullscreen, overlay-blocking, and multi-output acceptance remains. |
| 2026-07-20T19:21:14Z | [EP-008: Hard-cut Quickshell into a feature-owned architecture](ep-008-hard-cut-feature-architecture.md) | Code complete | Production code is feature-owned under `features/` with shared infrastructure under `core/`; source manifests and obsolete paths are removed. Live IPC/surface/journal/resident-harness and manual acceptance require the actual user session. |
| 2026-03-10T15:51:00Z | [Implement A Top-Right Tray Rail That Cooperates With The Control Center](tray-rail-control-center.md) | Implemented | Standalone and companion tray behavior is implemented. |
| 2026-07-17T13:57:00Z | [EP-001: Replace Notification QtMultimedia Playback With `pw-play`](ep-001-replace-notification-qtmultimedia-with-pw-play.md) | Code complete | Notification sound uses a replaceable short-lived `pw-play` child; clean-start mapping evidence remains. |
| 2026-07-17T15:27:00Z | [EP-002: Demand-Load And Safely Unload The Control-Center Graph](ep-002-demand-load-control-center.md) | Code complete | The control-center host is synchronously demand-loaded and drains operations before unloading; clean-start memory evidence remains. |
| 2026-07-18T11:29:00Z | [EP-003: Demand-Load One Launcher Presentation On The Active Output](ep-003-demand-load-launcher-presentation.md) | Code complete | One launcher presentation is demand-loaded; multi-output, touch-OSK, visual, and next-natural-start evidence remain environment-limited. |
| 2026-07-19T08:41:00Z | [EP-004: Reduce Popup And Overlay Surface Cost With Measured Consolidation](ep-004-reduce-native-gpu-surfaces.md) | Implemented | Popups are content-sized and the volume surface unmaps when idle. Control-center surface consolidation was measured and rejected because it increased VRAM. |
| 2026-07-20T07:11:00Z | [EP-005: Gate Closed Popover And Inactive Tray Delegate Models](ep-005-gate-popover-tray-delegate-models.md) | Code complete | Closed popovers and inactive tray hosts no longer instantiate repeated visual models; clean-start memory evidence remains. |
| 2026-07-20T07:32:00Z | [EP-006: Virtualize Notification History Without Losing Interaction State](ep-006-virtualize-notification-history.md) | Code complete | Notification history uses a variable-height `ListView` with externalized interaction state; clean-start memory evidence remains. |
| 2026-07-20T07:56:00Z | [EP-007: Reduce Wi-Fi And Launcher Search Allocation Churn](ep-007-reduce-model-allocation-churn.md) | Implemented | Wi-Fi refreshes are coalesced and launcher normalization/ranking records are cached without changing result ordering. |

## Outstanding acceptance evidence

| Scope | Evidence still needed |
| --- | --- |
| EP-011 | In the running session, expand and scroll notification history, then exercise add, read, reorder, dismiss, scrollbar, and wheel interactions; confirm unchanged groups do not replay expansion and deferred restoration never overrides input. |
| EP-001, EP-002, EP-005, EP-006 | At the next natural Quickshell start, record one combined clean-start and post-workload memory comparison. The changes can no longer be attributed independently because all are already present. Do not restart Quickshell to manufacture this evidence. |
| EP-003 | On suitable hardware, verify real multi-output handoff/disconnection, touch-OSK fallback, and direct visual animation/blur behavior. Record an equivalently aged next-natural-start process and DRM comparison. |
| EP-008 | In the actual running user session, complete IPC/live-reload, normalized Niri surface, resident enum/snapshot/command harness, journal, and manual validation without restarting Quickshell. |
| EP-009 | In the actual running session, verify direct keyboard, pointer, touchpad, fullscreen, overlay-blocking, input, visible-to-settled surface lifecycle, and multi-output behavior without restarting Quickshell. |
| EP-010 | Verify direct Overview title/icon updates, selected-window closure, pointer pass-through, socket reconnect, and multi-output behavior without restarting Quickshell. |

## Numbering and layout

Current task plans use stable `EP-NNN` identifiers matching their `ep-NNN-*.md` filenames. Identifiers must not be reused or renumbered. `tray-rail-control-center.md` predates the numbered sequence and remains unnumbered implementation history.

`execplans/` contains this index, canonical numbered plans, and explicitly indexed historical plans. Detailed evidence remains in each plan rather than being duplicated here.
