# Stabilize notification history updates without rebuilding visible rows

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, adding, updating, reading, dismissing, or regrouping a notification will update only affected notification-history rows. Unchanged visible groups will retain their existing `ListView` delegates, expanded groups will not replay their expansion animation merely because another notification changed, and toast-only revisions will not run scroll restoration. The behavior is visible by expanding several groups, scrolling into the history, and then generating or dismissing a notification: unchanged rows remain visually stable and the viewport does not flash back through an initial layout.

## Progress

- [x] (2026-08-11T01:05:35Z) Traced notification mutations from immutable store publication through the broad revision signal, fresh grouped array, popover snapshot, `ListView` model replacement, delegate `Loader` reconstruction, height animation, and deferred scroll restoration.
- [x] (2026-08-11T01:05:35Z) Surveyed repository model patterns and confirmed that no mutable `ListModel`, `ObjectModel`, Qt `DelegateModel`, or keyed reconciliation implementation currently exists.
- [x] (2026-08-11T01:05:35Z) Selected a presentation-owned key-only `ListModel` with an immutable payload side map and a simple bounded reconciliation algorithm.
- [x] (2026-08-11T01:05:35Z) Recorded the focused pre-change lint result: the production popover, history policy, and policy test lint with no diagnostics beyond the wrapper's expected import-path banner. The full suite most recently passed 93 ordinary QML tests and 31 integration scenarios before this plan.
- [x] (2026-08-11T01:34:37Z) Implemented conservative group-payload equivalence and locked down ordered entry identity and group ordering.
- [x] (2026-08-11T01:34:37Z) Implemented the key-only `ListModel` reconciler with atomic validation, prototype-safe maps, payload reuse, and granular insert, remove, and move operations.
- [x] (2026-08-11T01:34:37Z) Wired the popover to the stable model, coalesced revision handling, skipped no-op restoration, and made active movement cancel stale restoration.
- [x] (2026-08-11T01:34:37Z) Added model, structural-signal, delegate, loader-item, branch-change, ordering, malformed-input, and adversarial-key regression coverage.
- [x] (2026-08-11T01:34:37Z) Ran focused validation and the full suite: 123 QML files linted, 106 ordinary tests passed, 31 integration scenarios passed, `diff --check` passed, formatting probes passed, and live reload reported no new QML errors.
- [x] (2026-08-11T01:34:37Z) Recorded final outcomes and moved EP-011 from planned to code complete in `execplans/README.md`.

## Surprises & Discoveries

- Observation: the visible panel and `ListView` survive an in-place notification revision, but the fresh JavaScript-array model reconstructs viewport-near delegate loaders.
  Evidence: `features/controlcenter/popovers/NotificationHistoryPopover.qml` assigns `controller.groups` to a local array on every controller revision and binds that array as the `ListView.model`.

- Observation: a revision is broader than a history-entry change.
  Evidence: `features/notifications/NotificationStore.qml` increments the same `internalRevision` for both `internalEntries` and `internalToastUids`; toast-only changes therefore currently schedule history restoration even when grouped history is unchanged.

- Observation: every call to `NotificationPresentationPolicy.buildGroups()` creates new group wrappers and new `entries` arrays while retaining unchanged entry object identities.
  Evidence: `features/notifications/policies/NotificationPresentationPolicy.js` constructs each group in a fresh result and pushes the immutable source entry references into it.

- Observation: complete group objects should not be stored in `ListModel` roles.
  Evidence: Qt converts plain objects and nested arrays into variant-backed model values, which would discard the ordinary JavaScript-array API and identity semantics used by notification cards. A string-only model role avoids that conversion boundary.

- Observation: notification history is bounded to 80 entries, so a direct search during reconciliation has a small fixed upper bound.
  Evidence: `features/notifications/NotificationStore.qml` declares `maxHistoryEntries: 80`; an O(n-squared) target-index walk is therefore at most 6,400 key comparisons.

- Observation: ordinary object maps do not satisfy the controller's arbitrary string-key contract.
  Evidence: the key `__proto__` changes an ordinary object's prototype instead of creating an own property. The final controller uses `Object.create(null)`, and `test_prototypeLikeKeyIsHandledNormally` proves lookup and duplicate rejection.

- Observation: Qt retains both a visible outer `Loader` delegate and its loaded branch across `ListModel.move()` and equivalent or same-branch payload updates.
  Evidence: `tst_notification_history_model_controller.qml` captures `itemAtIndex()` delegates and `Loader.item` objects, then asserts strict identity after no-op refreshes, moves, and changed same-branch payloads. A one-entry to two-entry transition retains only the outer loader and intentionally replaces its branch item.

