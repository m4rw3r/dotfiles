# Notification Interruption Throttling

Status: Proposed

## Summary

Quickshell should accept notifications independently from deciding whether they may interrupt the user. Every notification continues through the bounded repository lifecycle, but a resident interruption controller decides whether a new event may create a toast, update an existing same-source toast, or play a sound.

The default policy is deliberately conservative:

- Low-urgency notifications enter the bounded local inbox without a toast or sound when they are not transient.
- Normal notifications are subject to per-application and global visual budgets.
- A visible noncritical toast is updated in place for a newer event from the same presentation source instead of adding another card.
- Sounds have a separate, stricter cooldown and honor the standard `suppress-sound` hint.
- Notifications from the exact currently focused Niri window do not interrupt unless effectively critical.
- Do Not Disturb suppresses all sounds and all noncritical toasts.
- Critical notifications bypass ordinary visual rate limits, but not explicit user rules, presentation blockers, or sound cooldowns.
- Notifications denied presentation are not replayed later. The bounded local inbox and its unread indicator are the best-effort digest.

This design throttles interruption, not protocol receipt. It introduces no additional loss of non-transient inbox records beyond the existing explicit history and live-object bounds. Transient notifications bypass the inbox regardless of `resident`; `resident` controls action-invocation lifecycle, not persistence.

## Problem

The current pipeline has sound and stack-size controls but no interruption admission policy:

1. `NotificationRepository` accepts every notification and publishes an immutable record.
2. Repository admission prepends eligible records to history.
3. Every non-reload notification is considered for toast admission.
4. Current admission keeps at most three toast UIDs and requests a sound.

The three-toast bound controls memory and geometry, but not distraction. A burst continuously replaces cards and restarts the sound child. Low urgency, focused-source context, `suppress-sound`, application frequency, and global frequency do not influence presentation.

The toast surface is also blocked while a shell overlay is active. Notifications admitted during that interval can appear only after the overlay closes, turning a temporary presentation block into delayed interruption.

The current server also advertises freedesktop persistence while retaining only a bounded local history. The protocol capability means clients may rely on retention until acknowledgement or removal; an 80-entry in-memory cap cannot provide that guarantee. Throttling makes this distinction more important because the local inbox becomes the fallback for suppressed presentation.

## Goals

- Bound how often notifications draw visual or auditory attention.
- Preserve every non-transient notification in the bounded local inbox unless the pre-existing history or live-object limit removes it.
- Keep protocol receipt, live-object tracking, replacement updates, actions, deadlines, and history grouping intact.
- Collapse same-source bursts into one toast slot.
- Make policy deterministic and testable without loading Quickshell notification or Wayland plugins.
- Provide persistent Do Not Disturb state with control-center and IPC access.
- Keep all ephemeral rate state bounded in space and lifetime.
- Never enqueue deferred work for notifications suppressed by a blocker, cooldown, or Do Not Disturb.

## Non-Goals

- Replacing the freedesktop notification protocol or filtering notifications before `NotificationServer` accepts them.
- Providing durable, acknowledgement-based notification persistence.
- Generating scheduled digests or replaying suppressed cards.
- Inferring the sender from window titles, process trees, or broad application-name matching.
- Building a general per-application settings UI in the first implementation.
- Redesigning notification actions or sender-specified deadline semantics, except for the transient and capability corrections required to keep suppression protocol-safe.
- Protecting against a hostile client at a security boundary. This is distraction control for a trusted desktop session, although state remains bounded and untrusted keys are handled safely.

## Terminology

- **Receipt**: accepting a protocol notification and creating its immutable snapshot.
- **Local inbox eligibility**: whether a snapshot may appear in bounded notification history. Non-transient notifications are eligible. Transient notifications are not, regardless of `resident`.
- **Interruption**: a toast admission, visible toast content replacement, or sound.
- **Presentation source**: the semantic group used to decide whether a new event can replace an already visible toast. This matches existing notification-history grouping.
- **Rate source**: the application-level identity used for frequency budgets. It intentionally ignores project or message group IDs so one application cannot obtain a fresh budget for every group.
- **Blocker**: state in which the toast surface cannot currently present, such as an active launcher or control-center overlay.
- **Suppression**: declining an interruption once. Suppression never creates deferred work.
- **Effective criticality**: protocol critical urgency or a local `priority` source rule.

## Protocol And Retention Contract

