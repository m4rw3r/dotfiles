# EP-012: Unify notification lifecycle state in one repository

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this refactor, notification actions, focus activation, deadlines, native closure, toast state, and retained history will be coordinated by one repository instead of split between a live-object source and an immutable snapshot store. A notification action rendered from an old generation will be rejected rather than invoking a replacement action or applying stale `resident` retention. Users should observe unchanged notification UI and protocol behavior, while automated integration tests demonstrate that native changes invalidate stale commands before deferred publication.

## Progress

- [x] (2026-08-13T10:10:33Z) Mapped the current notification source, store, facade, activation, deadline, presentation, tests, and documentation.
- [x] (2026-08-13T10:10:33Z) Chose a hard-cut repository API and generation model that preserve current user-visible retention semantics.
- [x] (2026-08-13T11:47:23Z) Implemented `NotificationRepository.qml` as the sole native-handle, immutable-record, toast, history, deadline-state, and command owner.
- [x] (2026-08-13T11:47:23Z) Carried entry generations through toast, history, control-center, shell deferral, activation, and deadline paths.
- [x] (2026-08-13T11:47:23Z) Added repository and activation integration tests for generation invalidation, authoritative resident sampling, synchronous native closure, idempotent terminal commands, dirty-generation eviction, and stale deadline rejection.
- [x] (2026-08-13T11:47:23Z) Deleted the obsolete source/store components and stale action-retention policy.
- [x] (2026-08-13T11:47:23Z) Updated current architecture documentation and the ExecPlan index.
- [x] (2026-08-13T11:47:23Z) Ran `./scripts/check`, `git diff --check`, and a final residual-reference audit without restarting Quickshell; 109 unit and 45 integration scenarios passed.

## Surprises & Discoveries

- Observation: native notification property changes are coalesced through `Qt.callLater`, but action invocation reads the current native action list immediately.
  Evidence: `NotificationLiveSource.queueChanged()` defers `changed(uid)`, while `invokeAction()` directly indexes `notification.actions`; a displayed index can therefore name an older action generation.

- Observation: `NotificationAction.invoke()` can close a nonresident notification synchronously.
  Evidence: the installed Quickshell implementation emits `ActionInvoked` and immediately closes the owning notification when `resident` is false. Repository action code must capture all native values before invocation and never dereference the native objects afterward.

- Observation: the existing immutable store intentionally retains resident transient records after toast removal.
  Evidence: `NotificationStorePolicy.partitionForRetention()` keeps `(!entry.transient || entry.resident)`, and the current tests lock this behavior. The proposed interruption-throttling document plans different transient semantics, but that feature is not part of this structural refactor.

- Observation: generation guards at UI command boundaries were insufficient for repository-internal cap classification while another record was dirty.
  Evidence: post-implementation review found that toast eviction could inspect an old transient flag before deferred publication. `synchronizePendingEntries()` now snapshots all dirty sessions before any live/history cap classification, and `test_dirtyToastEvictionUsesLatestTransientState` locks the behavior.

- Observation: `TrackedProcess` defers `Process.exec()` by one event-loop turn, leaving an external side-effect gap after notification activation validation.
  Evidence: a replacement could invalidate the notification after Niri lookup but before the focus command's deferred pump. `execGuarded()` now evaluates an exception-safe predicate immediately before process start; `test_guardRejectsBeforeProcessStart` proves rejected commands never start, and `test_throwingGuardFailsWithoutWedging` proves exceptions terminate the intent and permit later commands.

- Observation: toast suspension commands can legitimately race a native replacement generation.
  Evidence: a queued pause or resume is rejected after immediate generation invalidation. `NotificationToastStack` now retries suspension synchronization whenever its immutable `entry` changes, so the latest generation receives the current surface state.

## Decision Log

- Decision: perform a hard cut from `NotificationLiveSource` plus `NotificationStore` to one `NotificationRepository`, with no forwarding compatibility components.
  Rationale: compatibility wrappers would preserve duplicate ownership and make it possible for new code to continue choosing the wrong authority.
  Date/Author: 2026-08-13 / OpenCode

