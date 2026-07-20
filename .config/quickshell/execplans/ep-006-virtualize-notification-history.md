# Virtualize notification history without losing interaction state

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, opening notification history will create only the notification-group delegates near the visible viewport instead of constructing the entire bounded history. Each top-level group will instantiate either its single-notification card or its multi-notification group section, never both.

Users must retain every current capability: grouping, unread and critical styling, group expansion, per-notification dismissal, group clearing, focus or primary activation, direct and overflow actions, content images, app icons, age labels, scrolling, and Clear All. Expansion state must survive ordinary delegate destruction and recreation. Initial implementation deliberately disables `ListView` item reuse because the current expanded-group height animation is unsafe when one delegate object is rebound to a different row.

The behavior is visible by filling history with many notifications, opening the notification popover, scrolling smoothly, expanding groups, invoking actions, viewing images, and confirming that state survives scrolling away and back.

## Progress

- [x] (2026-07-14 18:45Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, `.config/opencode/skills/execplans/SKILL.md`, the notification service, grouping schema, control-center state ownership, complete notification popover, toast presentation, image component, existing policy tests, and current IPC surfaces.
- [x] (2026-07-14 18:45Z) Resolved the architecture: retain groups as top-level rows, replace `Flickable` plus `Column` plus `Repeater` with a variable-height `ListView`, use a branch `Loader`, and move every mutable delegate state into `ControlCenter`.
- [x] (2026-07-20 07:16Z) Confirmed the current baseline: 22 tests pass, 5 Quickshell-plugin-dependent tests skip, and no tests fail.
- [x] (2026-07-20 07:18Z) Added deterministic branch-selection and persistent-state pruning helpers; the dedicated suite passes all 7 tests.
- [x] (2026-07-20 07:21Z) Moved overflow-action expansion state out of `NotificationInboxCard`; state is now UID-keyed in `ControlCenter`, revision-pruned, and the intermediate QML lint is clean.
- [x] (2026-07-20 07:32Z) Replaced the top-level repeater with a variable-height `ListView`, one branch `Loader`, one-viewport cache, disabled reuse, and generation-guarded numeric scroll restoration.
- [x] (2026-07-20 07:32Z) Verified a 35-group live fixture: 6 to 8 viewport-near delegates, exclusive branch counts, group and action expansion, offscreen action-state survival, live `archive` invocation, incoming and removal resets, and Clear All clamping.
- [x] (2026-07-20 07:32Z) Ran final lint, `diff --check`, dedicated tests, and the full suite: 29 passed, 0 failed, and the same 5 Quickshell-plugin-dependent skips.
- [ ] Capture a clean before/after memory comparison at a future natural service start. Supporting same-process snapshots were captured, but repeated live reloads make them unsuitable as clean allocation evidence.

## Surprises & Discoveries

- Observation: notification history is bounded, but the current viewport constructs every group.
  Evidence: `.config/quickshell/NotificationCenter.qml` limits persistent history with `maxHistoryEntries: 80`; `.config/quickshell/controlcenter/NotificationsPopover.qml` uses `Flickable`, `Column`, and a `Repeater` over every `groupedEntries` element.

- Observation: every top-level group currently constructs both possible visual branches.
  Evidence: the current repeater delegate in `.config/quickshell/controlcenter/NotificationsPopover.qml` contains both `NotificationInboxCard` and `NotificationGroupSection`, choosing with `visible` while setting height from the applicable branch.

- Observation: group expansion state is already correctly owned outside delegates.
  Evidence: `.config/quickshell/ControlCenter.qml` stores `expandedNotificationGroups`, prunes it in `syncExpandedNotificationGroups()`, and exposes `isNotificationGroupExpanded()` and `toggleNotificationGroup()`.

- Observation: overflow-action expansion state is currently delegate-local and would be lost when a virtualized row is destroyed and recreated.
  Evidence: `NotificationInboxCard` in `.config/quickshell/controlcenter/NotificationsPopover.qml` declares `property bool actionsExpanded: false`. A virtualized delegate cannot be the source of truth for this state even when item reuse is disabled.

- Observation: notification groups and cards have variable height.
  Evidence: body text wraps, images add up to 160 pixels, overflow actions add buttons, and expanded groups animate an inner item's height to the combined card height.

- Observation: notification action data is live-only.
  Evidence: `.config/quickshell/NotificationCenter.qml` function `actionDescriptors()` reads `entry.notification.actions` only while `entry.live` is true. Virtualization must retain the original entry object and invoke `NotificationCenter.invokeAction()`, not snapshot or clone action methods.

- Observation: content images are already bounded and non-caching.
  Evidence: `.config/quickshell/ui/patterns/NotificationContentImage.qml` uses asynchronous loading, `cache: false`, a 192 by 108 source request, and a bounded display height.

- Observation: a fixed delegate height is not acceptable.
  Evidence: single cards, group headers, expanded groups, bodies, images, and action stacks all have materially different implicit heights.

- Observation: the current expanded group has a `Behavior on height`, so a reused delegate can carry an in-flight animation into a different model row.
  Evidence: `NotificationGroupSection` in `.config/quickshell/controlcenter/NotificationsPopover.qml` animates the expanded cards container. This makes `reuseItems: true` unsafe until animation reset and rebinding are separately proved.

- Observation: `groupedEntries` is a newly derived JavaScript array after entry and read-state revisions, so a view can receive a model reset while the user is scrolled.
  Evidence: `.config/quickshell/NotificationCenter.qml` binds `groupedEntries: buildGroups(entries)` and increments `revision` from `setEntries()`. Incoming notifications, read-state changes, dismissals, and removals all replace `entries`.

- Observation: variable-height `ListView.contentHeight` remained position-dependent for every permitted cache candidate, but one viewport had the smallest observed drift.
  Evidence: with 35 top-level groups and a 329-pixel viewport, zero cache reported 4648 pixels at the top and 3912 in the middle, half a viewport reported 4472 and 3912, and one viewport reported 4295 and 3912. Repeated stationary samples were identical. The one-viewport candidate instantiated only 6 to 8 delegates.

- Observation: `ListView.originY` changes as variable-height delegates are measured and discarded, so zero is not always the valid top bound.
  Evidence: traversal samples reported nonzero and negative origins while `contentY === originY` still represented the top. The scroll indicators and restoration bounds therefore use `originY` explicitly.

- Observation: numeric offset restoration remained stable despite estimated height and origin changes.
  Evidence: an incoming top-level group preserved `contentY: 1599` exactly while model count changed from 34 to 35; removing a group above the viewport preserved `contentY: 2071` while model count changed from 35 to 34; Clear All clamped `contentY` from 3579 to 0.

- Observation: runtime delegate destruction no longer loses overflow-action state.
  Evidence: action UID 54 remained in `expandedNotificationActions` after scrolling from top to bottom and back while its delegate count and branch set changed. Re-expanding the containing group rendered Less and Archive, and invoking Archive wrote `archive` to `/tmp/qs-notification-action` and removed the state key.

- Observation: rapid final edits were coalesced before the running instance consumed the diagnostic-removal generation.
  Evidence: the source tree no longer contained diagnostic IPC, but the live handler briefly still returned `{}`. A transient whitespace edit triggered the normal watcher; the final reload logged `Configuration Loaded` at `shell.qml:140`, and the diagnostic call then returned `Function not found` without restarting Quickshell.

## Decision Log

- Decision: use `ListView` for top-level notification groups and retain the existing inner `Repeater` only inside an expanded group.
  Rationale: this virtualizes the common group list without introducing nested scrolling or flattening group semantics. Offscreen expanded groups are destroyed, while their expansion state remains in `ControlCenter`.
  Date/Author: 2026-07-14 / OpenCode

- Decision: use one `Loader` per visible top-level row to select a single-card branch or grouped-section branch.
  Rationale: `visible` is not lifecycle control. A loader guarantees that only the applicable branch exists.
  Date/Author: 2026-07-14 / OpenCode

- Decision: store per-entry overflow-action expansion in `ControlCenter.expandedNotificationActions`.
  Rationale: `ListView.reuseItems` permits delegates to be pooled and rebound to different model rows. Mutable state keyed by notification UID must outlive and remain independent of delegate instances.
  Date/Author: 2026-07-14 / OpenCode

- Decision: keep group expansion keyed by the current semantic `group.key` and action expansion keyed by `entry.uid`.
  Rationale: `group.key` represents the current source identity derived by `NotificationCenter.sourceKey()`, not an immutable lifetime identifier. If application metadata changes that key, pruning intentionally removes the old key and the renamed group returns collapsed. Each tracked notification UID uniquely identifies one current history entry.
  Date/Author: 2026-07-14 / OpenCode

- Decision: prune both persistent state maps whenever notification revision changes.
  Rationale: dismissed entries and removed groups must not leave unbounded state records.
  Date/Author: 2026-07-14 / OpenCode

- Decision: set `ListView.reuseItems: false` for the initial implementation and still remove all row-local mutable semantic state.
  Rationale: ordinary virtualization still destroys offscreen delegates. Disabling reuse prevents an in-flight expanded-height `Behavior` from contaminating a different row. Reuse is a separate future optimization that requires animation-reset evidence.
  Date/Author: 2026-07-14 / OpenCode

- Decision: preserve the current `NotificationCenter` entry, grouping, action, image, and lifecycle interfaces.
  Rationale: this is a presentation allocation change, not a notification protocol or retention-policy change.
  Date/Author: 2026-07-14 / OpenCode

- Decision: seed the populated viewport with one minimum row height and then cap it by `notificationViewportMaxHeight`.
  Rationale: binding an initially zero-height virtual view directly to `contentHeight` can prevent first-delegate creation. A minimum row lets the view instantiate and measure enough delegates; small histories remain compact while large histories stop growing at the existing maximum.
  Date/Author: 2026-07-14 / OpenCode

- Decision: choose `cacheBuffer` by a variable-height prototype rather than hardcode zero.
  Rationale: `ListView.contentHeight` is estimated from instantiated variable-height delegates. A small cache saves memory, while a buffer of up to one viewport may materially stabilize content-height and scrollbar estimates. The plan defines evidence and an upper bound instead of guessing.
  Date/Author: 2026-07-14 / OpenCode

- Decision: drive the view from a local `historyGroups` snapshot and preserve numeric `contentY` across model replacement.
  Rationale: assigning a new JavaScript array can reset view position. Capturing the last stable pixel offset, replacing the model, and restoring that number after layout with bounds clamping gives deterministic behavior for read revisions, incoming notifications, and removals while scrolled.
  Date/Author: 2026-07-14 / OpenCode

- Decision: force synchronous view layout before computing restoration bounds and permit one deferred retry guarded by the current model generation.
  Rationale: variable-height delegates can leave `contentHeight` unsettled on the first deferred callback. `forceLayout()` gives the view a synchronous layout opportunity, while one token-guarded retry handles a remaining deferred update without permitting stale writes or an unbounded scheduling loop.
  Date/Author: 2026-07-14 / OpenCode

- Decision: set `cacheBuffer` to one viewport.
  Rationale: none of the permitted candidates eliminated Qt's position-dependent variable-height estimate. One viewport had less top-to-middle `contentHeight` drift than zero or half a viewport, stationary samples settled immediately, all content remained reachable, and only 6 to 8 of 35 top-level delegates existed during traversal. The plan requires the one-viewport fallback when no candidate is perfect.
  Date/Author: 2026-07-20 / OpenCode

## Outcomes & Retrospective

The implementation is functionally complete. Notification history now creates only viewport-near top-level delegates, and every instantiated loader owns exactly one single-card or grouped-section branch. A 35-group fixture retained only 6 to 8 delegates with the selected one-viewport cache. Group and overflow-action state survived delegate destruction; action invocation, images and text, incoming revisions, removal, and Clear All retained their existing behavior.

The final automated result is 29 passes, zero failures, and five unchanged skips caused by the plain `qmltestrunner` process lacking the statically embedded Quickshell plugin. `qmllint ControlCenter.qml controlcenter/NotificationsPopover.qml` and `git diff --check` both complete with no output.

Same-process memory evidence is supporting only. Before fixture population, PSS was 94934 kB and private anonymous memory was 48780 kB. With 34 populated groups open after repeated live reloads, PSS was 148222 kB and private anonymous memory was 97848 kB. Qt may retain pages across reloads, so these numbers do not constitute the clean before/after comparison required at the next natural service start.

The top-level view will be virtualized, but one visible expanded group may still instantiate all entries in that group through its inner repeater. This is an explicit tradeoff: flattening expanded group entries into the outer model would make group animation, hierarchy, and state substantially more complex. If real workloads show one 80-entry group is common, record that evidence and plan a separate flattened-row model.

## Context and Orientation

The dotfiles work tree is rooted at `/home/m4rw3r`, and this Quickshell configuration is rooted at `.config/quickshell`. Commands in this plan run from `/home/m4rw3r/.config/quickshell`. Quickshell is already running and `.config/quickshell/AGENTS.md` prohibits restarting it.

`.config/quickshell/NotificationCenter.qml` owns notification protocol objects and immutable history snapshots. Its `entries` array is newest-first. `groupedEntries` calls `buildGroups(entries)`, preserving first-seen group order and entry order. Each group has `key`, `latestEntry`, `entries`, `entryCount`, `unreadCount`, `criticalUnreadCount`, `liveCount`, `appName`, and `appIcon`.

Each entry contains `uid`, `notification`, `live`, `unread`, `transient`, `resident`, `urgency`, `appName`, `desktopEntry`, `appIcon`, `summary`, `body`, `image`, `niriWindowId`, `receivedAt`, and `updatedAt`, plus expiration metadata used by toasts.

`.config/quickshell/ControlCenter.qml` owns state that must survive visual delegate destruction. It already owns `expandedNotificationGroups`. `.config/quickshell/controlcenter/NotificationsPopover.qml` receives the whole control center as `controller` and resolves `notificationCenter` from it.

A virtualized view creates delegates only near its viewport. Pooling is the optional Qt behavior in which an offscreen delegate object is retained and later rebound to a different row when `reuseItems` is true. This plan initially disables pooling, but a delegate still must not own state that semantically belongs to a notification because offscreen delegates can be destroyed and recreated.

A QObject is an instance of Qt's base object type and can expose properties, signals, and methods to QML. Live notification and action objects are QObjects, so their identity and methods must be preserved. A UID is the finite, nonnegative numeric unique identifier assigned by `.config/quickshell/NotificationCenter.qml` to one tracked notification entry. The event loop is Qt's queue that runs deferred callbacks, signal deliveries, bindings, and rendering work one turn at a time; `Qt.callLater()` schedules work for a later turn.

RSS, or resident set size, counts physical pages currently mapped into the process and includes shared pages at full size. PSS, or proportional set size, divides shared pages among processes and is more useful for comparing Quickshell with other processes. Neither metric directly counts QML delegates.

The `NotificationInboxCard` inline component implements a single notification's source badge, summary, body, content image, actions, and close button. `NotificationGroupSection` implements a group header and, when expanded, repeats `group.entries` into cards. These components should remain the single definitions of card and group behavior.

## Plan of Work

Add `.config/quickshell/NotificationHistoryPolicy.js`. Its first line is `.pragma library` and it has no imports. Define `branchKind(group)`, returning `"single"` only when `group.entryCount === 1` and `"group"` otherwise. Define `pruneBooleanState(state, validKeys)`, returning a fresh object containing only stored boolean values whose string keys are present in `validKeys`. Define `booleanMapsEqual(left, right)`, comparing own key sets and boolean values without depending on insertion order. Neither helper mutates its arguments.

Add `.config/quickshell/tests/tst_notification_history_policy.qml` with these exact imports:

    import QtQuick
    import QtTest
    import "../NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Use data-driven tests for null, single-entry, and multi-entry branch selection. Add pruning and equality tests covering retained keys, removed keys, numeric-looking string keys, equivalent maps with different insertion order, changed values, and input immutability.

In `.config/quickshell/ControlCenter.qml`, add this exact import alongside existing root-relative imports:

    import "NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Then add:

    property var expandedNotificationActions: ({})

Replace `syncExpandedNotificationGroups()` with `syncNotificationDelegateState()`. Every call processes both maps, even if one current map is empty. Build valid group keys from every current `group.key`. Build valid action keys by converting `entry.uid` with `Number(entry.uid)`, accepting it only when `Number.isFinite(uid) && uid >= 0`, and only then adding `String(uid)`. Prune `expandedNotificationGroups` and `expandedNotificationActions` independently. Assign each property only when `NotificationHistoryPolicy.booleanMapsEqual(currentMap, nextMap)` is false, so read-state revisions and equivalent regrouping do not emit redundant state changes.

Keep synchronization on `notificationsOpen`, `notificationCount`, `notificationCenter`, and `notificationCenter.revision`. The revision signal is the authoritative mutation notification because read-state changes and live notification snapshots can preserve the same count.

Add these controller methods:

    function isNotificationActionExpanded(uid)
    function toggleNotificationActionExpanded(uid)
    function collapseNotificationAction(uid)

Each method copies the state object before assignment, matching existing group-state behavior. Convert the supplied UID to a number, require `Number.isFinite(uid) && uid >= 0`, and only then derive `const key = String(uid)`. `collapseNotificationAction()` deletes the key rather than storing false and skips assignment when that key was absent.

In `NotificationInboxCard`, replace local mutable `actionsExpanded` with a readonly value obtained from the controller and current entry UID. The More/Less button calls `controller.toggleNotificationActionExpanded(entry.uid)`. Direct and overflow action handlers call `collapseNotificationAction(entry.uid)` before `NotificationCenter.invokeAction()`. The close button may rely on revision-based pruning after `forgetEntry()`, but explicit collapse before forgetting is also safe. Do not change action ordering, the two-direct-action limit, labels, primary styling, or the twelve-action service cap.

In `.config/quickshell/controlcenter/NotificationsPopover.qml`, add the exact JavaScript import and the `QtQml` module needed by the explicit `Binding`:

    import QtQml
    import "../NotificationHistoryPolicy.js" as NotificationHistoryPolicy

Define concrete `Component` wrappers at popover scope. The inherited required property in each loaded type is initialized by a null-safe binding in the wrapper itself:

    Component {
      id: singleNotificationBranchComponent

      NotificationInboxCard {
        property var sourceGroup: null
        entry: sourceGroup ? sourceGroup.latestEntry : null
      }
    }

    Component {
      id: groupedNotificationBranchComponent

      NotificationGroupSection {
        property var sourceGroup: null
        group: sourceGroup || null
      }
    }

Do not use an inline `sourceComponent` that tries to close over delegate-local model roles. These named `Component` objects are selected by ID, and `entry:` or `group:` exists at object construction, satisfying each inherited required property even before the loader assigns a non-null group.

Replace `notificationViewport`'s `Flickable`, `notificationContentColumn`, and top-level group `Repeater` with a `ListView` named `notificationViewport`. Keep clipping, `Flickable.StopAtBounds`, vertical scrollbar, scroll indicators, and the existing maximum-height calculation. Add `property var historyGroups: []`, `property real lastStableHistoryContentY: 0`, `property real pendingHistoryContentY: 0`, `property bool historyContentYRestoreScheduled: false`, `property int historyModelGeneration: 0`, and `property int pendingHistoryRestoreGeneration: 0` to the popover.

Set the model, spacing, and initial reuse policy as follows:

    model: popover.visible ? popover.historyGroups : []
    spacing: Theme.gapXs
    reuseItems: false

Do not prescribe a final `cacheBuffer` literal before the prototype. Test zero pixels, half a viewport, and one viewport with mixed collapsed, expanded, image, body, and action heights. Record `contentHeight`, scrollbar thumb/range, and visible jumps at top, middle, and bottom before and after expansion. Choose the smallest candidate that keeps scrollbar and `contentHeight` behavior stable enough to pass manual acceptance. The final value may range from zero through `notificationViewport.height` and must never exceed one viewport without a new recorded decision.

The viewport height is the empty-state implicit height when there are no notifications. Otherwise it is the minimum of `controller.notificationViewportMaxHeight` and the larger of one minimum row height or `contentHeight`. This seed avoids a zero-height initialization loop while allowing short histories to remain compact.

The `ListView` delegate is this concrete loader shape:

    delegate: Loader {
      id: historyBranchLoader

      required property var modelData

      width: ListView.view.width
      height: item ? item.implicitHeight : 0
      sourceComponent: NotificationHistoryPolicy.branchKind(modelData) === "single"
        ? singleNotificationBranchComponent
        : groupedNotificationBranchComponent

      Binding {
        target: historyBranchLoader.item
        property: "sourceGroup"
        value: historyBranchLoader.modelData
        when: historyBranchLoader.item !== null
      }
    }

The loader has an explicit required `modelData` property and selects named `Component` IDs. Never put both branch objects directly in the delegate.

Drive `historyGroups` from explicit synchronization rather than bind the view directly to `notificationCenter.groupedEntries`. `onVisibleChanged` calls `replaceHistoryGroupsPreservingContentY()` when the popover opens. When it closes, increment `historyModelGeneration`, clear `historyContentYRestoreScheduled`, and leave `lastStableHistoryContentY` unchanged so any already queued callback is stale. `onNotificationCenterChanged` calls replacement while visible, and a `Connections` object targeting `popover.notificationCenter` calls it from `onRevisionChanged` while visible. The synchronization function reads `popover.notificationCenter.groupedEntries` and assigns that array to `popover.historyGroups`; the `ListView` itself binds only to `popover.historyGroups` while visible.

While the view is visible and no restore is pending, `onContentYChanged` records `lastStableHistoryContentY`. Before assigning a new `historyGroups` array, copy that stable number to `pendingHistoryContentY` unless a restore is already pending, increment `historyModelGeneration`, copy it to `pendingHistoryRestoreGeneration`, and set the restore flag. If another revision arrives while restore is pending, retain the original pending pixel offset but issue a new generation. Schedule `Qt.callLater(popover.restoreHistoryContentY, pendingHistoryRestoreGeneration, false)`. Older callbacks compare their captured generation with `pendingHistoryRestoreGeneration` and return without writing view state.

`restoreHistoryContentY(generation, retried)` first returns if `generation !== historyModelGeneration`, `generation !== pendingHistoryRestoreGeneration`, the restore flag is false, or the popover is no longer visible. It records `contentHeight` before layout, calls `notificationViewport.forceLayout()`, and only then reads `originY`, `height`, and `contentHeight`. Treat layout as unsettled when the post-layout content height is non-finite or negative, when the model is nonempty but post-layout content height is zero, when view height is nonpositive, or when `contentHeight` changed during `forceLayout()`.

If layout is unsettled and `retried` is false, schedule exactly one `Qt.callLater(popover.restoreHistoryContentY, generation, true)` and return without clearing the restore flag. The retry repeats the generation guard and `forceLayout()`. It never schedules another retry. After either a settled first pass or the one retry, compute `minimumY = notificationViewport.originY`, use a finite nonnegative post-layout content height or zero as a safe fallback, compute `maximumY = Math.max(minimumY, minimumY + safeContentHeight - notificationViewport.height)`, and assign `contentY = Math.max(minimumY, Math.min(pendingHistoryContentY, maximumY))`. Update `lastStableHistoryContentY` to the clamped value and clear the restore flag only if the generation is still current. This deliberately preserves a numeric pixel offset, not an item anchor. Incoming rows above the viewport may therefore change which item occupies that offset, but the view does not jump to zero. Removal near the end clamps to the new maximum.

Keep the empty-state UI as a sibling overlay or a `ListView` header that does not force all rows to instantiate. It must display only when model count is zero. Keep Clear All outside the scrolling view.

Variable-height behavior must remain binding-driven. `NotificationGroupSection` continues reporting its implicit height from the animated expanded body. The loader reports the selected branch's implicit height, and `ListView` recalculates layout when that height changes. Do not assign fixed row heights or estimate image and card heights in JavaScript.

Do not change `.config/quickshell/ui/patterns/NotificationContentImage.qml`, `ResolvedIconImage`, or `.config/quickshell/NotificationCenter.qml` functions `actionDescriptors()`, `activateEntry()`, `invokeAction()`, `forgetEntry()`, `forgetGroup()`, and `clearEntries()`.

## Milestones

### Milestone 1: Make branch and state policy deterministic

Create `.config/quickshell/NotificationHistoryPolicy.js` and `.config/quickshell/tests/tst_notification_history_policy.qml`. At the end of this milestone, branch choice and state pruning have pure tests.

Run:

    qmltestrunner -input tests/tst_notification_history_policy.qml -o -,txt

Expect seven passes: initialization, three branch data rows, one pruning test, one map-equality test, and cleanup.

### Milestone 2: Move notification interaction state out of delegates

Add `expandedNotificationActions` and controller functions, then update `NotificationInboxCard`. At the end of this milestone, group and overflow-action state are keyed by semantic identifiers and survive destruction.

Before introducing `ListView`, manually verify that More/Less, direct actions, overflow actions, dismiss, group clear, and Clear All still behave identically. This isolates state migration from view virtualization.

### Milestone 3: Prototype cache depth and virtualize top-level history

Before finalizing `cacheBuffer`, run the zero, half-viewport, and one-viewport variable-height prototype described above and record evidence in `Surprises & Discoveries` and `Decision Log`. For each candidate, repeat the same top-to-bottom traversal twice, wait two event-loop turns after each expansion or collapse, and record settled `contentHeight`, scrollbar thumb position, maximum `contentY`, whether `forceLayout()` changed `contentHeight`, whether the single deferred restore retry was used, and whether the thumb or visible content jumps while input and model are stationary. A candidate passes when all content is reachable, the first pass or its one bounded retry reaches stable finite bounds, settled values stop changing without an input or model change, and no stationary jump is visible. Choose the smallest passing candidate. If none passes perfectly, use one viewport, record the residual Qt estimation behavior, and do not exceed that bound. Never add repeated layout polling or an unbounded deferred loop to make a candidate pass. Then replace the current `Flickable` content stack with `ListView`, `reuseItems: false`, local model synchronization, numeric `contentY` restoration, and the concrete branch loader. At the end of this milestone, long histories allocate only viewport-near top-level delegates and each top-level delegate owns one branch.

Verify compact one-item history, long history, one large group, several groups, expansion above and below the viewport, and model reset while scrolled from mark-read revision, incoming notification, single-entry removal, group removal, and Clear All.

### Milestone 4: Prove functional parity and document memory limits

Run lint and all tests, exercise deterministic notification fixtures, and compare read-only memory snapshots. Record any `ListView` content-height or scroll-position behavior discovered during implementation.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`.

1. Confirm the work tree and baseline tests:

       git --git-dir=/home/m4rw3r/.cfg --work-tree=/home/m4rw3r status --short --untracked-files=all -- .
       qmltestrunner -input tests -o -,txt

   The current baseline is:

       Totals: 12 passed, 0 failed, 0 skipped, 0 blacklisted

2. Add `NotificationHistoryPolicy.js` and its dedicated test.

3. Run:

       qmltestrunner -input tests/tst_notification_history_policy.qml -o -,txt

   Expect:

       Totals: 7 passed, 0 failed, 0 skipped, 0 blacklisted

4. Edit `ControlCenter.qml` at `expandedNotificationGroups`, `syncExpandedNotificationGroups()`, notification-related change handlers, and group helper functions.

5. Edit `controlcenter/NotificationsPopover.qml` at `NotificationInboxCard.actionsExpanded` and its action handlers. Test this state migration before replacing the view.

6. Run the cache-depth prototype, record the selected value, then replace the history viewport beginning at `notificationListColumn`'s viewport item with the `ListView`, local `historyGroups`, numeric `contentY` restoration, and concrete `Component` wrappers. Preserve existing indicator overlays and footer.

7. Lint:

       qmllint ControlCenter.qml controlcenter/NotificationsPopover.qml

   Expect exit status zero and no new warnings.

8. Run all tests:

       qmltestrunner -input tests -o -,txt

   The implementation result is 29 passes, zero failures, and 5 pre-existing environment skips.

9. Create a long grouped fixture:

       for i in $(seq 1 30); do
         notify-send -a "QS Group A" -t 0 \
           "Grouped message $i" \
           "Variable body $i with enough text to exercise wrapped row height."
       done

       for i in $(seq 1 20); do
         notify-send -a "QS Group B" -t 0 \
           "Second group $i" \
           "Another variable-height notification body."
       done

10. Create a single notification with a bounded local content image:

       notify-send -a "QS Image" -t 0 \
         -h string:image-path:/home/m4rw3r/.config/quickshell/icons/alert-circle.svg \
         "Image notification" \
         "This card must retain asynchronous non-caching content-image behavior."

11. In a second terminal, create an actionable notification. It waits for an action, so run it in the background and keep output in `/tmp`:

       rm -f /tmp/qs-notification-action
       notify-send -a "QS Actions" -t 0 \
         -A default=Open \
         -A snooze=Snooze \
         -A archive=Archive \
         "Action notification" \
         "Expand More, scroll away, return, and invoke an action." \
         > /tmp/qs-notification-action &

12. Open the control center:

       qs ipc call ui showControlCenter

   Open Notifications through the existing footer, exercise the cases in `Validation and Acceptance`, then clear the fixture through Clear All.

13. Capture process metrics without restarting:

       systemctl --user show quickshell.service \
         -p MainPID \
         -p MemoryCurrent \
         -p MemoryPeak \
         -p MemorySwapCurrent \
         -p TasksCurrent

       pid="$(systemctl --user show quickshell.service -p MainPID --value)"
       rg '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
       rg '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"

14. Update all living-document sections and the revision note.

## Validation and Acceptance

Automated acceptance requires seven dedicated policy-test passes, zero full-suite failures, and lint with no new type or binding errors.

Single-branch acceptance requires a group with one entry to render `NotificationInboxCard` and a group with two or more entries to render `NotificationGroupSection`. No delegate may contain both branch object trees with one hidden. The delegate loader must declare required `modelData`, choose `singleNotificationBranchComponent` or `groupedNotificationBranchComponent`, and bind `sourceGroup` through `Binding`. Changing a group from one entry to multiple entries must replace the loader branch without stale bindings, and removing entries so a group becomes single must replace the grouped branch with the single branch.

Interaction acceptance requires app badge, source label, summary, body, age, unread indicator, critical styling, and close button to remain correct. Clicking a card must still focus its Niri window when `niriWindowId` is valid or invoke its primary action otherwise. The first two actions remain direct and additional actions remain under More. Expand More, scroll the card offscreen far enough for destruction, and scroll back; More must remain expanded for that UID. Collapse and re-expand a notification group; group expansion state must remain keyed to its current semantic group key. If metadata changes the key, old state is pruned and the renamed group intentionally returns collapsed. Invoking an action must remove its More state and write the selected identifier to `/tmp/qs-notification-action`. Dismissing an entry, clearing a group, and Clear All must prune corresponding action and group state without assigning equivalent maps.

Live actions must continue to call the original notification action object, while closed historical entries must not incorrectly expose actions. Content images retain their source, asynchronous loading, `cache: false`, crop behavior, and maximum height. A destroyed and recreated delegate must show only current image, text, actions, and source badge. `reuseItems` must remain false in this implementation.

Variable-height acceptance requires a one-card history to remain compact and a long history to cap at `notificationViewportMaxHeight` and scroll. Expanding a group must update `ListView.contentHeight` and make all expanded cards reachable. Collapsing a group must remove its height without blank space. Wrapped body text, content images, and overflow actions must not overlap the next row. Scroll indicators and the attached scrollbar must reflect `contentY`, `height`, and `contentHeight`. The selected cache buffer must be no larger than one viewport and its prototype evidence must show more stable or equally stable scrollbar and content-height behavior than smaller rejected candidates.

Model-reset acceptance starts from the middle and then near the end of a populated history. Trigger `markAllRead()` through the normal open-read timer, deliver an incoming notification, dismiss one visible entry, remove an entry above the viewport, clear a whole group, and finally Clear All. After each nonempty reset, confirm synchronization read `notificationCenter.groupedEntries`, assigned `historyGroups`, and left the view model bound to `historyGroups`. Confirm `forceLayout()` ran before bounds were read. Compare numeric pre-reset `contentY` with the restored value: it must be equal when within new bounds or clamped to `originY` through `originY + contentHeight - height` when content shrinks. It must not reset unconditionally to zero. Clear All must clamp to the empty view's valid origin without warnings.

Layout-retry acceptance requires every replacement to have a monotonically increasing generation token. A stale callback from an earlier revision or from a closed popover must perform no write. A settled first pass performs no retry. An unsettled first pass schedules one retry with the same generation and `retried: true`; that retry calls `forceLayout()` and then clamps even if estimates remain imperfect. No generation may schedule a third call or any unbounded polling loop. The cache-buffer prototype records whether and when this bounded retry occurs.

Allocation acceptance is qualitative unless a debug-enabled clean run is available. This implementation does not pool delegates because `reuseItems` is false, but Qt may retain destroyed objects' memory pages. PSS and RSS cannot prove exact delegate count after live reload. `qmlprofiler --include creating,memory` could provide creation traces only if Quickshell is started with QML debugging; this plan must not restart the current service or assume an attachable port.

For clean comparison, wait for a natural login or service start, idle two minutes, record PSS and private anonymous memory, open a populated history, scroll end to end, close it, wait one minute, and record again. Use the same fixture count before and after. Treat lower peak or post-idle memory as supporting evidence, not as the sole acceptance criterion.

## Idempotence and Recovery

The policy helper and tests are additive. Re-running notification fixture commands adds notifications, so use Clear All between runs. `/tmp/qs-notification-action` is disposable and may be removed safely.

State pruning must be idempotent: pruning an already-pruned map returns equivalent state, and repeated notification revisions do not create keys.

If the `ListView` initially has zero height despite a nonzero model, verify the populated minimum-height seed. Do not solve the issue by precomputing every delegate height because that defeats virtualization.

If loaded branches report an unset required property, verify the named `Component` wrapper contains `entry: sourceGroup ? sourceGroup.latestEntry : null` or `group: sourceGroup || null` at construction and that the loader's `Binding` targets `item.sourceGroup`. Do not use an inline loader component that closes over `modelData`, and do not instantiate both branches as a fallback.

If an implementer later evaluates `reuseItems: true`, treat it as a new prototype. Prove that all expanded-height animations stop and reset on pooling or rebinding and that no row inherits another row's height, image, or state before changing this plan. Until then, recovery is to keep `reuseItems: false`, not to add delegate-local reset heuristics.

If a model reset loses scroll position, inspect `historyContentYRestoreScheduled`, `historyModelGeneration`, and `pendingHistoryRestoreGeneration`; ensure model assignment goes through `replaceHistoryGroupsPreservingContentY()` and reads from `notificationCenter.groupedEntries`; and verify the view remains bound to `historyGroups`. Confirm the restore callback calls `notificationViewport.forceLayout()` before reading bounds and clamps against `originY`, finite post-layout `contentHeight`, and `height`. Do not restore an item index in place of the required numeric pixel offset.

If layout is still unsettled after the bounded retry, record the observed `contentHeight`, chosen cache buffer, and clamped result. The retry must still terminate and clear current restore state. Fix delegate height propagation or revisit the bounded cache prototype; never add recursive `Qt.callLater()`, a repeating timer, or a retry loop without a new design decision.

If variable-height layout becomes stale, verify that the loader's `height` follows `item.implicitHeight` and that the selected branch's top-level implicit height changes during group animation. Avoid manual cached heights.

Correct QML errors through live reload. Do not restart Quickshell. Use `qs ipc call ui hideControlCenter` to reset the surface after fixing a broken view.

## Artifacts and Notes

The target object hierarchy for a visible top-level row is:

    ListView delegate Loader
      -> SingleNotificationBranch
         -> NotificationInboxCard

    or

    ListView delegate Loader
      -> GroupedNotificationBranch
         -> NotificationGroupSection
            -> group header
            -> expanded group-entry Repeater, only while expanded

It must never be:

    ListView delegate
      -> hidden NotificationInboxCard
      -> visible NotificationGroupSection

Persistent state ownership after implementation is:

    ControlCenter.expandedNotificationGroups[group.key]
    ControlCenter.expandedNotificationActions[String(entry.uid)]

Presentation state such as pressed, hover, and transient image loading remains local because it does not need to survive delegate destruction. Semantic group and action expansion remains in `ControlCenter`.

The current source cap is 80 persistent entries. Top-level group count can range from one to 80. Virtualization savings therefore depend on how entries are distributed among groups and which groups are expanded.

Runtime evidence captured through temporary diagnostics that were removed before final lint:

    35 groups, 329-pixel viewport, one-viewport cache
    6-8 instantiated delegates during top-to-bottom traversal
    every sample: singleBranchCount + groupBranchCount == delegateCount
    incoming group: contentY 1599 -> 1599
    remove group above viewport: contentY 2071 -> 2071
    Clear All: contentY 3579 -> 0, contentHeight 3800 -> 0
    action after offscreen destruction: archive

Screenshots `/tmp/opencode/ep006-populated-top.png` and `/tmp/opencode/ep006-action-restored.png` show the populated virtualized viewport and the restored Less/Archive state inside an expanded group.

## Interfaces and Dependencies

Add `.config/quickshell/NotificationHistoryPolicy.js` with:

    function branchKind(group): string
    function pruneBooleanState(state, validKeys): object
    function booleanMapsEqual(left, right): bool

`branchKind()` returns `"single"` for exactly one entry and `"group"` otherwise. `pruneBooleanState()` accepts string valid keys, does not mutate input, and returns a fresh plain object. Callers validate finite nonnegative UIDs before converting them with `String(uid)`. `booleanMapsEqual()` compares own keys and boolean values and permits callers to suppress equivalent property assignments.

Import the helper exactly as follows:

    .config/quickshell/ControlCenter.qml:
        import "NotificationHistoryPolicy.js" as NotificationHistoryPolicy

    .config/quickshell/controlcenter/NotificationsPopover.qml:
        import QtQml
        import "../NotificationHistoryPolicy.js" as NotificationHistoryPolicy

    .config/quickshell/tests/tst_notification_history_policy.qml:
        import QtQuick
        import QtTest
        import "../NotificationHistoryPolicy.js" as NotificationHistoryPolicy

In `.config/quickshell/ControlCenter.qml`, retain:

    property var expandedNotificationGroups
    function isNotificationGroupExpanded(groupKey): bool
    function toggleNotificationGroup(groupKey): void
    function clearNotificationGroup(groupKey): void

Add:

    property var expandedNotificationActions
    function syncNotificationDelegateState(): void
    function isNotificationActionExpanded(uid): bool
    function toggleNotificationActionExpanded(uid): void
    function collapseNotificationAction(uid): void

In `.config/quickshell/controlcenter/NotificationsPopover.qml`, define named `Component` objects `singleNotificationBranchComponent` and `groupedNotificationBranchComponent`, each containing one null-safe wrapper as specified in `Plan of Work`. The `ListView` delegate is a `Loader` with required `modelData`, one selected component ID, and an explicit `Binding` to `item.sourceGroup`. Set `reuseItems: false`. Record and use the cache-buffer value chosen by the bounded prototype.

Add these popover-owned synchronization fields and functions:

    property var historyGroups
    property real lastStableHistoryContentY
    property real pendingHistoryContentY
    property bool historyContentYRestoreScheduled
    property int historyModelGeneration
    property int pendingHistoryRestoreGeneration
    function replaceHistoryGroupsPreservingContentY(): void
    function restoreHistoryContentY(generation, retried): void

The `ListView.model` binds to `popover.visible ? popover.historyGroups : []`, and its height cap binds to `popover.controller.notificationViewportMaxHeight`. `replaceHistoryGroupsPreservingContentY()` reads `popover.notificationCenter.groupedEntries` and assigns it to `popover.historyGroups`; the view never binds directly to `notificationCenter.groupedEntries`. Every replacement advances a generation token. `restoreHistoryContentY(generation, retried)` calls `notificationViewport.forceLayout()` before reading bounds and allows at most one guarded deferred retry for that generation.

The implementation continues to use Qt Quick `ListView`, `Loader`, `Binding`, `ScrollBar`, and the existing notification service. No new third-party dependency is required.

Revision note: initial draft written on 2026-07-14 after resolving variable-height `ListView` initialization, branch-loader construction, delegate pooling, persistent group and overflow-action state, live action ownership, image lifecycle, and the explicit limitation of an inner repeater for one visible expanded group.

Revision note: revised on 2026-07-14 to replace the invalid inline loader design with named `Component` wrappers and null-safe required-property bindings, disable item reuse while expanded-height animation remains unsafe, make cache depth a bounded evidence-based prototype, preserve and clamp numeric `contentY` across all model resets, correct semantic group-key behavior, suppress equivalent state-map assignments, validate UIDs before string conversion, prescribe exact imports, define lifecycle and memory terms, and correct the bare-repository status command.

Revision note: revised on 2026-07-14 after final review to state that `ListView.model` binds only to local `historyGroups` while synchronization reads `notificationCenter.groupedEntries`, require `forceLayout()` before restoration bounds, and add one generation-guarded deferred retry for unsettled variable-height layout with explicit prototype, acceptance, recovery, and interface contracts that prohibit unbounded retry loops.

Revision note: implemented on 2026-07-20. Added and tested pure branch/state policy, moved overflow-action state to `ControlCenter`, installed the exclusive branch loader and virtualized `ListView`, selected one viewport from live cache measurements, verified state and numeric scroll restoration with a 35-group fixture, removed temporary diagnostics, and recorded the clean-start memory comparison as the only deferred evidence item because restarting Quickshell is prohibited.