The local inbox is bounded, best-effort history. It is not freedesktop persistence. `NotificationServer.persistenceSupported` must be set to `false` unless Quickshell later gains durable retention that keeps every notification until acknowledgement or sender removal. The local inbox may still retain up to 80 recent non-transient entries when this advertised capability is false.

The repository must distinguish protocol-live records from local-inbox records:

- `allEntries` contains bounded live snapshots plus closed non-transient history needed by actions, deadlines, toast lookup, and protocol replacement.
- `historyEntries` contains only non-transient records and drives `NotificationCenter.entries`, grouping, unread count, and the control center.
- `entryForUid()` searches `allEntries`, so a transient toast remains actionable without entering history.
- Closing a transient notification removes its snapshot rather than converting it into history.

The bounds remain independent: at most 80 protocol-live snapshots and at most 80 local-inbox snapshots. `allEntries` is their UID-deduplicated union and therefore contains at most 160 records. Removing a still-live entry from the local inbox does not expire it; removing it from the live set does. When a live notification closes, its snapshot remains only if it is still present in the local inbox. Per-live-UID metadata records whether the inbox cap evicted that UID, so later transient-hint changes cannot disguise cap re-entry as new eligibility.

A suppressed transient notification remains protocol-live but invisible until its sender closes it, its positive/default protocol deadline expires, or the existing live-object limit evicts it. In particular, an explicit zero-timeout transient is not immediately reported as expired merely because interruption policy denied a toast. This preserves replacement and close semantics without violating the transient no-history request.

`resident` means that successfully invoking an action does not automatically remove the notification. It does not make a transient notification history-eligible. Existing retention tests and policy must be corrected accordingly before interruption throttling is accepted.

Protocol-critical notifications do not receive an automatic notification deadline, even when the sender supplies a positive timeout. The sender can still close or replace them. This corrects the current deadline behavior to follow the specification's critical-urgency recommendation. A local `priority` rule changes interruption admission only; it does not change the protocol deadline of an originally low or normal notification.

The 80-entry local inbox can still discard an unread record during a sufficiently large burst. The design promises that throttling itself does not cause additional inbox loss; it does not promise a complete durable digest. If complete retention is required later, it needs an on-disk acknowledgement model rather than a larger in-memory cap.

## User-Visible Policy

### Default Matrix

| Event | Toast | Sound | Local inbox |
| --- | --- | --- | --- |
| Low urgency | Suppressed | Suppressed | Retained |
| Normal urgency | Rate-limited | Rate-limited | Retained |
| Critical urgency | Admitted unless hard-blocked | Cooldown-limited | Retained |
| Reload generation | No new interruption | Suppressed | Existing behavior |
| Protocol replacement | Existing card updates atomically; hidden critical escalation may create a card | Hidden critical escalation only | Existing membership updated in place |
| Exact originating window focused | Suppressed unless critical | Suppressed | Retained |
| Do Not Disturb | Critical only | Suppressed | Retained |
| Toast surface blocked | Suppressed | Suppressed | Retained |
| `suppress-sound` hint | Unchanged | Suppressed | Unchanged |
| Nonresident transient | Policy-dependent toast | Policy-dependent | Not persisted |
| Resident transient | Policy-dependent toast | Policy-dependent | Not persisted |

“Retained” in this table always means subject to the existing 80-entry local inbox cap. A transient event denied a toast remains bounded protocol-live state, but never appears in the inbox.

### Default Limits

- Maximum visible toast cards remains three.
- A rate source may create one new normal toast every 20 seconds.
- At most three new normal toast cards may be admitted in any rolling 30-second window.
- A newer event with the same presentation source may replace its visible card without consuming another global card admission, but no more than once every two seconds.
- Any sound uses one global last-sound timestamp: normal requires five elapsed seconds and critical requires two.
- Critical visual admission bypasses the normal per-source and global card limits.

These values are policy properties, not literals distributed through the repository or UI. They are initial defaults to be tuned from actual use without changing pipeline structure.

### Same-Source Bursts

The first admitted normal event creates a card. A newer normal event with the same presentation source replaces the UID occupying that card's position rather than adding another card. The local inbox still contains both snapshots when both are non-transient.

Replacement admission has a two-second minimum interval measured from initial card admission or the last visible update. Events inside that interval enter the local inbox when eligible but do not change the card. There is no trailing timer: if no later event arrives after the interval, the visible card remains unchanged. This is intentional because a delayed “latest” update would itself be another interruption.