- Decision: preserve `NotificationCenter` as the public UI facade and preserve current visible retention, toast, history, timeout, and sound behavior.
  Rationale: the requested change is architectural correctness; interruption throttling and transient-history policy remain separate proposed work.
  Date/Author: 2026-08-13 / OpenCode

- Decision: assign each accepted notification generation 1 and increment it synchronously on the first native property signal in a coalesced event-loop batch.
  Rationale: stale commands must become invalid immediately, before the replacement immutable record is published. Multiple related property signals should still create one replacement record and one generation.
  Date/Author: 2026-08-13 / OpenCode

- Decision: require `{uid, generation}` at every action, deferred activation, and deadline boundary.
  Rationale: UID identifies the lifecycle slot, while generation identifies the exact native content rendered or scheduled. Neither alone prevents same-UID replacement races.
  Date/Author: 2026-08-13 / OpenCode

- Decision: retain plain immutable JavaScript records and arrays as the presentation boundary, while native QObjects remain private repository session members.
  Rationale: this preserves bounded history allocation and virtualized delegate behavior while eliminating native-object duplication and leakage.
  Date/Author: 2026-08-13 / OpenCode

- Decision: derive primary-action selection and label exclusively from immutable action descriptors.
  Rationale: `primaryActionIndex` and `primaryActionLabel` duplicated information already encoded by one descriptor's `primary` flag and could diverge on close or replacement.
  Date/Author: 2026-08-13 / OpenCode

- Decision: allow exact-generation focus activation for retained closed records while requiring current live sessions for action invocation.
  Rationale: historical notifications can still focus the recorded Niri window even though their native action QObjects are gone. Rejecting all closed records made visibly clickable history rows inert.
  Date/Author: 2026-08-13 / OpenCode

- Decision: add optional guarded execution to shared finite process infrastructure.
  Rationale: validation must occur at the external side-effect boundary, not merely before queuing an asynchronously pumped command. Existing unguarded callers retain identical behavior.
  Date/Author: 2026-08-13 / OpenCode

## Outcomes & Retrospective

The source/store split is removed. One repository owns native sessions and coherent immutable publication; every stale-sensitive UI, deadline, and activation command carries generation; internal cap classification synchronizes dirty sessions first; native terminal calls detach and publish before possible synchronous closure; and primary-action state is derived rather than copied. The aggregate check passed with 109 unit tests and 45 integration scenarios, zero failures or skips. Current behavior intentionally retains resident transients in bounded history; the proposed interruption-throttling feature may change that separately.

## Context and Orientation

Before this change, `features/notifications/NotificationLiveSource.qml` owned Quickshell `Notification` QObjects, dynamic property watchers, snapshots, and native action/dismiss/expire calls. `features/notifications/NotificationStore.qml` separately owned immutable records, unread and toast state, retention, and deadlines. Both files are now deleted. `features/notifications/NotificationRepository.qml` owns both sides behind one generation-checked command boundary, while `NotificationCenter.qml` remains the narrow presentation facade.

The replacement `features/notifications/NotificationRepository.qml` will own a private session per UID. A session contains the native notification, its watcher, its generation, and whether a replacement publication is pending. The repository publishes plain records containing no QObject. `revision` is repository-wide publication state; `generation` belongs to one notification and changes only when its native content changes. Local changes such as marking read or pausing a toast preserve entry generation.

`NotificationCenter.qml` remains the resident facade used by toast and control-center presentations. `NotificationDeadlineController.qml` remains the single timer owner. `NotificationActivationController.qml` remains the asynchronous Niri command owner. Both controllers will depend on the repository and carry entry generations so delayed work cannot act on replacement content.

## Plan of Work

Create `NotificationRepository.qml` by merging source and store responsibilities around one private session map and one atomically published state object containing entries, toast UIDs, and revision. Install one watcher per native notification. On the first native change signal in a batch, increment that session's generation immediately and mark it dirty; deferred flushing snapshots all dirty current sessions once. Native close callbacks validate handle identity, detach first, then publish an inert closed record or remove it according to the current retention path.