- Observation: cancellation only on `Flickable.movementStarted` does not cover a reconciliation that begins during an existing flick or an attached scrollbar drag.
  Evidence: the final popover checks both `notificationViewport.moving` and `notificationScrollBar.pressed` before reconciliation and restoration, and cancels restoration when either interaction starts.

## Decision Log

- Decision: own the mutable model in a new `NotificationHistoryModelController` under `features/controlcenter/controllers/`.
  Rationale: this model exists only to preserve control-center presentation identity. It does not belong in the resident notification protocol/store or in persistent interaction state, and a standalone controller gives ordinary Qt tests a narrow seam without loading the full Quickshell graph.
  Date/Author: 2026-08-11 / OpenCode

- Decision: store only one fixed string role, `groupKey`, in `ListModel`; store authoritative group objects in a separately published `groupsByKey` map.
  Rationale: insert, move, and remove operations provide stable structural notifications to `ListView`, while the side map preserves plain immutable entry/group objects and existing array APIs. This avoids dynamic roles, object copying, nested `ListModel` conversion, and manual QObject-holder lifecycle management.
  Date/Author: 2026-08-11 / OpenCode

- Decision: reuse the previous group payload when the new wrapper has the same own fields and the same ordered entry object references.
  Rationale: grouping always allocates wrappers, so wrapper identity alone cannot distinguish real changes. Entry records are immutable and structurally shared by the store, making strict entry identity a precise signal that rendered notification data did not change.
  Date/Author: 2026-08-11 / OpenCode

- Decision: reconcile by walking target indices and using `ListModel.move()`, `insert()`, and trailing `remove()` operations.
  Rationale: this preserves every surviving model row, handles arbitrary reorder/insert/remove combinations, emits no model reset, and is simpler and safer than maintaining a mutable key-index cache for an 80-entry bound.
  Date/Author: 2026-08-11 / OpenCode

- Decision: retain presentation-local numeric scroll restoration, but run it only when reconciliation reports a payload or structural change.
  Rationale: incremental updates remove wholesale model resets, but variable-height rows, moves, and insertions above the viewport can still alter layout estimates. Existing restoration remains useful; skipping it for equivalent and toast-only revisions removes unnecessary deferred writes.
  Date/Author: 2026-08-11 / OpenCode

- Decision: cancel a pending deferred restoration when the user starts moving the history viewport.
  Rationale: direct user input is newer intent than a captured pre-reconciliation pixel offset. Invalidating the generation prevents a deferred callback from overwriting scrollbar, wheel, drag, or touch movement.
  Date/Author: 2026-08-11 / OpenCode

- Decision: keep `ListView.reuseItems: false` and the inner expanded-group `Repeater` unchanged.
  Rationale: this plan fixes top-level model replacement. Pooling and flattening all child notifications are separate changes with different animation and memory tradeoffs.
  Date/Author: 2026-08-11 / OpenCode

## Outcomes & Retrospective

Notification history now keeps one stable key-only `ListModel` for the lifetime of the popover and reconciles fresh grouped snapshots with row-level operations. Unchanged group payloads retain their prior plain JavaScript objects, equivalent and toast-only revisions become true no-ops, moved groups preserve their visible outer loader and loaded branch, and only a real single/group branch transition replaces `Loader.item`. Invalid and duplicate keys are rejected before mutation, including prototype-like strings.

The popover no longer replaces its `ListView.model`. It coalesces revision bursts, runs scroll restoration only after an actual payload or structural change, and yields to active flick or scrollbar input. Existing variable-height restoration remains for real changes above or within the viewport.

Automated validation is complete: `scripts/check` linted 123 QML files, reported 106 passed ordinary tests with zero failures or skips, and reported 31 passed integration scenarios. Focused formatting comparisons and `git diff --check` passed. The running service reloaded successfully and emitted only the existing IPC signal-discovery warnings, with no changed-file QML errors.

Direct visual interaction remains to be confirmed by the user: expand a group, scroll away from the top, then add, mark read, move, or dismiss notifications and verify unchanged groups do not replay expansion. A changed expanded group still owns an inner JavaScript-array `Repeater`; its child cards may be reconstructed when that group's actual entry payload changes, which is intentionally outside this top-level model-identity fix.

## Context and Orientation