Only noncritical cards coalesce. A critical event always receives a separate card slot and may displace the oldest noncritical card when the three-card stack is full. A normal event never replaces or displaces a visible critical card merely because the presentation keys match. When all slots are critical, a newer critical event displaces the oldest card from presentation only; the displaced non-transient notification remains in the inbox.

Protocol replacement is different from presentation replacement. A freedesktop `replaces_id` update changes one tracked notification atomically and follows the repository's deferred replacement-publication path. Interruption policy governs whether a hidden update may acquire a card, but never prevents an already visible notification from updating in place:

- An update always replaces the protocol-live snapshot. Inbox membership follows an explicit transition:
- Non-transient to non-transient updates content in place only if the UID is already a member, preserving its position; a UID evicted by the inbox cap never re-enters through replacement.
- Non-transient to transient removes the UID from the inbox atomically with the update.
- Transient to non-transient makes the UID newly eligible and inserts it by its unchanged `receivedAt` only if that live UID has never been inbox-cap-evicted; normal inbox pruning then applies.
- Transient to transient remains outside the inbox.
- A visible update always changes the existing card atomically without entry animation, card insertion, or sound. Its slot metadata migrates to the new presentation key and current effective criticality.
- Visible noncritical-to-critical and critical-to-noncritical updates use the same slot. The latter stops receiving critical styling and follows the replacement's current protocol deadline; it does not acquire a second normal card.
- Do Not Disturb, blockers, focused-origin suppression, and runtime source-rule changes do not remove or freeze an already admitted card. If it is suspended by the surface, the update remains suspended with it.
- A hidden update stays hidden unless previous effective criticality was false and current effective criticality is true. That escalation follows the same policy as a new critical event: `quiet` and an active presentation blocker suppress the card, while Do Not Disturb and exact focused-origin context still admit it visually but suppress sound. If otherwise admitted, it may play one cooldown-admitted critical sound.
- A hidden update that remains critical does not repeatedly acquire a card or replay sound. Repeated normal updates also remain hidden. A client therefore cannot evade new-card or sound budgets with `replaces_id`.

When a visible update changes presentation key and creates two visible noncritical slots with the same key, the protocol-updated slot wins and the older slot is removed after the atomic content update. Critical slots are never coalesced. Old key timestamps may remain until bounded stale-state cleanup.

### Do Not Disturb

Do Not Disturb is persistent user intent. It has these semantics:

- Normal and low toasts are suppressed.
- All notification sounds are suppressed.
- Critical toasts remain visible unless the source has an explicit `quiet` rule or the surface is blocked.
- Existing visible cards are not destroyed when Do Not Disturb is enabled. Their current deadlines continue normally.
- Disabling Do Not Disturb does not reconsider notifications received while it was enabled.

The control center must state that critical alerts remain enabled. This avoids presenting Do Not Disturb as an absolute silence mode when the policy intentionally preserves critical visual warnings.

### Focus Suppression

A normal notification is suppressed only when its bounded `x-niri-window-id` hint exactly equals Niri's current focused window ID after both are normalized to a positive safe-integer decimal string. Desktop-entry, application name, PID, and title are not sufficient evidence: another window from the same application may legitimately need attention.

The shared Niri observer must publish `""` when focus is unknown or cleared, including a `WindowFocusChanged` event with a null ID. A stale focused ID must never suppress a later notification. Invalid, nonpositive, or unsafe IDs normalize to `""` on both sides and disable focus suppression.

Focus is evaluated only at admission. A later focus change does not retroactively mark a notification read or dismiss its toast.

### Local Source Rules

The interruption controller exposes a configuration-owned rule list keyed by rate source. The initial implementation supports three modes:

- `quiet`: never toast or sound, including for protocol-critical events. Non-transient events still enter the bounded inbox; transient events remain invisible protocol-live state.
- `silent`: apply normal toast policy but never play sound.
- `priority`: treat low and normal events as critical for visual admission; sound remains cooldown-limited and is still disabled by Do Not Disturb or `suppress-sound`.

No source rules are seeded by default. Explicit `quiet` is the highest-priority user decision so an application cannot defeat it by marking every event critical.