Move complete action transactions into the repository. `invokeAction(uid, generation, actionIndex)` validates the exact current session before changing unread or toast state, captures the action and authoritative native `resident` value, and invokes without reading either QObject afterward. Nonresident action invocation removes the record and detaches before invocation because Quickshell closes it synchronously. Resident invocation retains the live record unless the sender independently closes it.

Change all presentation commands to pass the generation they rendered. Toast delegates, history cards, control-center forwarding signals, and `shell.qml`'s deferred activation must preserve `{uid, generation}`. Activation requests become objects represented by active and queued scalar fields containing UID, generation, window ID, and forget intent; current-entry validation requires all identity fields and live state. Deadline policy returns generation-bearing due operations, and repository deadline commands revalidate generation and deadline before mutating state.

Add Quickshell integration coverage with fake notification and action objects accepted through the same repository method used by `NotificationServer`. The production server is loaded conditionally so tests do not register a second desktop notification service. Preserve pure policy tests for immutable transitions and retention.

Delete `NotificationLiveSource.qml` and `NotificationStore.qml` after all consumers use the repository. Remove `NotificationPolicy.actionInvocationShouldForget()` because retention is sampled and applied inside the repository transaction. Update `MEMORY.md`, the interruption design's current-state references, and this plan's index entry.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`.

Inspect and validate incrementally with:

    ./scripts/with-qml-modules qmllint -E features/notifications/*.qml
    ./scripts/check-integration

After the hard cut, run:

    ./scripts/check
    git --git-dir="$HOME/.cfg" --work-tree="$HOME" diff --check -- .config/quickshell

The final aggregate output must include `check: lint PASS`, `0 failed, 0 skipped`, the updated `QS_INTEGRATION_RESULT: PASS` marker, and `check: PASS`.

## Validation and Acceptance

Automated acceptance requires tests proving that a native change invalidates the old generation before deferred record publication; a stale action has no read, toast, native invocation, or retention side effects; a resident action samples the live native value and remains retained; a nonresident action that closes synchronously is invoked exactly once and removed safely; dismiss and expire are idempotent; queued activation carries and validates generation; and deadline work rejects replacement generations.

All pre-existing unit and integration tests must pass. `qmllint` must report no diagnostics after the wrapper's permitted import-path banner is filtered by `scripts/check`. No Quickshell restart is permitted by the repository instructions.

## Idempotence and Recovery

All source edits are ordinary text changes and test commands are repeatable. Tests instantiate repositories with the production notification server disabled, so they do not contend for `org.freedesktop.Notifications`. If an intermediate hard-cut state does not lint, finish updating all named consumers rather than adding compatibility wrappers. Do not reset or revert unrelated worktree changes.

## Artifacts and Notes

The key stale-state invariant is:

    native property signal
      -> session.generation increments immediately
      -> old rendered command is rejected immediately
      -> one deferred immutable replacement is published

The key native-action invariant is:

    validate and capture native values
      -> publish local transaction
      -> invoke captured action
      -> never dereference native notification/action afterward

## Interfaces and Dependencies

`NotificationRepository.qml` must expose `entries`, `toastUids`, `revision`, `entryForUid(uid)`, `isCurrent(uid, generation)`, read/toast commands, generation-guarded `invokeAction`, terminal commands, retention commands, and `soundRequested`. It privately owns `NotificationServer`, native sessions, watchers, immutable record construction, and generation invalidation.

`NotificationActivationController.qml` must require `NotificationRepository repository`. Its request signature is `request(uid, generation, windowId, forgetAfterActivation)`, and every completion signal carries generation.

`NotificationDeadlineController.qml` must require `NotificationRepository repository`. Deadline policy results and terminal calls carry the observed generation and deadline.

`NotificationCenter.qml` must instantiate exactly one repository and retain its current UI-facing derived properties and label helpers. Commands gain generation parameters only where exact rendered identity is required.

Revision note: 2026-08-13 initial plan created after mapping the source/store split and resolving the hard-cut, generation, retention, testing, and native-action decisions. Updated at completion with implementation evidence, review-discovered dirty-cap/suspension/focus-dispatch races, their fixes, and final aggregate validation.