The dotfiles work tree is rooted at `/home/m4rw3r`, and this Quickshell configuration is rooted at `.config/quickshell`. Commands in this plan run from `/home/m4rw3r/.config/quickshell`. Quickshell is already running and `.config/quickshell/AGENTS.md` prohibits restarting it. Git commands must use `git --git-dir=$HOME/.cfg/ --work-tree=$HOME`.

`features/notifications/NotificationStore.qml` owns immutable notification entry arrays. Each publication replaces the array while preserving unchanged entry object references. `features/notifications/NotificationCenter.qml` derives `groupedEntries` with `NotificationPresentationPolicy.buildGroups()`. A group is a plain JavaScript object with a semantic string `key`, `label`, `latestEntry`, ordered `entries`, `entryCount`, `unreadCount`, and `criticalUnreadCount`.

`features/controlcenter/controllers/ControlCenterNotificationsController.qml` exposes those groups and owns group- and notification-keyed interaction state. `features/controlcenter/popovers/NotificationHistoryPopover.qml` renders a variable-height `ListView`. Its outer delegate is a `Loader` that selects a single-card or multi-entry-group branch. Group expansion state already lives outside delegates, so retaining delegate identity changes no semantic state ownership.

A model reset means replacing the model object or value supplied to a view, causing the view to discard its row mapping. Incremental reconciliation means changing a stable model with row-level insert, move, and remove operations. A payload is the immutable group object resolved for one key; it can change without replacing that key's structural model row.

The current scroll-restoration code captures `contentY`, replaces the JavaScript array, waits for layout with `Qt.callLater()`, then clamps and restores the pixel position. It is generation guarded but can race expanded-height animation after delegate reconstruction. Stable rows remove that reconstruction for unchanged groups; restoration remains only for real reconciliations.

## Plan of Work

First, extend `features/controlcenter/policies/NotificationHistoryPolicy.js` with a conservative `groupPayloadsEqual(left, right)` function. It must return true for the same object and for fresh group wrappers whose own keys, scalar/object fields, and ordered `entries` object references are identical. It must return false when an entry object changes even if its UID is the same, when entry order or count changes, or when any group field changes. Extend `tests/tst_notification_history_policy.qml` to lock down those cases without mutating fixtures.

Second, add `features/controlcenter/controllers/NotificationHistoryModelController.qml`. It exposes a stable `ListModel` through a read-only `model` alias, a read-only `count`, a `groupsByKey` map, `keyAt(index)`, `groupForKey(key)`, `reconcile(groups)`, and `clear()`. `reconcile()` validates that input is an array of groups with unique non-empty string keys before mutation. It then reuses equivalent payloads, moves existing keys rather than removing and reinserting them, inserts new keys, removes stale trailing rows, publishes the side map only when its key set or payload references changed, and returns whether anything changed.

Third, add `tests/tst_notification_history_model_controller.qml`. Exercise no-op equivalent regeneration, same-key payload updates, front and middle insertion, removal, move, changed-and-moved rows, mixed reconciliation, empty transitions, and atomic rejection of malformed or duplicate keys. Attach `SignalSpy` instances to model insert/remove/move/reset signals where Qt exposes them. Include a fixed-height synthetic `ListView` large enough to instantiate every test row, capture delegates with `itemAtIndex()`, and prove that equivalent updates and moves retain delegate object identity.

Fourth, modify `features/controlcenter/popovers/NotificationHistoryPopover.qml`. Replace `historyGroups` with one `NotificationHistoryModelController`. Rename the replacement function to reconciliation terminology. Set the scroll-restoration guard before model operations so synchronous structural signals cannot overwrite the saved position. If reconciliation reports no change, skip generation changes, `forceLayout()`, and `Qt.callLater()`. Bind the `ListView` to the stable model while visible, and change the loader delegate from anonymous `modelData` to the explicit `groupKey` role plus `groupForKey()`. Keep the current hidden-model gating, cache, no-reuse policy, branch loader, and restoration bounds.

Finally, run focused tests and lint after each milestone, then run `./scripts/check`. Inspect `git diff --check`, review only intended work-tree paths, and inspect the user-service journal without restarting Quickshell. Update this plan with concrete evidence and update `execplans/README.md` to record EP-011 as implemented or code complete according to the available manual evidence.

## Concrete Steps