Rules are an ordered, configuration-owned array of `{ desktopEntry, appName, mode }` records. Exactly one nonempty selector is allowed, selectors use trimmed exact matching against the bounded snapshot, and `mode` must be `quiet`, `silent`, or `priority`. Invalid rules are ignored with one configuration warning; for duplicate matches, the first valid rule wins. A runtime rule change affects future admission only and does not remove existing cards.

`priority` promotes visual admission only. Original low urgency remains silent; original normal urgency uses the normal five-second sound cooldown. Only protocol-critical urgency uses the two-second critical sound cooldown.

## Identity

Presentation and rate identity serve different purposes and must not be conflated.

### Presentation Key

The presentation key uses the same canonical identity as notification history:

1. Valid `x-quickshell-group` category metadata.
2. Desktop entry.
3. Application name.
4. Bounded fallback based on icon and summary.

This allows multiple notifications for one explicit project or conversation to share one visible card while preserving the current history grouping.

### Rate Key

The rate key is deliberately broader:

1. Desktop entry.
2. Application name.
3. A single `unknown` bucket.

It never includes icon, summary text, or custom notification-group metadata. Otherwise ordinary content churn would allocate a new budget. A sender without a desktop entry can still vary `appName`; this is unavoidable without authenticated sender identity. The global rolling budget remains the hard bound on normal interruptions even when per-source identity is unstable.

Identity helpers remain canonical. The implementation should extend or extract the existing presentation identity logic rather than copy it into the interruption controller.

## Architecture

The resulting flow is:

```text
NotificationServer
  -> NotificationRepository
       native lifecycle + immutable records + generation-safe commands
       prepare immutable candidate
       -> NotificationInterruptionController.decide()
            NotificationInterruptionPolicy.js
       -> enqueue, replace, or suppress toast
       -> independently request or suppress sound
       -> publish protocol-live and inbox views atomically
       -> enforce existing live/history limits
  -> NotificationDeadlineController
  -> history and toast presentations
```

### `NotificationInterruptionPolicy.js`

This is a pure policy module. It receives only plain values and returns a plain immutable decision. It owns:

- Urgency, Do Not Disturb, focus, blocker, hint, and source-rule precedence.
- New-card and same-source replacement eligibility.
- Sound eligibility.
- Stable reason codes.
- Timestamp-window helpers.

It does not import Quickshell services, call `Date.now()`, mutate rate state, inspect repository objects, or start timers.

### `NotificationInterruptionController.qml`

This resident controller owns mutable interruption state:

- Persistent Do Not Disturb intent.
- Configured source rules.
- Per-rate-source last new-card admission.
- Per-presentation-source last visible-card admission or replacement.
- The bounded rolling global card-admission window.
- One global last-sound time.
- Runtime diagnostics and suppression counters.

It derives context from properties supplied by `shell.qml`:

- `presentationBlocked`
- `focusedWindowId`

Production samples `Date.now()` once and calls the synchronous public operation. Tests call the timestamp-explicit variant directly. Both receive one operation record so new and protocol-replacement paths cannot accidentally share incomplete inputs:

```qml
function decide(operation: var): var
function decideAt(operation: var, now: real): var
```

The operation record is:

```js
{
  kind: "new" | "update",
  entry,
  previousEntry: null,
  presentationKey,
  previousPresentationKey: "",
  rateKey,
  visibleToasts: []
}
```

`previousEntry` and `previousPresentationKey` are required for `update` and absent for `new`. `visibleToasts` is a plain bounded array of `{ uid, presentationKey, effectiveCritical, admittedAt }` records derived from the repository's at-most-three toast slots. Passing the complete bounded set removes ambiguous singular state during key migration and collisions.

The return record is:

```js
{
  toast: "enqueue" | "replace" | "update" | "remove" | "suppress",
  replaceUid: 0,
  sound: false,
  toastReason: "normal-admitted",
  soundReason: "sound-cooldown",
  presentationKey: "desktop:org.example.App"
}
```

The controller updates its budgets atomically before returning an admitted decision. Notification callbacks execute serially on the QML event loop, so no lock or asynchronous reservation is required.

### `NotificationRepository.qml`

Records gain one plain boolean field, and Niri IDs are recorded only after safe normalization:

```qml
suppressSound: booleanHint(notification.hints, "suppress-sound")
niriWindowId: positiveSafeIntegerString(notification.hints["x-niri-window-id"])
```

