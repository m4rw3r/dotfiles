# Reduce Wi-Fi and launcher search allocation churn

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, bursts of Wi-Fi service signals will produce at most one deferred derived-model refresh per event-loop turn, unchanged Wi-Fi rows will retain their existing objects and array, and launcher searches will stop renormalizing immutable desktop-entry text and allocating one ranking object per match.

Users must receive exactly the same Wi-Fi rows and launcher results in the same order. Wi-Fi connect, scan, password, error, and state-change behavior must remain unchanged. Launcher hidden-entry syntax, fuzzy matching, usage and boost scoring, tie ordering, pagination, selection, and launch recording must remain unchanged.

The improvement should appear as steadier interaction and lower transient garbage-collection pressure rather than a large idle RSS reduction.

## Progress

- [x] (2026-07-14 18:45Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, `.config/opencode/skills/execplans/SKILL.md`, `.config/quickshell/services/WifiService.qml`, all Wi-Fi consumers, `.config/quickshell/LauncherSearchModel.qml`, `.config/quickshell/Launcher.qml`, launcher paging and tile behavior, current tests, and installed Quickshell model and desktop-entry metadata.
- [x] (2026-07-14 18:45Z) Resolved the Wi-Fi architecture: one explicit guarded scheduler around the coalescing already provided by `Qt.callLater`, retained per-network signal tracking, row reuse, and suppression of equivalent array assignment.
- [x] (2026-07-14 18:45Z) Resolved the launcher architecture: cached normalized entry records, explicit invalidation, exact comparator extraction, reusable ranking records, and a full-sort default. A bounded top-K optimization was permitted only after exact equivalence to the full-sort prefix was proved.
- [x] (2026-07-20 07:56Z) Extracted pure Wi-Fi model policy and added deterministic coverage; dedicated run reported 6 passed, 0 failed.
- [x] (2026-07-20 07:56Z) Coalesced mixed immediate and deferred Wi-Fi refresh paths, reused equivalent rows, and suppressed equivalent model replacement.
- [x] (2026-07-20 07:56Z) Extracted and tested launcher normalization, scoring, curation, and exact ranking policy; dedicated run reported 7 passed, 0 failed.
- [x] (2026-07-20 07:56Z) Added launcher entry-cache invalidation, scheduled refresh, reusable ranking records, cached curation lookups, and result suppression.
- [x] (2026-07-20 07:56Z) Removed the redundant close-time launcher refresh; normal, hidden, and empty launcher IPC flows loaded and closed without QML errors.
- [x] (2026-07-20 07:56Z) Evaluated top-K and retained full sort because Qt 6.11.1/QV4 complete-tie ordering cannot be safely reproduced by a separate selector.
- [x] (2026-07-20 07:56Z) Ran lint and the full suite, exercised live launcher and Wi-Fi IPC without restarting Quickshell, captured process metrics, and recorded that allocation profiling remains unavailable without a natural debug-enabled start.

## Surprises & Discoveries

- Observation: the current full-suite baseline has grown beyond the plan's researched baseline.
  Evidence: on 2026-07-20, `qmltestrunner -input tests -o -,txt` reported 29 passed, 0 failed, and 5 expected Quickshell-plugin skips rather than 12 passes.

- Observation: the researched lint baseline understated existing warnings.
  Evidence: `qmllint services/WifiService.qml controlcenter/WifiPopover.qml` reports the known `enabled` shadow plus existing unqualified accesses from the per-network delegate. Launcher files and both new policy tests lint with no output, and no warning points to the new scheduler, row-reuse, or policy expressions.

- Observation: QML `var` array mutation does not emit the owning property's changed signal.
  Evidence: a final parity review found that `hiddenEntries.push(...)`, `boostedEntries.splice(...)`, or indexed assignment would not mark a cached lookup dirty. The previous model reread those arrays on the next independently triggered refresh. The implementation now retains shallow snapshots and compares them without allocation at refresh time, then rebuilds only a changed lookup.

- Observation: `Qt.callLater` already coalesces repeated calls to the same function with identical arguments before that function runs.
  Evidence: Qt's documented `Qt.callLater()` behavior and the current repeated `Qt.callLater(root.refresh)` call sites mean some collection-event bursts are already collapsed. The current service still mixes direct `root.refresh()`, `Qt.callLater(root.refresh)`, and an anonymous deferred wrapper, so coalescing does not span every path.

- Observation: an explicit scheduler remains useful, but it must not be described as replacing absent coalescing.
  Evidence: `.config/quickshell/services/WifiService.qml` collection signals call `Qt.callLater(root.refresh)`, several device and global signals call `root.refresh()` synchronously, and `connectNetwork()` uses an anonymous deferred closure. A guarded scheduler unifies these identities and lets an explicit refresh supersede queued work.

- Observation: the Wi-Fi object model does not emit collection membership changes for every item-property change.
  Evidence: installed `quickshell-network.qmltypes` declares `WifiNetwork.connected`, `known`, `state`, `stateChanging`, `signalStrength`, and `security` with individual notify signals. `UntypedObjectModel.valuesChanged` represents list membership, not all child-property changes.

- Observation: per-network tracking cannot be removed without changing results.
  Evidence: `.config/quickshell/services/WifiService.qml` function `networkList()` derives active, known, signal, security, and busy state from those dynamic properties, and `connectionFailed` carries per-network failure information.

- Observation: current Wi-Fi deduplication is order-sensitive and is not the same as `betterConnectionTarget()`.
  Evidence: `networkList()` replaces a deduplicated row when signal is stronger, or the new row is active while the old one is not, or the new row is known while the old one is not. These conditions are evaluated as an OR in source order. `betterConnectionTarget()` instead compares connected, known, password security, then signal for connection targeting. Model optimization must preserve the former exact condition.

- Observation: every successful Wi-Fi refresh currently publishes a new JavaScript array and new row objects.
  Evidence: `networkList()` constructs row objects, sorts `Object.values(deduped)`, and `refresh()` unconditionally assigns `networks = nextNetworks`.

- Observation: launcher scoring repeatedly normalizes immutable source fields.
  Evidence: `.config/quickshell/LauncherSearchModel.qml` function `scoreEntryToken()` builds a five-element field array on every token and `scoreTextField()` normalizes each candidate and recomputes its acronym. `entryHidden()`, `entryBoosted()`, `entryKey()`, and `sortKey` repeat related work.

- Observation: desktop applications are exposed as a Quickshell `UntypedObjectModel`.
  Evidence: installed `quickshell-core.qmltypes` declares `DesktopEntries.applications` as `UntypedObjectModel` and emits `applicationsChanged` when the application collection changes.

- Observation: current Quickshell desktop-entry source updates rebuild the applications collection and emit `DesktopEntries.applicationsChanged`.
  Evidence: the current Quickshell `DesktopEntries` implementation publishes applications through one `UntypedObjectModel` and uses `applicationsChanged` as the collection-generation boundary. Launcher cache invalidation can therefore follow that signal without one tracker QObject per desktop entry.

- Observation: the plan's stable-sort assumption does not hold for every complete tie on the installed QV4 runtime.
  Evidence: the comparator ends at `sortKey.localeCompare()`. Modern ECMAScript specifies stable sorting, but a 2026-07-20 Qt 6.11.1/QV4 policy test preserved a two-item tie and reordered the same tied records within a larger fixture. The runtime implementation must retain the same full-sort path and a zero comparator result for complete ties rather than introducing a new tiebreaker.

- Observation: launcher close can refresh twice.
  Evidence: setting `launcherQuery = ""` triggers `LauncherSearchModel.onQueryChanged`, then `.config/quickshell/Launcher.qml` function `closeLauncher()` explicitly calls `refreshLauncherResults()`.

## Decision Log

- Decision: keep `refresh()` as an immediate Wi-Fi operation and add `scheduleRefresh()` plus `flushScheduledRefresh()` for signal-driven work.
  Rationale: `showMenu()`, scan, and action paths sometimes need current device state immediately. Making all refreshes deferred would subtly reorder error and operation behavior.
  Date/Author: 2026-07-14 / OpenCode

- Decision: acknowledge and preserve `Qt.callLater`'s built-in same-function coalescing, then add a guard only to unify mixed callback identities and immediate paths.
  Rationale: the optimization must be based on actual Qt behavior. The guard prevents direct calls and anonymous wrappers from defeating coalescing; it is not a claim that identical existing `Qt.callLater(root.refresh)` calls all execute separately.
  Date/Author: 2026-07-14 / OpenCode

- Decision: make a direct Wi-Fi `refresh()` cancel the logical pending deferred refresh.
  Rationale: the queued callback cannot be removed, but it can observe `refreshScheduled === false` and return. This prevents an immediate refresh followed by an equivalent deferred refresh.
  Date/Author: 2026-07-14 / OpenCode

- Decision: retain the per-network `Instantiator` and all result-relevant signals.
  Rationale: collection signals alone cannot preserve live signal, known, connected, security, state-changing, or connection-failure behavior.
  Date/Author: 2026-07-14 / OpenCode

- Decision: reuse previous Wi-Fi row objects only when every exposed role and selected `sourceNetwork` QObject identity are unchanged.
  Rationale: consumers call methods through `sourceNetwork`; reusing a row that points at a replaced QObject would be incorrect.
  Date/Author: 2026-07-14 / OpenCode

- Decision: suppress `networks` assignment when length, ordering, row identities, and role values are equivalent.
  Rationale: avoiding a property change prevents downstream model and delegate churn. Equality must be stricter than display text alone.
  Date/Author: 2026-07-14 / OpenCode

- Decision: cache launcher normalized records per application collection and invalidate them on `DesktopEntries.applicationsChanged`.
  Rationale: source text is stable across queries, while the application collection changes much less frequently than query text.
  Date/Author: 2026-07-14 / OpenCode

- Decision: use `DesktopEntries.applicationsChanged` as the sole normalized-entry cache boundary and do not add per-entry trackers.
  Rationale: current Quickshell source rebuilds the applications model generation and emits this signal for desktop-entry source updates. Per-entry `Instantiator` and `Connections` objects would add permanent allocation to optimize transient work and are unnecessary for current source behavior.
  Date/Author: 2026-07-14 / OpenCode

- Decision: cache normalized hidden and boosted curation lookup sets independently.
  Rationale: curation arrays change independently of desktop entries and should not force normalization of entry fields.
  Date/Author: 2026-07-14 / OpenCode

- Decision: detect in-place curation-array mutation with shallow snapshots and preserve the old `boostedEntryScore` refresh behavior.
  Rationale: QML property handlers cover whole-property assignment but not array mutation. Snapshot comparison preserves the old next-refresh semantics without per-query normalization or allocation. Removing the newly added score-change handler avoids an unrelated observable refresh that the baseline did not perform.
  Date/Author: 2026-07-20 / OpenCode

- Decision: preserve the exact existing launcher comparator and QV4 full-sort behavior for complete ties.
  Rationale: score, text score, boost, usage, launch serial, and normalized locale sort key are observable ranking behavior. Adding `sourceIndex` as a final tiebreaker would make ties deterministic but would change current Qt 6.11.1 results, violating result-order parity.
  Date/Author: 2026-07-20 / OpenCode

- Decision: do not implement top-K in this change.
  Rationale: Qt 6.11.1/QV4 does not preserve source order for every complete tie inside larger arrays. A separate selector cannot safely reproduce that engine-specific full-sort permutation, while cached records remove the dominant avoidable allocation without changing the sorting algorithm.
  Date/Author: 2026-07-20 / OpenCode

- Decision: use full sort in the initial optimized implementation.
  Rationale: cached normalized fields and reusable rank records remove the dominant avoidable allocations without risking ranking changes. Full sort is the correctness oracle.
  Date/Author: 2026-07-14 / OpenCode

- Decision: permit a bounded top-K implementation only if deterministic tests prove identity and order equality with `fullSort.slice(0, limit)` across all tie levels, boundary limits, and randomized fixtures.
  Rationale: an approximate selection algorithm is unacceptable. If proof or implementation remains uncertain, retain full sort.
  Date/Author: 2026-07-14 / OpenCode

- Decision: schedule launcher refreshes through one guarded `Qt.callLater` path, remove the old immediate close refresh helper, and call `launcherSearch.scheduleRefresh()` unconditionally from `closeLauncher()`.
  Rationale: a nonempty query change and the explicit close call coalesce through the guard, while an already-empty query still receives exactly one close refresh. Query, curation, usage, and application changes within one event-loop turn use final state.
  Date/Author: 2026-07-14 / OpenCode

## Outcomes & Retrospective

Implementation is complete. Wi-Fi signal-driven refreshes now share one guarded deferred path, while immediate lifecycle, user-operation, connection-failure, timeout, and control-center snapshot refreshes retain their ordering. Unchanged Wi-Fi rows are reused, and equivalent arrays are not published. Launcher source text and acronyms are normalized once per desktop-entry collection, curation lookups have independent assignment and in-place-mutation invalidation, cached ranking records are mutated and reused, close-time requests coalesce, and identity-equivalent result arrays are not published.

The dedicated policy runs reported 6 Wi-Fi passes and 7 launcher passes. The final full suite reported 42 passed, 0 failed, and 5 expected plugin-dependent skips. Launcher QML lint is clean; Wi-Fi lint has only the pre-existing public-property and delegate-qualification warnings. Live reload logged `Configuration Loaded` with no QML errors. Normal, hidden-entry, and empty launcher IPC flows succeeded, and a Wi-Fi control-center open, rescan, list, and close flow preserved the active connection. Disruptive connect, disable, hardware-block, and adapter-removal cases were not forced on the active session.

Top-K was rejected rather than merely deferred: Qt 6.11.1/QV4 reordered complete ties inside a larger sorted fixture, so a separate bounded selector could not prove identity-order equivalence to the current engine path. The unchanged full-sort comparator remains the runtime behavior and correctness oracle.

This work targets allocation rate, not retained memory. The post-work snapshot showed `MemoryCurrent=83763200`, `VmRSS=188976 kB`, `Pss=123603 kB`, anonymous/private-dirty memory of `73108 kB`, and no swap, but there is no controlled pre-change workload trace from the same process. The current process has no QML debug port and was not restarted solely for profiling, so these values are context only and no allocation or RSS delta is claimed.

## Context and Orientation

The dotfiles work tree is rooted at `/home/m4rw3r`, and this Quickshell configuration is rooted at `.config/quickshell`. Commands in this plan run from `/home/m4rw3r/.config/quickshell`. Quickshell is already running and `.config/quickshell/AGENTS.md` prohibits restarting it.

A QObject is an instance of Qt's base object type and can expose properties, signals, and methods to QML. Wi-Fi networks and desktop entries are QObjects, so identity comparisons in this plan use the original service objects. A `QAbstractListModel` is Qt's standard row-model interface. Quickshell's `UntypedObjectModel` implements it and exposes its QObject rows through `.values`.

The event loop is Qt's queue that runs deferred callbacks, signal delivery, binding evaluation, and rendering work one turn at a time. `Qt.callLater()` schedules a named function for a later turn and already coalesces pending calls with the same function and arguments.

NFKD means Unicode Normalization Form Compatibility Decomposition. It decomposes compatible characters and accents before the launcher's existing combining-mark removal, allowing text such as accented names to match their unaccented query forms. Top-K means selecting only the best K records, where K is the result limit, instead of fully ordering every match. Full sort remains authoritative; top-K was rejected after exact prefix equivalence could not be proved on the installed QV4 runtime.

RSS, or resident set size, counts physical pages currently mapped into the process and includes shared pages at full size. PSS, or proportional set size, divides shared pages among processes. Neither directly measures temporary JavaScript allocations.

`.config/quickshell/services/WifiService.qml` wraps `Quickshell.Networking`. It locates the first Wi-Fi device, derives one displayed row per SSID and security combination, sorts those rows, tracks connected state, and provides scan, toggle, and connect operations.

Each published Wi-Fi row currently has `active`, `bssid`, `ssid`, `signal`, `security`, `secure`, `known`, `sourceNetwork`, `securityType`, `passwordRequired`, `passwordConnectSupported`, and `unsupportedSecurity`.

Wi-Fi row ordering is active before inactive, known before unknown, stronger signal first, `ssid.localeCompare()` ascending, then `bssid.localeCompare()` ascending. Deduplication uses the key `ssid + "\u0000" + securityType` and preserves the current source-order-sensitive replacement rule. Do not replace it with the connection-target comparator.

`.config/quickshell/LauncherSearchModel.qml` receives `DesktopEntries.applications.values`, filters duplicates and curated hidden entries, scores matches, applies usage and boost points, fully sorts matches, and publishes up to `limit`, currently 240.

Launcher rank comparison is total `score` descending, `textScore` descending, `boost` descending, `usage` descending, `lastLaunchSerial` descending, then normalized `sortKey.localeCompare()` ascending. The comparator returns zero for a complete tie, and the implementation retains QV4's existing full-sort path because the installed runtime does not preserve source order for every larger tied fixture.

Matching semantics include NFKD lowercase normalization with combining-mark removal, punctuation-separated search words, acronym prefix matching, subsequence fuzzy matching, multi-token all-token matching, a leading `!` to include curated hidden entries, usage scoring, and optional boosted entries. These semantics must not change.

## Plan of Work

### Wi-Fi policy and implementation

Add `.config/quickshell/services/WifiModelPolicy.js`. Its first line is `.pragma library` and it has no imports. Move only pure comparison policy into it:

    function preferDisplayedCandidate(candidate, current)
    function compareRows(left, right)
    function rowsEquivalent(left, right)
    function listsEquivalent(left, right)

Both arguments to `preferDisplayedCandidate(candidate, current)` are winner records with exactly this shape:

    {
      sourceNetwork,
      signal,
      active,
      known
    }

`current` may additionally be null before a key has a winner. The function returns true exactly when there is no current winner, candidate signal is greater, candidate is active while current is inactive, or candidate is known while current is unknown. It does not inspect display labels, security, or connection-target password policy; the caller already partitions by SSID and security key.

`compareRows()` encodes the current five sort keys and returns zero when all compare equal, preserving the previous comparator and full-sort path. `rowsEquivalent()` compares every published role and requires strict identity equality for `sourceNetwork`. `listsEquivalent()` compares length, order, and row equivalence.

In `.config/quickshell/services/WifiService.qml`, add this exact same-directory import after module imports:

    import "WifiModelPolicy.js" as WifiModelPolicy

Add `.config/quickshell/tests/tst_wifi_model_policy.qml` with these exact imports:

    import QtQuick
    import QtTest
    import "../services/WifiModelPolicy.js" as WifiModelPolicy

Cover the order-sensitive replacement rule with exact winner-record arguments, exact sorting, role and source identity equality, unchanged-list detection, and a complete two-row sort tie where the comparator returns zero and the fixture retains input order.

In `.config/quickshell/services/WifiService.qml`, add:

    property bool refreshScheduled: false

Add `scheduleRefresh()` and `flushScheduledRefresh()`. `scheduleRefresh()` returns if already scheduled, otherwise sets the flag and calls `Qt.callLater(root.flushScheduledRefresh)`. Qt already coalesces identical calls to `root.flushScheduledRefresh`; the flag additionally covers callers with different origins and permits immediate refresh supersession. `flushScheduledRefresh()` returns if the flag was cleared by an immediate refresh; otherwise it clears the flag and calls `refresh()`. At the start of `refresh()`, clear `refreshScheduled`.

Route global Wi-Fi, device, collection, and per-network property signals through `scheduleRefresh()`. Replace the anonymous `Qt.callLater(function () { root.refresh(); })` in `connectNetwork()` with `scheduleRefresh()`. Keep immediate refreshes in explicit operations where current state or error recovery depends on them. Document every remaining direct `refresh()` call.

Refactor `networkList(device)` in two phases. First select the winning source network per SSID and security key using current source order and exact `preferDisplayedCandidate` policy. Do not use `betterConnectionTarget()`.

Second, build output rows from winning source objects. Index current `root.networks` by the same key. Before allocating a row, compare the previous row against all values derived from the winning source. Reuse the previous row object only if every published role and `sourceNetwork` identity match. Otherwise create a new row with the existing schema.

Sort the resulting array with `WifiModelPolicy.compareRows`. In `refresh()`, assign `networks = nextNetworks` only when `WifiModelPolicy.listsEquivalent(networks, nextNetworks)` is false. For adapter-missing and disabled paths, assign an empty array only when the current network list is nonempty.

Do not suppress changes to `connectedSsid`, `connectedSignal`, `networkStateChanging`, errors, pending connection state, or operation state. Ordinary QML scalar assignments already avoid notify signals when equal.

### Launcher policy and implementation

Add `.config/quickshell/LauncherSearchPolicy.js`. Its first line is `.pragma library` and it has no imports. Move pure normalization, query parsing, field scoring, entry-record construction from plain values, curation matching, and rank comparison into it while preserving formulas exactly.

In `.config/quickshell/LauncherSearchModel.qml`, add this exact same-directory import after module imports:

    import "LauncherSearchPolicy.js" as LauncherSearchPolicy

A cached entry record contains `entry`, `sourceIndex`, `key`, `matchKeys`, normalized name, normalized desktop ID, normalized generic name, normalized comment, normalized keywords, normalized icon, cached field descriptors, `sortKey`, and mutable ranking fields `score`, `textScore`, `usage`, `boost`, and `lastLaunchSerial`.

Each cached field descriptor contains normalized `text`, cached `acronym`, and its unchanged base score: 500 for name, 340 for generic name, 260 for keywords, 200 for desktop ID, and 120 for comment.

Build cached records in source order. Preserve the current first-entry duplicate rule by marking a key seen before hidden filtering. Hidden filtering remains query-dependent because `!` changes whether curated hidden records are included.

Add cached normalized lookup sets for `hiddenEntries` and `boostedEntries`. Rebuild only the affected lookup when the corresponding property changes.

Add these state properties to `.config/quickshell/LauncherSearchModel.qml`:

    property bool refreshScheduled: false
    property bool entryCacheDirty: true
    property bool hiddenLookupDirty: true
    property bool boostedLookupDirty: true
    property var cachedEntryRecords: []
    property var hiddenLookup: ({})
    property var boostedLookup: ({})

Add `scheduleRefresh()`, `flushScheduledRefresh()`, `invalidateEntryCache()`, `rebuildEntryCache()`, and lookup rebuild functions. `DesktopEntries.onApplicationsChanged` invalidates entry cache and schedules one refresh. Query and limit changes schedule refresh without invalidating entry records. Hidden and boosted changes invalidate only their lookup and schedule refresh.

Treat `DesktopEntries.applicationsChanged` as the complete cache-generation boundary, matching current Quickshell source behavior. Its handler calls `invalidateEntryCache()`, which marks the cache dirty and schedules one refresh. `rebuildEntryCache()` reads a fresh `DesktopEntries.applications.values` generation. Do not add an entry signal probe, per-entry `Instantiator`, or per-entry `Connections` tracker.

For each refresh, parse usage state once and iterate cached records in source order. Score normalized cached fields without allocating a new field array or normalized string. Mutate cached record ranking fields for the current query. Push matching cached record references into a ranking array and use the unchanged full comparator and QV4 sort path. Retain source index for policy evidence, but do not add it as a final comparator tie because that changes observed complete-tie ordering on Qt 6.11.1.

After sorting, build the limited entry result array. Publish it only if length, order, or entry QObject identities differ from `results`.

Add `.config/quickshell/tests/tst_launcher_search_policy.qml` with these exact imports:

    import QtQuick
    import QtTest
    import "../LauncherSearchPolicy.js" as LauncherSearchPolicy

Test normalization and leading-`!` query parsing, exact scoring values, curation match keys, every comparator tie level, the comparator's zero result for a complete tie, and the installed runtime's full-sort prefix oracle:

    fixtures.slice().sort(compareRanked).slice(0, limit)

Use deterministic fixtures with duplicate scores and sort keys. Test limits zero, one, values below and above fixture length, and a deterministic pseudo-random rank corpus. The test must not use wall-clock usage scoring or live desktop entries.

Do not implement top-K merely because `limit` is smaller than all applications. The Qt 6.11.1/QV4 tie-order test failed the equivalence prerequisite, so this implementation retains full sort.

Change `recordLaunch()` to save usage and call `scheduleRefresh()` rather than immediate `refresh()`. Component completion and `DesktopEntries.applicationsChanged` also schedule. Preserve a public immediate `refresh()` only if another caller still needs it; otherwise make internal execution `refreshNow()` and expose `scheduleRefresh()` as the normal entry.

In `.config/quickshell/Launcher.qml`, remove `refreshLauncherResults()` if it has no remaining caller. At the end of `closeLauncher()`, after assigning the empty query and resetting launcher state, call `launcherSearch.scheduleRefresh()` unconditionally. If changing a nonempty query already called the same scheduler, the scheduler guard and `Qt.callLater` identity coalesce both requests. If query was already empty and no usage update occurred, the explicit call still guarantees exactly one refresh from final close state. `Launcher.qml` calls the model method directly and receives no new JavaScript import.

## Milestones

### Milestone 1: Lock down Wi-Fi result semantics

Create `.config/quickshell/services/WifiModelPolicy.js` and `.config/quickshell/tests/tst_wifi_model_policy.qml` before refactoring the service. At the end of this milestone, the unusual order-sensitive dedup rule, row sort, and equality definition are executable specifications.

Run:

    qmltestrunner -input tests/tst_wifi_model_policy.qml -o -,txt

Expect six passes: initialization, four policy tests, and cleanup.

### Milestone 2: Coalesce Wi-Fi work and preserve row identity

Add the scheduler, route signals, reuse unchanged rows, and suppress equivalent model assignment. At the end of this milestone, existing identical `Qt.callLater` calls still benefit from Qt's built-in coalescing, while the explicit guard unifies mixed direct, anonymous, and named deferred paths.

Exercise scans, signal changes, known and connected changes, connection failures, adapter absence, and enabled state. Confirm displayed results remain exactly equivalent at the policy level and behaviorally equivalent in the popover.

### Milestone 3: Lock down launcher ranking semantics

Create `.config/quickshell/LauncherSearchPolicy.js` by moving formulas without changing them, and add deterministic scoring and comparator tests. Keep runtime full sort. At the end of this milestone, helper full ordering must match pre-refactor behavior.

Run:

    qmltestrunner -input tests/tst_launcher_search_policy.qml -o -,txt

Expect seven passes: initialization, five policy tests, and cleanup.

### Milestone 4: Cache immutable launcher data and reuse ranking records

Add cache invalidation, normalized records, scheduled refresh, cached ranking-record mutation, full sort over record references, and result identity suppression. Replace the old immediate close refresh with unconditional guarded `launcherSearch.scheduleRefresh()` only after scheduled paths are covered.

At the end of this milestone, manual queries and deterministic fixtures retain exact ranking while avoiding per-query normalization and rank-object construction.

### Milestone 5: Evaluate exact top-K only if justified

This milestone retained full sort. A deterministic fixture showed that Qt 6.11.1/QV4 can reorder complete ties in a larger sort, preventing a separate bounded selector from safely reproducing the current output order. No top-K code was added.

### Milestone 6: Validate and measure without false precision

Run lint and the full suite, exercise live Wi-Fi and launcher IPC, and collect available process evidence. If QML profiling becomes available at a natural debug-enabled start, compare JavaScript memory and binding or signal activity under identical workloads. Do not impose a noisy timing or RSS threshold on deterministic tests.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`.

1. Confirm versions and baseline:

       git --git-dir=/home/m4rw3r/.cfg --work-tree=/home/m4rw3r status --short --untracked-files=all -- .
       qs --version
       qmllint --version
       qmltestrunner -input tests -o -,txt

   The implementation baseline was Quickshell 0.3.0, Qt 6.11.1, 29 passing tests, and 5 expected plugin-dependent skips.

2. Add `services/WifiModelPolicy.js` and `tests/tst_wifi_model_policy.qml`.

3. Run:

       qmltestrunner -input tests/tst_wifi_model_policy.qml -o -,txt

   Expect:

       Totals: 6 passed, 0 failed, 0 skipped, 0 blacklisted

4. Refactor `services/WifiService.qml` according to the Wi-Fi portion of `Plan of Work`.

5. Lint Wi-Fi files:

       qmllint services/WifiService.qml controlcenter/WifiPopover.qml

   Expect exit status zero. The current service emits the known `enabled` shadow and pre-existing unqualified per-network delegate-access warnings. Do not broaden this performance change by renaming the public property or delegate structure unless separately approved. No warning from changed scheduler, reuse, or policy expressions is acceptable.

6. Add `LauncherSearchPolicy.js` and `tests/tst_launcher_search_policy.qml`.

7. Run:

       qmltestrunner -input tests/tst_launcher_search_policy.qml -o -,txt

   Expect:

       Totals: 7 passed, 0 failed, 0 skipped, 0 blacklisted

8. Refactor `LauncherSearchModel.qml` while retaining full sort as the runtime oracle.

9. Edit `Launcher.qml` to remove the immediate refresh helper and replace its close-time use with an unconditional `launcherSearch.scheduleRefresh()` call.

10. Lint:

       qmllint Launcher.qml LauncherSearchModel.qml

   Expect exit status zero with no new warnings.

11. Run all tests:

       qmltestrunner -input tests -o -,txt

   This plan added thirteen dedicated passes. The final result was 42 passed, 0 failed, and 5 expected plugin-dependent skips.

12. Exercise Wi-Fi without changing networks unnecessarily:

       qs ipc call ui showControlCenter
       nmcli device wifi rescan
       nmcli -f IN-USE,SSID,SECURITY,SIGNAL device wifi list

   Open the Wi-Fi popover, compare deduplication and ordering, close it, rescan, and reopen it. Use an existing saved network for connect or disconnect testing only if disrupting connectivity is acceptable.

13. Exercise launcher queries:

       qs ipc call launcher search firefox
       qs ipc call launcher close
       qs ipc call launcher search term
       qs ipc call launcher close
       qs ipc call launcher search '!btop'
       qs ipc call launcher close
       qs ipc call launcher open
       qs ipc call launcher close

   Replace `firefox` and `term` with known local entries if needed. Record the ordered first page before and after implementation for the same usage-state file.

14. Capture process metrics:

       systemctl --user show quickshell.service \
         -p MainPID \
         -p MemoryCurrent \
         -p MemoryPeak \
         -p MemorySwapCurrent \
         -p TasksCurrent

       pid="$(systemctl --user show quickshell.service -p MainPID --value)"
       rg '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
       rg '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"

15. If a future natural start exposes a QML debug port, capture a workload trace without changing the production service solely for measurement:

       qmlprofiler --attach localhost --port <debug-port> \
         --include javascript,memory,creating,binding,handlingsignal \
         --output /tmp/quickshell-allocation.qtd

   Do not run this command against the current process unless QML debugging was already enabled.

16. Update living sections and the revision note with test output, signal-probe results, and measurement limitations encountered.

## Validation and Acceptance

The Wi-Fi policy test must call `preferDisplayedCandidate()` only with null or winner records shaped as `{sourceNetwork, signal, active, known}`. It must prove that a stronger candidate can replace an active or known row under the existing OR rule, a later active candidate can replace an inactive stronger candidate, and a later known candidate can replace an unknown stronger candidate. It must prove sort order remains active, known, signal, SSID, then BSSID. A complete comparator tie must return zero, and the two-item fixture must retain its input order. Equality must compare every published role, require the same `sourceNetwork` object, and remain order-sensitive at list level.

Wi-Fi runtime acceptance requires an event burst to produce no more than one pending guarded deferred refresh, while recognizing that identical `Qt.callLater` calls were already coalesced by Qt. An explicit immediate refresh must clear the scheduled flag so queued flush becomes a no-op. Scanner, connected, known, state, state-changing, signal-strength, security, insertion, removal, enabled, and hardware-enabled changes must still update derived state. `connectionFailed` must still report errors using the original network object.

Wi-Fi rows must retain exact schema, deduplication, and sorting. Equivalent refreshes must not replace `networks`. A changed row receives a new row object unless every role and source identity are unchanged; unchanged rows are reused even when another row changes. Adapter loss, Wi-Fi disablement, and hardware block still clear list and connected state. Scanning, connecting open, known, and PSK networks, unsupported-security errors, and pending-operation behavior remain unchanged.

The launcher policy test must prove NFKD normalization, combining-mark removal, lowercase behavior, word splitting, and leading-`!` parsing. Exact, prefix, substring, acronym, fuzzy subsequence, and no-match scores retain current numeric values. Multi-token matching requires every token and sums unchanged token scores. Hidden and boosted curation keys include desktop IDs with and without `.desktop`, entry key, name, generic name, and icon exactly as before.

Launcher rank comparison must apply total score, text score, boost, usage, last launch serial, and normalized locale sort key in that order, then return zero for a complete tie. The exact existing full-sort path must remain because Qt 6.11.1/QV4 does not preserve source order for every larger tied fixture. Limits zero, values below and above match count, duplicate entry keys, hidden entries, boosts, usage ties, and equal sort keys must be covered.

Launcher runtime acceptance requires empty and nonempty queries to return identical ordering to baseline. `!query` includes curated hidden entries exactly as before. Duplicate keys preserve the first source entry and are marked seen before hidden filtering. `limit` still determines the complete result list used by every launcher page. Page count, keyboard selection, swipe navigation, End, and PageDown work through the last retained result. Recording a launch updates persisted usage and the next result calculation. Every close calls `launcherSearch.scheduleRefresh()` unconditionally; closing from a nonempty query and closing from an already-empty query each execute exactly one eventual refresh using final close state. `DesktopEntries.applicationsChanged` invalidates normalized records as the current Quickshell collection-generation boundary, with no per-entry tracker objects. Equivalent result arrays are not reassigned.

Any future top-K proposal still has an acceptance gate: for every deterministic fixture and limit, its output entries must be strictly identity-equal and order-equal to `fixtures.slice().sort(compareRanked).slice(0, limit)`. Approximate equality, score-only equality, or matching only the first visible page is insufficient. The current QV4 complete-tie result fails this gate, so full sort is the accepted implementation.

Do not set a hard RSS, latency, or allocation threshold in unit tests. QML test timing varies with CPU frequency, filesystem caches, desktop-entry count, Wi-Fi traffic, and garbage collection.

Process RSS and PSS measure retained pages, shared libraries, graphics allocations, and allocator arenas, not JavaScript allocation rate. A successful churn reduction may leave idle RSS unchanged.

`qmlprofiler` is installed, but it requires a QML-debug-enabled target. The current service must not be restarted solely to profile it. If a clean debug-enabled natural run becomes available, compare identical workloads: ten Wi-Fi rescan or update bursts, opening and closing the Wi-Fi popover, typing the same launcher queries, clearing and reopening the launcher, and waiting one minute afterward. Compare JavaScript memory events, object creation, binding evaluations, and signal handling. Treat lower temporary allocation and fewer refresh executions as primary evidence; PSS and private anonymous memory are secondary.

## Idempotence and Recovery

All source changes are declarative and repeatable. Policy helpers do not mutate input fixtures or service-owned `.values` lists.

`scheduleRefresh()` is idempotent within an event-loop turn. Repeated calls leave one pending callback, consistent with and stricter across call origins than Qt's existing identical-call coalescing. Calling immediate `refresh()` before that callback clears the flag, making the callback harmless.

Cache rebuilds replace the complete cache from current `DesktopEntries.applications.values`; running them repeatedly produces equivalent records. Curation lookup rebuilds are also complete replacements.

Cached ranking records may retain mutable score fields, but every field used by the comparator must be overwritten before a record enters the current ranking array. Never rely on a score left by a previous query.

If a future top-K result differs from full sort, keep the exact full-sort runtime path, preserve the failing fixture, and either fix the selector or discard it. Correctness is not optional.

If launcher results become stale after an applications-model rebuild, verify `DesktopEntries.onApplicationsChanged` calls `invalidateEntryCache()` and that `rebuildEntryCache()` reads the current `.values` generation. Do not add per-entry trackers or disable caching globally before checking that boundary.

If Wi-Fi updates become stale, verify every existing per-network signal still calls `scheduleRefresh()` and that `Instantiator` remains modeled on `currentWifiDevice.networks`. Do not remove result-relevant trackers.

If live reload encounters a syntax or binding error, fix the file and save again. Do not restart Quickshell. Close transient surfaces with:

    qs ipc call launcher close
    qs ipc call ui hideControlCenter

## Artifacts and Notes

The Wi-Fi scheduling state machine is:

    idle:
        refreshScheduled = false

    scheduleRefresh():
        false -> true and queue flush
        true -> no-op

    flushScheduledRefresh():
        false -> queued work was superseded; no-op
        true -> false, then refresh

    immediate refresh():
        refreshScheduled = false
        derive current state now

Qt already removes repeated pending calls with the same function and arguments. The explicit state machine adds cross-origin consistency and immediate-refresh cancellation; it does not claim to optimize repeated identical calls that Qt had already collapsed.

The launcher comparator is:

    compare total score descending
    compare text score descending
    compare boost descending
    compare usage descending
    compare last launch serial descending
    compare normalized sort key ascending with localeCompare
    return zero when all comparisons tie and retain the existing QV4 full-sort path

Full sort is the runtime algorithm and permanent correctness oracle. Top-K was rejected because exact full-sort-prefix equivalence was not provable on the installed QV4 runtime.

The final test result is:

    Totals: 42 passed, 0 failed, 5 skipped, 0 blacklisted

Current Wi-Fi lint reports the pre-existing public-property warning and unqualified accesses inside the per-network delegate:

    Member "enabled" shadows member "enabled" from base type "QQuickItem"

This plan does not rename that public API or restructure the existing delegate solely to silence unrelated warnings. Launcher files and new policy tests lint cleanly.

## Interfaces and Dependencies

Add `.config/quickshell/services/WifiModelPolicy.js` with:

    function preferDisplayedCandidate(candidate, current): bool
    function compareRows(left, right): int
    function rowsEquivalent(left, right): bool
    function listsEquivalent(left, right): bool

`preferDisplayedCandidate()` accepts null or winner records shaped exactly as `{sourceNetwork, signal, active, known}`.

Import the Wi-Fi policy exactly as follows:

    .config/quickshell/services/WifiService.qml:
        import "WifiModelPolicy.js" as WifiModelPolicy

    .config/quickshell/tests/tst_wifi_model_policy.qml:
        import QtQuick
        import QtTest
        import "../services/WifiModelPolicy.js" as WifiModelPolicy

In `.config/quickshell/services/WifiService.qml`, add:

    property bool refreshScheduled
    function scheduleRefresh(): void
    function flushScheduledRefresh(): void

Retain existing public interfaces and result schema:

    property bool ready
    readonly property bool enabled
    readonly property bool hardwareEnabled
    readonly property bool scanning
    readonly property bool busy
    property string connectedSsid
    property int connectedSignal
    property var networks
    property string lastError
    function refresh(): void
    function showMenu(): void
    function scan(): void
    function setEnabledState(nextState): void
    function connectNetwork(target, password): void

Add `.config/quickshell/LauncherSearchPolicy.js` with pure functions for:

    normalizeText(value)
    searchWords(value)
    searchAcronym(value)
    parseQuery(rawQuery)
    buildEntryRecord(entry, sourceIndex)
    buildCurationLookup(list)
    snapshotCurationList(list)
    curationListMatchesSnapshot(list, snapshot)
    matchesCuration(record, lookup)
    scoreEntryText(record, normalizedQuery, queryWords)
    compareRanked(left, right)
    sameEntryList(left, right)

Import the launcher policy exactly as follows:

    .config/quickshell/LauncherSearchModel.qml:
        import "LauncherSearchPolicy.js" as LauncherSearchPolicy

    .config/quickshell/tests/tst_launcher_search_policy.qml:
        import QtQuick
        import QtTest
        import "../LauncherSearchPolicy.js" as LauncherSearchPolicy

If exact top-K is later pursued, add its interface only after tests define full-sort equivalence. Do not include an approximate selector in the required interface.

In `.config/quickshell/LauncherSearchModel.qml`, add:

    property bool refreshScheduled
    property bool entryCacheDirty
    property bool hiddenLookupDirty
    property bool boostedLookupDirty
    property var cachedEntryRecords
    property var hiddenLookup
    property var boostedLookup
    property var hiddenEntriesSnapshot
    property var boostedEntriesSnapshot

    function scheduleRefresh(): void
    function flushScheduledRefresh(): void
    function invalidateEntryCache(): void
    function rebuildEntryCache(): void
    function refreshNow(): void

Retain public behavior for:

    property string query
    property int limit
    property var results
    property var hiddenEntries
    property var boostedEntries
    function recordLaunch(entry): void

`.config/quickshell/Launcher.qml` calls `launcherSearch.scheduleRefresh()` unconditionally from `closeLauncher()` after state reset. `DesktopEntries.applicationsChanged` is the only desktop-entry cache invalidation boundary; no per-entry tracker interface is added.

Dependencies remain Qt Quick, Quickshell Networking, Quickshell DesktopEntries, `PersistentProperties`, and Qt's JavaScript runtime. No third-party dependency is required.

Revision note: initial draft written on 2026-07-14 after resolving existing `Qt.callLater` same-function coalescing, mixed immediate and deferred Wi-Fi paths, per-network QObject signal requirements, exact order-sensitive Wi-Fi deduplication, identical-result suppression, launcher cache invalidation, stable full-sort ranking semantics, and the requirement that any top-K replacement prove exact full-sort-prefix equivalence before adoption.

Revision note: revised on 2026-07-14 to prescribe exact runtime and test imports, define Qt and memory terminology, use `DesktopEntries.applicationsChanged` as the current Quickshell cache boundary without signal probes or per-entry trackers, specify Wi-Fi winner-record arguments and stable complete-tie testing, make launcher close schedule one unconditional guarded refresh, correct the bare-repository status command, and retain full sort unless exact top-K prefix equivalence is proved.

Revision note: implemented and validated on 2026-07-20. Updated the plan with the 29-pass baseline and 42-pass final suite, existing lint warnings, guarded schedulers, Wi-Fi row and array reuse, launcher record and lookup caches including in-place curation mutation detection, live IPC and reload evidence, process metrics, the unavailable debug-profiler limitation, and the Qt 6.11.1/QV4 complete-tie behavior that caused top-K to be rejected while retaining the exact full-sort path.