From `/home/m4rw3r/.config/quickshell`, run focused policy validation after the policy edit:

    ./scripts/with-qml-modules qmllint -E \
      features/controlcenter/policies/NotificationHistoryPolicy.js \
      tests/tst_notification_history_policy.qml
    ./scripts/with-qml-modules qmltestrunner \
      -input tests/tst_notification_history_policy.qml -o -,txt

After adding the model controller and its tests, run:

    ./scripts/with-qml-modules qmllint -E \
      features/controlcenter/controllers/NotificationHistoryModelController.qml \
      tests/tst_notification_history_model_controller.qml
    ./scripts/with-qml-modules qmltestrunner \
      -input tests/tst_notification_history_model_controller.qml -o -,txt

After integrating the popover, run:

    ./scripts/with-qml-modules qmllint -E \
      features/controlcenter/controllers/NotificationHistoryModelController.qml \
      features/controlcenter/popovers/NotificationHistoryPopover.qml \
      features/controlcenter/policies/NotificationHistoryPolicy.js \
      tests/tst_notification_history_model_controller.qml \
      tests/tst_notification_history_policy.qml
    ./scripts/check
    git --git-dir="$HOME/.cfg/" --work-tree="$HOME" diff --check -- .config/quickshell
    journalctl --user -u quickshell.service --since "10 minutes ago" --no-pager

Focused tests must report zero failures. The aggregate check must report lint PASS, ordinary tests with zero failures and zero skips, 31 integration scenarios with zero failures, and final PASS. The journal must contain no QML load or binding error attributable to the changed files.

## Validation and Acceptance

Automated acceptance requires a policy test proving equivalent fresh wrappers are recognized without weakening real-change detection. Model tests must prove exact final key order for all operation classes, stable payload references for equivalent groups, in-place payload replacement for changed same-key groups, atomic invalid-input rejection, row-level move signals instead of remove-plus-insert, no model-reset signal, and retained synthetic `ListView` delegate identity across equivalent updates and moves.

Production lint must resolve all `qs.*` modules through `scripts/with-qml-modules` and emit only the wrapper's expected import-path banner. `scripts/check` must pass completely.

User-visible acceptance is: open Notifications, expand a group, scroll away from the top, and then produce a notification in another group or let the 350-millisecond mark-read timer fire. Existing visible groups must not replay expansion and the scroll position must not flash to the top. Updating the currently expanded group may change and animate that group's actual height; child rows in that changed group remain governed by its inner `Repeater` and are outside this top-level identity fix.

## Idempotence and Recovery

Reconciliation is idempotent: passing equivalent groups repeatedly returns false and emits no structural operation. Invalid input is validated before any model mutation, so retrying with corrected input is safe. Tests and lint create only temporary module mirrors and can be rerun freely. Do not restart Quickshell. If live reload rejects the source, inspect focused lint and the journal, repair the changed files, and allow the normal watcher to reload them. Never reset or revert unrelated work-tree changes.

## Artifacts and Notes

The pre-change causal path is:

    NotificationStore publishes a fresh entries array
      -> NotificationCenter builds a fresh groups array
      -> controller revision changes
      -> popover assigns a replacement JavaScript-array model
      -> ListView reconstructs visible loaders
      -> expanded group height Behavior replays
      -> deferred numeric scroll restoration races layout

The intended post-change path is:

    NotificationStore publishes a fresh entries array
      -> NotificationCenter builds fresh group wrappers
      -> model controller compares immutable entry identities
      -> stable ListModel emits only insert/move/remove operations
      -> side map updates only changed payloads
      -> unchanged ListView loaders remain alive
      -> scroll restoration runs only for a real reconciliation

## Interfaces and Dependencies

`features/controlcenter/policies/NotificationHistoryPolicy.js` must expose:

    function groupPayloadsEqual(left, right)

`features/controlcenter/controllers/NotificationHistoryModelController.qml` must expose:

    readonly property alias model
    readonly property int count
    readonly property var groupsByKey
    function keyAt(index: int): string
    function groupForKey(key: string): var
    function reconcile(groups: var): bool
    function clear(): void

The controller depends only on Qt Quick's `ListModel` and `NotificationHistoryPolicy.js`. It must not import Quickshell services, notification protocol objects, or control-center persistent state. The popover continues to receive `ControlCenterNotificationsController` and resolves complete group payloads through the new model controller.

Revision note: 2026-08-11, initial plan created after tracing the redraw and scroll-reset behavior and surveying repository model patterns.

Revision note: 2026-08-11, implementation completed with prototype-safe reconciliation, user-input-aware restoration, loader identity tests, full automated validation, and live-reload diagnostics.