The watcher schedules synchronization when hints change, as it already does. The field contains no QObject reference and preserves the immutable-snapshot boundary.

The repository remains the only owner of toast presentation state. Internally it replaces the UID-only list with at most three immutable slot records shaped as `{ uid, presentationKey, effectiveCritical, admittedAt }`; the existing public `toastUids` remains a derived UID array for the deadline controller and toast stack. A visible protocol update intentionally refreshes slot criticality from the replacement content. Unrelated runtime rule changes do not retroactively reclassify existing cards.

The repository gains a required interruption controller and separates the current combined operation into these concerns:

- `enqueueToast(uid)` inserts a new card and enforces `maxToasts`.
- `replaceToast(oldUid, newUid)` preserves the existing card position while changing its UID.
- `updateToast(uid, metadata)` publishes an atomic, animation-free same-UID protocol update and any key migration.
- `removeToast(uid)` removes an older colliding noncritical card after key migration.
- `soundRequested()` is emitted only when the decision independently admits sound.

`accept()` prepares the immutable candidate, consults interruption policy, then publishes protocol-live and eligible inbox state before applying card and sound effects in the same event-loop turn. This ensures a denied visual event remains visible in the local inbox when eligible and contributes to unread counts without exposing an intermediate toast whose decision is not known.

Deferred replacement publication follows the protocol-replacement and inbox-membership tables above. Visible updates always publish atomically in place. Hidden updates consult interruption policy only for false-to-true effective-critical escalation.

After applying the decision, the repository runs its live and local-inbox limits. Card displacement never by itself expires a transient protocol notification. A transient record remains in bounded `allEntries` until sender closure, its own deadline, explicit user dismissal, or live-limit eviction.

Toast admission must no longer request sound unconditionally.

`NotificationDeadlineController` schedules over `repository.allEntries`, not the history-only `entries` view, so invisible transient notifications still reach their positive or default protocol deadlines.

Every publication affecting `allEntries`, inbox entries, or toast slots increments the repository's general `revision`. `NotificationDeadlineController` reschedules from that revision even when a hidden transient update changes no inbox or toast state. Presentation consumers may receive broader revision signals, but existing keyed reconciliation makes equivalent inbox payloads no-ops.

### `NotificationCenter.qml`

The center composes the new controller and exposes narrow state and commands:

```qml
readonly property bool doNotDisturb
readonly property int suppressedToastCount
readonly property int suppressedSoundCount
property bool presentationBlocked
property string focusedWindowId
function setDoNotDisturb(enabled: bool): void
function toggleDoNotDisturb(): bool
```

The center additionally exposes `markRead(uid, generation)` for viewport acknowledgement. Existing action and presentation APIs otherwise remain unchanged. Activation and Niri-focus IDs change from QML `int` to normalized decimal `string` throughout `NotificationCenter` and `NotificationActivationController`; command arguments use the string directly, avoiding signed-32-bit truncation.

### `shell.qml`

The shell supplies context and uses one shared blocker predicate for both admission and surface mapping:

```qml
readonly property bool notificationPresentationBlocked: activeOverlay !== ""
```

`NotificationCenter.presentationBlocked` and `NotificationToastSurface.blocked` bind to this same property. Admission is synchronous with the blocker state. If the blocker activates after admission, the card was already admitted and follows the existing suspend/resume lifecycle; the guarantee is no queued backlog for events received while already blocked, not that every admitted card must become visible immediately.

The exact focused window ID comes from the existing resident Niri state rather than a new subprocess or socket. `NiriOverviewController` must clear and normalize focus as described above. If focus state is unavailable, the ID is `""` and focus suppression is conservatively disabled.

## Decision Precedence

For every newly accepted, non-reload notification:

1. Prepare its immutable snapshot.
2. Resolve presentation key, rate key, and source rule.
3. If the source rule is `quiet`, suppress toast and sound.
4. If presentation is blocked, suppress toast and sound.
5. Compute effective criticality from protocol urgency and `priority` rule.
6. If Do Not Disturb is active, admit only an effectively critical toast and suppress sound.
7. If urgency is low and the source is not `priority`, suppress toast and sound.
8. If the exact originating window is focused and the event is not effectively critical, suppress toast and sound.
9. If the event is effectively critical, enqueue an independent critical card; never replace a critical card with normal content.
10. If a noncritical toast with the same presentation key is visible, apply the replacement interval. An admitted replacement does not consume a new-card budget.
11. If no same-source card exists and all three slots are critical, suppress a normal card without reserving any budget. Otherwise a normal enqueue may displace only the oldest noncritical slot.
12. Apply the per-rate-source and global new-card budgets.
13. Evaluate sound using `suppressSound`, `silent`, Do Not Disturb, focus, original protocol urgency, toast admission, and the shared global cooldown timestamp.
14. Publish protocol-live and eligible local-inbox state, then apply toast and sound decisions and run existing bounds.

