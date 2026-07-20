# ExecPlan Index

This index lists canonical task ExecPlans, their current implementation order, retired or superseded plans, and completed work. Update the tables when plan status or priority changes; detailed history belongs in each ExecPlan.

Status meanings:

- `Implemented`: implementation and automated validation are recorded as complete.
- `Code complete`: code implementation is recorded as complete, but non-code acceptance remains.
- `Planned`: only planning, review, or baseline work is recorded; implementation checkboxes remain open.
- `Partial`: substantial implementation is recorded, but major implementation checkboxes remain open.
- `Historical`: implementation history remains useful, but any remaining follow-up scope has moved elsewhere.
- `Retired`: keep the file for historical context, but do not execute it standalone unless it is re-scoped.
- `Obsolete`: keep the file only as historical evidence; its implementation path was intentionally abandoned and must not be executed.
- `Invalidated`: keep the file only as historical evidence; it is stale, factually wrong, or contradicts current requirements and must not be executed.

Implementation timestamps are UTC and use the recorded completion or final validation timestamp for the implementation, not merely the plan creation time.

## Numbering

Current task ExecPlans use stable `EP-NNN` identifiers matching their `ep-NNN-*.md` filenames. The identifiers were assigned from the reviewed implementation order and must not be reused or renumbered when priorities change or a plan is retired, superseded, renamed, or completed.

Directory invariant: `execplans/` contains `README.md`, canonical `ep-NNN-*.md` task plans, and explicitly listed legacy historical plans. `tray-rail-control-center.md` predates the numbered task sequence and remains unnumbered completed history.

## Suggested Implementation Order

Rows are listed in intended execution order; the stable EP ID in each link is not a priority number.

| ExecPlan | Status | Why this order |
| --- | --- | --- |
| [EP-001: Replace Notification QtMultimedia Playback With `pw-play`](ep-001-replace-notification-qtmultimedia-with-pw-play.md) | Planned | Execute first because EP-002 declares the media replacement and its README merge as prerequisites; this also preserves the option of an isolated natural-start memory measurement. |
| [EP-002: Demand-Load And Safely Unload The Control-Center Graph](ep-002-demand-load-control-center.md) | Planned | Execute after EP-001 so the shared README update is serialized and control-center memory evidence can be attributed correctly. |
| [EP-003: Demand-Load One Launcher Presentation On The Active Output](ep-003-demand-load-launcher-presentation.md) | Planned | Establish the launcher lifecycle and final `Launcher.qml` ownership before later launcher model-allocation work. |
| [EP-004: Reduce Popup And Overlay Surface Cost With Measured Consolidation](ep-004-reduce-native-gpu-surfaces.md) | Planned | Execute after EP-002 because this plan must inspect the final control-center window owner and supports the demand-loaded `ControlCenterHost.qml` topology. |
| [EP-005: Gate Closed Popover And Inactive Tray Delegate Models](ep-005-gate-popover-tray-delegate-models.md) | Planned | Apply delegate gating after the control-center and surface topology settles, preserving the two tray hosts and lightweight resident attention tracking. |
| [EP-006: Virtualize Notification History Without Losing Interaction State](ep-006-virtualize-notification-history.md) | Planned | Execute after popover lifecycle and model gating because it changes the notification popover and `ControlCenter.qml` state ownership in greater depth. |

## Merge, Retire, Obsolete, Or Invalidate Instead Of Standalone Implementation

Rows in this section are the authoritative retirement, obsolescence, invalidation, and supersession records. If a referenced ExecPlan's own progress still has open tasks or lacks a retired, obsolete, or invalidated banner, do not execute it standalone; use the replacement plan listed here or re-scope it first.

No ExecPlans are currently retired, obsolete, invalidated, or superseded.

## Already Implemented

Ordered by implementation timestamp, oldest first.

| Implementation timestamp | ExecPlan | Status |
| --- | --- | --- |
| 2026-03-10T15:51:00Z | [Implement A Top-Right Tray Rail That Cooperates With The Control Center](tray-rail-control-center.md) | Implemented |
| 2026-07-20T07:56:00Z | [EP-007: Reduce Wi-Fi And Launcher Search Allocation Churn](ep-007-reduce-model-allocation-churn.md) | Implemented |