A normal event denied a toast cannot play sound. A critical event can play a cooldown-admitted sound when its independent card is admitted or when a protocol replacement escalates a hidden notification to critical. No event can play sound under a presentation blocker, Do Not Disturb, exact focused-origin context, `quiet`, `silent`, or `suppress-sound`, even when critical visual admission remains allowed.

Protocol replacement follows the dedicated state transitions in “Same-Source Bursts” rather than blindly repeating this new-notification sequence.

## Time And State Bounds

`decide()` samples `Date.now()` once and delegates to `decideAt()`. The pure policy and tests always receive the explicit timestamp.

Ephemeral state is not persisted. On configuration reload, carried notifications are marked `lastGeneration` and do not replay interruption, so retaining old rate windows is unnecessary.

State bounds are:

- At most three timestamps in the global normal-card rolling window.
- At most 128 rate-source records.
- At most 128 presentation-admission records.
- Source records older than ten minutes are removed during admission.
- When a map exceeds its cap, least-recently-observed records are removed first.
- Only the Do Not Disturb boolean is persisted.

If wall-clock time moves backwards, all ephemeral windows are cleared before evaluating the current event. A large forward jump naturally expires old records. This favors an occasional extra interruption over indefinite suppression.

Clock recovery treats every future-valued visible-slot `admittedAt` as already outside the replacement interval, for example by normalizing it to `now - replacementIntervalMs`. A future timestamp must neither continue nor restart a cooldown after controller state has been reset.

Untrusted source keys must not be assigned directly into ordinary object prototypes. Use `Map`, null-prototype dictionaries, or a fixed encoding with own-property checks. Tests include keys such as `__proto__` and `constructor`.

## Existing Toasts And Blockers

Cards admitted before a blocker activates retain the current suspension behavior and resume with their remaining deadline. New notifications received while blocked are suppressed at admission and are never added to the suspended stack.

This distinction avoids changing an already observed card's lifecycle while preventing a hidden backlog from appearing when the launcher or control center closes.

Opening history continues to pause or hide the toast surface according to existing shell behavior. The current broad 350-millisecond `markAllRead()` behavior is not an adequate acknowledgement model for a suppressed-notification digest because it marks collapsed and offscreen records read. Before relying on unread state for throttling UX, replace it with viewport-based acknowledgement through `NotificationCenter.markRead(uid, generation)`.

Each visible notification-card delegate owns one nonrepeating 350-millisecond timer. It runs only while the popover is visible, the delegate is loaded, no ancestor group is collapsed, and its viewport intersection height is at least `min(card.height, viewport.height) - 1`. This admits a card taller than the viewport once it fills the viewport while still rejecting a clipped edge sliver. Losing any condition stops and resets the timer. On trigger it calls `markRead(uid, generation)`; the immutable repository update makes later calls idempotent without acknowledging replacement content. Delegate destruction, model movement, branch replacement, group collapse, and popover close therefore cannot acknowledge an offscreen record. The existing `markAllRead()` method remains available only for the explicit user action, not automatic popover opening. Interruption suppression itself never marks an entry read.

## Control-Center UX

The notification popover header becomes the Do Not Disturb control:

- Enabled notifications: `bell` icon and normal subtitle.
- Do Not Disturb: `bell-off` icon and subtitle `Critical alerts only`.
- The header status action toggles persistent state.
- The notification summary tile uses `bell-off` while Do Not Disturb is active, while preserving unread and critical badges.

No suppressed-count badge is shown. Unread count already communicates pending attention, and exposing the implementation counter would encourage checking behavior rather than reduce distraction.

## IPC

Add a `notifications` IPC target:

```text
qs ipc call notifications dnd
qs ipc call notifications setDnd true
qs ipc call notifications toggleDnd
qs ipc call notifications status
```

`dnd` returns the current boolean. `setDnd` accepts only case-insensitive `true` or `false`, rejects any other string without changing state, and returns the resulting boolean. `toggleDnd` toggles and returns it. `status` returns compact JSON containing Do Not Disturb state, current ephemeral source-state sizes, and suppression counters; it contains no notification text. Integration tests lock down method names, accepted values, return types, and invalid-input behavior.

No IPC method releases queued notifications because suppressed interruptions are never queued.

## Observability

The controller keeps nonpersistent counters for:

- Toasts enqueued.
- Toasts replaced.
- Toasts suppressed.
- Sounds admitted.
- Sounds suppressed.
- Suppressions by stable reason code.

These counters are exposed through diagnostic IPC only. Normal suppression does not log, because notification bursts would turn logging into another unbounded side effect. Invalid controller input or impossible decisions may emit one warning through the existing shell logging mechanism.

Reason codes are stable test and diagnostic values, not user-facing prose. Initial codes include:

```text
quiet-source
presentation-blocked
do-not-disturb
low-urgency
focused-origin
source-cooldown
global-budget
replacement-cooldown
suppress-sound-hint
silent-source
sound-cooldown
normal-admitted
critical-admitted
same-source-replaced
```

## Testing

### Pure Policy Tests

Add `tests/tst_notification_interruption_policy.qml` covering:

- Low, normal, and critical urgency.
- `quiet`, `silent`, and `priority` rules, invalid rules, duplicates, and runtime changes.
- Do Not Disturb and presentation blockers.
- Exact focused-window match, mismatch, missing hint, unavailable focus state, unsafe IDs, string/number normalization, and null focus events.
- New-card, global-window, per-rate-source, and replacement cooldown boundaries.
- Shared normal and critical sound cooldown boundaries and cross-urgency ordering.
- `priority` low remains silent, `priority` normal uses normal sound policy, and protocol critical uses critical sound policy.
- `suppress-sound` precedence.
- Protocol criticality unable to bypass `quiet`.
- Protocol replacement flooding; visible normal-to-critical and critical-to-normal atomic updates; hidden-to-critical escalation under normal, DND, blocker, focused-origin, and `quiet` contexts; key migration; and key collision.
- Protocol replacement transitions among transient and non-transient inbox eligibility, including no cap-evicted re-entry.
- Critical cards never coalesced or replaced by normal cards.
- Stable reason codes.
- Backward clock movement.
- Prototype-like and maximum-length source keys.

### Controller Tests

Add a plugin-independent controller test covering:

- Atomic budget reservation.
- Three admissions followed by global suppression in a rolling window.
- Same-source replacement without global budget consumption.
- Initial enqueue seeding the replacement timestamp.
- A normal admission never displaces an all-critical stack or reserves budgets when no slot is available.
- Bounded and stale source-state cleanup.
- Backward-clock recovery resets both controller windows and future slot admission timestamps.
- Persistent state adapter behavior without persisting ephemeral budgets.
- No timer or deferred admission after suppression.

### Repository Tests

Extend repository policy or integration coverage to prove:

- Every non-transient accepted entry enters the bounded local inbox even when toast is suppressed.
- More than 80 suppressed unread records exercise and document the existing best-effort eviction boundary without advertising freedesktop persistence.
- Replacing a toast UID preserves stack position and eligible inbox entries.
- Transient and resident-transient snapshots never enter local history, remain actionable while protocol-live, and use correct sender-visible close reasons.
- Card replacement or eviction alone does not expire a transient protocol notification.
- Sound is emitted only for a decision with `sound: true`.
- Replacement updates consume only their defined presentation/escalation budgets; reload generations consume none.
- Inbox-evicted UIDs never re-enter or reorder history through protocol replacement.
- Deadline scheduling includes invisible transients from `allEntries`.
- Hidden transient-only changes advance the repository revision and reschedule deadlines.
- Toast and history caps remain unchanged.
- Viewport-based acknowledgement does not mark collapsed or offscreen records read and can acknowledge a card taller than the viewport.
- Normalized large Niri IDs remain exact through both focus suppression and activation commands.

### Integration And Manual Acceptance

Run `./scripts/check`, then exercise the live shell without restarting it:

1. Send four normal notifications from four application identities inside 30 seconds. Three may create cards; the fourth appears only in history.
2. Send a rapid same-source burst. The stack uses one slot, visible replacement respects its interval, all non-transient entries appear in grouped history within the bounded inbox, and sound does not overlap.
3. Send low urgency. If non-transient, it appears only in the bounded inbox.
4. Enable Do Not Disturb, send normal and critical notifications, and confirm only critical creates a silent toast.
5. Disable Do Not Disturb and confirm suppressed normal notifications do not replay.
6. Open the launcher or control center, send a notification, close the overlay, and confirm no newly received toast appears afterward.
7. Send a notification with `suppress-sound` and confirm visual policy is unchanged but no `pw-play` child starts.
8. Send a notification whose `x-niri-window-id` exactly matches the focused window and confirm normal presentation is suppressed.
9. Exercise rapid protocol replacement, hidden normal-to-critical escalation, category/key migration, and critical-to-normal updates; confirm no budget bypass, stale card, inherited critical slot, or repeated sound.
10. Send transient and resident-transient notifications, suppress their presentation, update and close them through the sender, and confirm neither enters history and close reasons remain correct.
11. Open a long notification history and confirm only continuously visible rows become read; collapsed and offscreen entries remain unread.
12. Inspect the journal for warnings and use `notifications status` to confirm bounded state sizes.

## Rollout

The implementation should be introduced with defaults enabled because the current behavior has no user-authored interruption settings to preserve. The persistent Do Not Disturb key starts as `false`.

Rollout is successful when automated tests pass and a real notification burst demonstrates reduced cards and sounds without throttling-specific loss from the bounded non-transient inbox. Default intervals should be tuned only after that behavior is observed. Architectural changes are not required for tuning.

If live testing finds a sender with unreliable urgency, configure a local source rule rather than weakening global critical handling. A sender without a stable desktop entry can evade its per-source cooldown by changing application names, but cannot exceed the global normal-card budget or global sound cooldown.

## Rejected Alternatives

### Drop Notifications Before Tracking

Rejected because it loses local inbox records, actions, replacement ownership, and close semantics. It conflates protocol receipt with interruption.

### Use Only The Three-Toast Stack Limit

Rejected because eviction bounds memory but allows continuous visual churn and repeated sound.

### Queue Suppressed Notifications For Later

Rejected because closing Do Not Disturb or a shell overlay would produce a delayed burst. The bounded inbox and unread summary are a lower-distraction, best-effort digest.

### Debounce Into A Delayed “Latest” Toast

Rejected because every debounce eventually produces an interruption, including after the event has ceased to matter. Same-source replacement is admitted only when an event arrives outside the replacement interval.

### Rate-Limit By History Group

Rejected because one application can create arbitrary conversation, project, category, or summary keys and evade throttling. Group identity is appropriate for replacing one visible card, not for allocating interruption budget.

### Infer Focus By Desktop Entry

Rejected because the focused window may be unrelated to another window from the same application. Only the exact Niri window ID is sufficiently precise.

### Let Critical Bypass Every Rule

Rejected because clients choose their own urgency and noisy applications sometimes overuse critical. Critical bypasses ordinary rate limits, but explicit `quiet`, blockers, and sound controls remain authoritative.

### Persist Rate-Limit State

Rejected because reload-carried notifications already have explicit replay suppression, rate windows are short, and persistent timestamp state creates clock and recovery edge cases without meaningful user benefit.

## Sources

- [`NotificationCenter.qml`](NotificationCenter.qml)
- [`NotificationRepository.qml`](NotificationRepository.qml)
- [`NotificationToastSurface.qml`](NotificationToastSurface.qml)
- [`NotificationToastStack.qml`](NotificationToastStack.qml)
- [`NotificationPresentationPolicy.js`](policies/NotificationPresentationPolicy.js)
- [Quickshell 0.3.0 `NotificationServer`](https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell.Services.Notifications/NotificationServer/)
- [Quickshell 0.3.0 `Notification`](https://quickshell.outfoxxed.me/docs/v0.3.0/types/Quickshell.Services.Notifications/Notification/)
- [Desktop Notifications Specification 1.3: urgency](https://specifications.freedesktop.org/notification-spec/latest/urgency-levels.html)
- [Desktop Notifications Specification 1.3: hints](https://specifications.freedesktop.org/notification-spec/latest/hints.html)
- [Desktop Notifications Specification 1.3: D-Bus protocol](https://specifications.freedesktop.org/notification-spec/latest/protocol.html)
