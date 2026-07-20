# Gate closed popover and inactive tray delegate models

This ExecPlan is a living document. The sections `Progress`, `Surprises & Discoveries`, `Decision Log`, and `Outcomes & Retrospective` must be kept up to date as work proceeds.

This plan is maintained in accordance with `.config/opencode/skills/execplans/SKILL.md`, relative to the home-directory dotfiles work tree.

## Purpose / Big Picture

After this change, closing a control-center popover will release its Wi-Fi, Bluetooth, audio-output, power, profile, or lighting delegates instead of merely hiding them. Likewise, only the tray rail currently capable of being shown will instantiate visual tray-item delegates, even though the shell retains two tray hosts for placement and native-menu parenting.

Users should observe no behavioral or visual difference when a popover or tray rail is open. The improvement is that closed popovers and inactive tray hosts no longer retain one visual delegate per service object. This matters most when many Bluetooth devices, Wi-Fi networks, PipeWire nodes, or tray items are present.

## Progress

- [x] (2026-07-14 18:45Z) Read `.config/AGENTS.md`, `.config/quickshell/AGENTS.md`, `.config/opencode/skills/execplans/SKILL.md`, all target popovers, both tray hosts, tray state tracking, relevant service components, the current test suite, and installed Quickshell QML type metadata.
- [x] (2026-07-14 18:45Z) Resolved the architecture: gate models rather than relying on `visible`, filter service QObject lists before visual delegation, preserve the two tray hosts, and keep the single nonvisual tray tracker resident.
- [x] (2026-07-20 06:59Z) Re-read the live work tree, confirmed the companion tray now lives in `ControlCenterHost.qml`, and recorded a baseline of 16 passes, zero failures, and five environment-dependent skips.
- [x] (2026-07-20 06:59Z) Added and tested the pure delegate-model policy helper; its dedicated suite reports six passes and zero failures.
- [x] (2026-07-20 07:01Z) Gated every closed-popover repeater and filtered Bluetooth and PipeWire service objects before delegation; the changed popovers lint cleanly and the policy suite still reports six passes.
- [x] (2026-07-20 07:02Z) Gated the three tray-item repeaters from the active host while preserving central attention tracking; `shell.qml`, `ControlCenterHost.qml`, and `TrayRail.qml` lint cleanly.
- [x] (2026-07-20 07:11Z) Ran full lint, deterministic tests, IPC smoke tests, journal checks, lifecycle checks, and live visual host checks. Lint produced no output; tests reported 22 passes, zero failures, and five unchanged environment-dependent skips; the host unloaded with zero pending operations.
- [ ] Record before/after measurements at a natural clean Quickshell start. A post-live-reload snapshot was recorded on 2026-07-20; the controlled comparison remains deferred until Quickshell next starts naturally because this work must not restart it.

## Surprises & Discoveries

- Observation: setting a delegate or its parent to `visible: false` does not prevent a `Repeater` from constructing that delegate.
  Evidence: before implementation, `.config/quickshell/controlcenter/BluetoothPopover.qml` repeated the complete device list twice and selected connected versus available rows with delegate-level `visible` bindings. `.config/quickshell/controlcenter/OutputsPopover.qml` repeated every `Pipewire.nodes` object and hid non-output nodes inside the delegate.

- Observation: closed `FocusPopup` content remains constructed.
  Evidence: `.config/quickshell/ui/controls/FocusPopup.qml` exposes its default content through `contentHost.data`; changing `open` only changes the `PopupWindow.visible` property in `syncVisible()`.

- Observation: Wi-Fi rows are plain JavaScript objects, while Bluetooth, PipeWire, and tray entries are QObjects from Quickshell system-service models.
  Evidence: `.config/quickshell/services/WifiService.qml` publishes `property var networks: []`. Installed Quickshell type metadata declares `BluetoothAdapter.devices`, `Pipewire.nodes`, and `SystemTray.items` as `UntypedObjectModel`, whose `.values` property is a reactive `QObjectList`.

- Observation: PipeWire output classification is safe to perform before delegation.
  Evidence: installed `quickshell-service-pipewire.qmltypes` declares `PwNode.isSink`, `PwNode.isStream`, and `PwNode.audio` as constant for the lifetime of a node object. Membership changes are reported by `UntypedObjectModel.valuesChanged`.

- Observation: Bluetooth connection membership is dynamic and must remain reactive.
  Evidence: installed `quickshell-bluetooth.qmltypes` declares `BluetoothDevice.connected` with `connectedChanged`. A model-building binding that reads `device.connected` will therefore be reevaluated when a device moves between connected and available buckets.

- Observation: the two tray rails cannot simply be merged without revisiting native-menu parenting and input-window placement.
  Evidence: `.config/quickshell/shell.qml` uses the standalone `trayWindow` as the native menu parent outside the control center, while `.config/quickshell/ControlCenterHost.qml` uses `controlCenterWindow` as the menu parent for the companion rail.

- Observation: `TrayStateController.Instantiator` is not redundant visual delegation.
  Evidence: `.config/quickshell/TrayStateController.qml` uses one hidden tracker per `SystemTrayItem` to observe `statusChanged` and `ready`, update attention counts, and make a hidden tray peek automatically. Removing or gating it would break attention-triggered visibility.

- Observation: the companion tray host moved after this plan was drafted.
  Evidence: the current `.config/quickshell/shell.qml` constructs only `standaloneTray`; `.config/quickshell/ControlCenterHost.qml` constructs `companionTray` inside `controlCenterWindow`, so its active-model binding belongs there.

- Observation: the current full-suite baseline differs from the draft count because data-driven test rows are counted individually and some Quickshell plugins are unavailable to `qmltestrunner`.
  Evidence: `qmltestrunner -input tests -o -,txt` reported `Totals: 16 passed, 0 failed, 5 skipped, 0 blacklisted` before implementation.

- Observation: live reload accepted every implementation edit without new QML diagnostics.
  Evidence: the service journal recorded `Reloading configuration...` followed by `Configuration Loaded`; the only warnings were pre-existing generated `IpcHandler` property-change signals in `Launcher.qml` and `shell.qml`.

- Observation: the lazy control-center host still releases after the active tray delegates move back to the standalone host.
  Evidence: after `ui hideControlCenter` and `tray close`, `ui controlCenterLoaded` returned `false` and `ui controlCenterPendingOperations` returned `0`.

## Decision Log

- Decision: gate repeater models directly and do not use delegate `visible` as lifecycle control.
  Rationale: a zero-length or empty model prevents creation, whereas visibility only suppresses rendering.
  Date/Author: 2026-07-14 / OpenCode

- Decision: add one pure helper, `.config/quickshell/DelegateModelPolicy.js`, that gates arrays and filters Bluetooth, PipeWire, and tray QObjects without wrapping or copying those QObjects.
  Rationale: preserving the original QObject identity keeps methods, signals, native-menu operations, and equality checks intact while making the policy deterministic and testable.
  Date/Author: 2026-07-14 / OpenCode

- Decision: retain both tray host components but add an explicit `delegateModelActive` input to `TrayRail`.
  Rationale: the two windows solve distinct placement and menu-parenting problems. Only their repeated item content is wasteful while inactive.
  Date/Author: 2026-07-14 / OpenCode

- Decision: leave `TrayStateController.Instantiator` permanently active.
  Rationale: it is the one source of tray status observation and is required even when no tray surface is visible.
  Date/Author: 2026-07-14 / OpenCode

- Decision: filter Bluetooth and PipeWire values before delegation rather than adding a generic proxy model.
  Rationale: the installed services expose stable `.values` QObject lists, the predicates are small, and a JavaScript array of the original QObjects avoids additional proxy delegates or wrapper objects.
  Date/Author: 2026-07-14 / OpenCode

- Decision: gate the fixed power, profile, and lighting models too, despite their small sizes.
  Rationale: the rule should be consistent for every closed popover, and the edit is trivial.
  Date/Author: 2026-07-14 / OpenCode

- Decision: bind the companion tray's model gate in `ControlCenterHost.qml` rather than moving the host back into `shell.qml`.
  Rationale: this preserves the current lazy control-center ownership and native-menu parent while implementing the same mutually exclusive host policy intended by the draft.
  Date/Author: 2026-07-20 / OpenCode

## Outcomes & Retrospective

The implementation now gates every target repeated model, preserves service QObject identity through filtering, and activates tray-item delegates only in the usable host. Dedicated tests prove inactive gating, ordering, and identity; full lint and tests pass; IPC and live screenshots show the companion and standalone tray hosts taking turns without visible duplication; and the control-center host still unloads cleanly.

Service-mutating and destructive actions such as connecting to a network, changing the default audio sink, suspending, restarting, or powering off were intentionally not invoked during automated acceptance. Their handlers were left unchanged. A controlled clean-start memory comparison remains outstanding; the live-reload snapshot is useful context but not causal proof because the QML engine and allocator may retain freed pages.

## Context and Orientation

The dotfiles work tree is rooted at `/home/m4rw3r`, and this Quickshell configuration is rooted at `.config/quickshell`. Commands in this plan run from `/home/m4rw3r/.config/quickshell`. Quickshell is a QML-based shell framework and is already running. `.config/quickshell/AGENTS.md` explicitly prohibits restarting it.

A delegate is the QML object tree created once for each row in a model. A visual model is the collection consumed by `Repeater`, `ListView`, or `Instantiator` to create delegates. A service model in this plan means a collection owned by a Quickshell system service, such as `SystemTray.items`, `Pipewire.nodes`, or `BluetoothAdapter.devices`; it is data and service-object ownership, not a visual delegate tree. A closed or invisible parent does not automatically destroy delegates.

A QObject is an instance of Qt's base object type. It can expose properties, change signals, and callable methods to QML. Preserving QObject identity means passing the same service object through filtering rather than copying its visible values into a new plain JavaScript object. A `QAbstractListModel` is Qt's standard row-model interface for exposing a changing list to QML views. Quickshell's `UntypedObjectModel` implements that interface and additionally exposes its service QObjects through `.values`.

`.config/quickshell/ControlCenter.qml` permanently constructs seven `Controls.FocusPopup` instances. Relevant popup identifiers are `powerPopup`, `outputsPopup`, `wifiPopup`, `bluetoothPopup`, `profilePopup`, `lightingPopup`, and `notificationsPopup`. Each popup owns its body even while closed because `.config/quickshell/ui/controls/FocusPopup.qml` always retains `contentHost.data`.

The repeated models to change are `.config/quickshell/controlcenter/WifiPopover.qml` at `wifiNetworkContent`, `.config/quickshell/controlcenter/BluetoothPopover.qml` at the connected-device and available-device repeaters, `.config/quickshell/controlcenter/OutputsPopover.qml` at the `Pipewire.nodes` repeater, `.config/quickshell/controlcenter/PowerPopover.qml` at the `powerMenuEntries` repeater, `.config/quickshell/ControlCenter.qml` at the `profileOptions` and `lightingOptions` repeaters, and `.config/quickshell/TrayRail.qml` at the urgent, active, and passive tray-item repeaters.

`.config/quickshell/controlcenter/NotificationsPopover.qml` already gates its top-level history model with `popover.visible`; notification virtualization and branch lifecycle are deliberately outside this plan.

Quickshell's `UntypedObjectModel` is a `QAbstractListModel` that exposes a reactive `.values` list containing the original QObjects. It emits `valuesChanged` when membership changes. The implementation must pass these original objects through filtering rather than convert them to inert copies.

`.config/quickshell/shell.qml` constructs `standaloneTray` in `trayWindow`. The lazily loaded `.config/quickshell/ControlCenterHost.qml` constructs `companionTray` in `controlCenterWindow`. The standalone host is usable only when `trayWindow.visible` is true; the companion host is usable only while the control center is open and tray mode is not `"hidden"`. The shell keeps two hosts because tray menus need the correct parent window.

## Plan of Work

First add `.config/quickshell/DelegateModelPolicy.js`. Its first line is `.pragma library`; it has no import statements. Give it a private stable empty array. Define small functions that return that empty array when inactive and otherwise preserve source order and QObject identity.

`valuesWhenActive(active, values)` returns the original array-like value when active or the stable empty array when inactive. `bluetoothDevices(active, values, connected)` returns only non-null devices whose boolean `connected` state equals the requested state. `audioSinks(active, values)` returns only nodes for which `node.audio`, `node.isSink`, and `!node.isStream` are all true. `trayItemsWithStatus(active, values, status)` returns only non-null tray items with the requested status. Each filtering function must use an indexed loop and return original objects, not object copies.

Add `.config/quickshell/tests/tst_delegate_model_policy.qml` with these exact imports before its `TestCase`:

    import QtQuick
    import QtTest
    import "../DelegateModelPolicy.js" as DelegateModelPolicy

Test inactive gating, Bluetooth partitioning, PipeWire filtering, and tray status filtering with plain JavaScript fixture objects. Assert result order and object identity as well as values. These tests establish deterministic policy independently of live system services.

In `.config/quickshell/controlcenter/WifiPopover.qml`, add this exact JavaScript import alongside its existing relative imports:

    import "../DelegateModelPolicy.js" as DelegateModelPolicy

Add a readonly boolean such as `delegateModelsActive` that is true only when the popover is visible, the service exists, and Wi-Fi is enabled. Change the network repeater from an integer length model to an active array model:

    model: DelegateModelPolicy.valuesWhenActive(popover.delegateModelsActive, popover.wifiService.networks)

Change the delegate from `required property int index` plus an indexed lookup to `required property var modelData` and bind `network: modelData`. Remove the delegate-level `visible` fallback because the filtered model contains only valid network rows. Keep every title, subtitle, active state, enablement rule, and click action unchanged.

In `.config/quickshell/controlcenter/BluetoothPopover.qml`, add this exact import:

    import "../DelegateModelPolicy.js" as DelegateModelPolicy

Add a single open-state predicate. Derive `connectedDevices` and `availableDevices` from `bluetoothService.devices` only while the popover is visible and Bluetooth is enabled. Feed those arrays to the two repeaters. Remove `visible: device.connected` and `visible: !device.connected` from delegates, and make enablement depend only on the existing busy state. The helper's read of `device.connected` must remain inside a QML binding so `connectedChanged` moves the original QObject between arrays while the popover is open.

In `.config/quickshell/controlcenter/OutputsPopover.qml`, add this exact import:

    import "../DelegateModelPolicy.js" as DelegateModelPolicy

Derive an output-only array from `Pipewire.nodes.values` while `popover.visible` is true. Feed that array to the repeater. Remove the `shown` property and delegate `visible` test. Keep `outputNode`, labels, selected-sink state, and `Pipewire.preferredDefaultAudioSink` assignment unchanged.

In `.config/quickshell/controlcenter/PowerPopover.qml`, use an empty model while `popover.visible` is false. In `.config/quickshell/ControlCenter.qml`, gate `profileOptions` on `profilePopup.open` and gate `lightingOptions` on `lightingPopup.open && lightingService.commandAvailable`. These two files do not call the policy helper and receive no new JavaScript import. Do not gate service components themselves in this plan.

In `.config/quickshell/TrayRail.qml`, add this exact import because the helper is in the same directory:

    import "DelegateModelPolicy.js" as DelegateModelPolicy

Then add:

    property bool delegateModelActive: true

Change `itemsWithStatus(status)` so it returns an empty array immediately when `delegateModelActive` is false and otherwise delegates filtering to `DelegateModelPolicy.trayItemsWithStatus(...)`. Preserve the read of `stateController.revision` so status-only changes remain reactive. All three tray-item repeaters must receive an empty model when the host is inactive. The static close, placeholder, divider, and passive-toggle objects are not service-model delegates and need not move behind loaders.

In `.config/quickshell/shell.qml`, bind `standaloneTray.delegateModelActive` to `trayWindow.visible`. In `.config/quickshell/ControlCenterHost.qml`, bind `companionTray.delegateModelActive` to `root.panelOpen && root.trayState.mode !== "hidden"`. These conditions are mutually exclusive under the current `activeOverlay` state machine. Neither host file calls the helper or receives a new JavaScript import. Do not alter `TrayStateController`, tray mode, `panelWindow`, native menu calls, or either host window.

## Milestones

### Milestone 1: Establish deterministic model policy

Create `.config/quickshell/DelegateModelPolicy.js` and `.config/quickshell/tests/tst_delegate_model_policy.qml`. At the end of this milestone, filtering behavior is specified by tests without requiring Wi-Fi, Bluetooth, PipeWire, or tray hardware.

Run:

    qmltestrunner -input tests/tst_delegate_model_policy.qml -o -,txt

Expect six passes: initialization, four policy tests, and cleanup, with zero failures.

### Milestone 2: Stop closed popovers from constructing service delegates

Apply the Wi-Fi, Bluetooth, PipeWire, power, profile, and lighting model changes. At the end of this milestone, opening each popover constructs only rows that can be displayed, and closing it changes its repeated model to empty.

Run the policy test again and lint all changed QML files. Then open every popover and confirm its ordering and actions are unchanged.

### Milestone 3: Activate only one tray visual model

Add `delegateModelActive` to `.config/quickshell/TrayRail.qml` and bind it from the host sites in `.config/quickshell/shell.qml` and `.config/quickshell/ControlCenterHost.qml`. At the end of this milestone, attention tracking remains resident, but service-item buttons exist only in the currently usable host.

Exercise standalone peek, expanded standalone mode, companion mode, and native menus. The tray must neither disappear unexpectedly nor present duplicate activation or menu behavior.

### Milestone 4: Validate lifecycle and measure conservatively

Run the full test suite, lint, and IPC checks. Capture process metrics without restarting Quickshell. At the next natural login or service start, repeat the documented workload and compare PSS and private anonymous memory rather than treating live-reload RSS as proof.

## Concrete Steps

Work from `/home/m4rw3r/.config/quickshell`.

1. Re-read the current versions before editing because this is a live dotfiles work tree:

       git --git-dir=/home/m4rw3r/.cfg --work-tree=/home/m4rw3r status --short --untracked-files=all -- .
       qmllint --version
       qs --version

2. Create `DelegateModelPolicy.js` with the exact interface specified below.

3. Create `tests/tst_delegate_model_policy.qml` and run:

       qmltestrunner -input tests/tst_delegate_model_policy.qml -o -,txt

   Expected summary:

       Totals: 6 passed, 0 failed, 0 skipped, 0 blacklisted

4. Edit the six popover/model sites named in `Plan of Work`.

5. Edit `TrayRail.qml`, the standalone `TrayRail` binding in `shell.qml`, and the companion `TrayRail` binding in `ControlCenterHost.qml`. Do not edit `TrayStateController.qml` unless implementation evidence proves the existing revision signal is insufficient; if that happens, document the evidence and decision before expanding scope.

6. Run lint:

       qmllint shell.qml ControlCenter.qml TrayRail.qml \
         ControlCenterHost.qml \
         controlcenter/WifiPopover.qml \
         controlcenter/BluetoothPopover.qml \
         controlcenter/OutputsPopover.qml \
         controlcenter/PowerPopover.qml

   Expect exit status zero. Resolve new warnings. The current tree has an unrelated existing `services/WifiService.qml` property-shadow warning only when that file is linted; this plan does not need to touch it.

7. Run the entire test suite:

       qmltestrunner -input tests -o -,txt

   In the current baseline, 12 passes exist. This plan adds six, so expect at least 18 passes and zero failures. If other ExecPlans have added tests, the pass count may be higher.

8. Exercise shell IPC without restarting Quickshell:

       qs ipc call ui showControlCenter
       qs ipc call tray peek
       qs ipc call tray open
       qs ipc call ui hideControlCenter
       qs ipc call tray close

9. Capture read-only process metrics:

       systemctl --user show quickshell.service \
         -p MainPID \
         -p MemoryCurrent \
         -p MemoryPeak \
         -p MemorySwapCurrent \
         -p TasksCurrent

       pid="$(systemctl --user show quickshell.service -p MainPID --value)"
       rg '^(VmRSS|VmHWM|VmSwap|Threads):' "/proc/$pid/status"
       rg '^(Rss|Pss|Pss_Anon|Private_Dirty|Anonymous|Swap):' "/proc/$pid/smaps_rollup"

10. Update `Progress`, `Surprises & Discoveries`, `Decision Log`, `Outcomes & Retrospective`, and the revision note with observed evidence.

## Validation and Acceptance

Automated acceptance requires the dedicated policy test to report six passes and the full suite to report zero failures. Lint must report no new unknown-property, type, binding, or syntax warnings.

Manual popover acceptance requires all of the following behavior. Open the control center with `qs ipc call ui showControlCenter`. Open Wi-Fi and confirm its rows retain active-first, known-first, signal-descending order from `WifiService.networks`; connecting and password entry still work. Close and reopen Wi-Fi and confirm fresh scan results appear. Open Bluetooth and confirm connected devices appear only in the connected section, other devices appear only in the available section, and a device moves sections after its `connected` property changes. Open sound outputs and confirm only non-stream sink nodes appear and selecting one still changes `Pipewire.preferredDefaultAudioSink`. Open power, profile, and lighting and confirm every fixed action remains present and performs the same operation. Repeatedly switch between popovers and confirm no stale row from a previous section remains.

Manual tray acceptance requires `qs ipc call tray peek` to show the standalone peek with usable urgent buttons and `qs ipc call tray open` to show active items and the passive-item affordance. Opening the control center must move the tray to the companion host without duplicate visible items. Closing the control center must preserve or collapse tray state according to `TrayStateController.userPinned`. Normal, menu-only, and split default/menu actions must remain functional. Attention arriving while both visual hosts are inactive must still cause a peek, proving `TrayStateController.Instantiator` remained active.

The structural acceptance criterion is that every target repeated model evaluates to an empty array while its popover or host is inactive. Do not accept an implementation that merely adds more `visible` conditions.

Memory acceptance is comparative, not an absolute threshold. RSS, or resident set size, counts physical pages currently mapped into the process and includes shared pages at their full size. PSS, or proportional set size, divides shared pages among processes and is therefore more useful for cross-process comparison. On the next natural clean start, use the same number of service objects and the same open/close workload before and after. A reduction in PSS or private anonymous memory is useful evidence, but lack of a visible RSS reduction is not failure if model lifecycle and functional tests prove delegates are no longer instantiated.

`qmlprofiler` is installed, but it can attach only to a QML-debug-enabled process. The already-running service is not assumed to expose a debug port, and this plan must not restart it. Live reload, Qt caches, image caches, allocator arenas, and retained pages make immediate RSS unsuitable for proving released QML object counts.

## Idempotence and Recovery

The edits are declarative and safe to apply repeatedly. The helper returns new filtered arrays only for active filtered models and a stable empty array while inactive; it must never mutate a system service's `.values` list.

Tests, lint, IPC show/open/close commands, `nmcli` inspection, and `/proc` reads are repeatable. Tray `open`, `peek`, and `close` intentionally alter only transient UI state.

If a popover opens with zero rows, first check its active predicate and whether `.values` was used for `UntypedObjectModel`. Restore the model binding, not delegate visibility. If Bluetooth rows do not move after connection changes, ensure the bucket-building binding reads `device.connected` and was not replaced by a one-time assignment.

If tray items disappear entirely, set `delegateModelActive: true` temporarily in one host only to isolate the host binding, then restore the intended binding after diagnosis. Do not duplicate or remove `TrayStateController.Instantiator`.

If a QML edit breaks live reload, correct the file and save again. Do not stop or restart Quickshell. Use `qs ipc call tray close` and `qs ipc call ui hideControlCenter` to reset transient UI state after recovery.

## Artifacts and Notes

The intended host matrix is:

    activeOverlay="" and tray mode visible:
        standaloneTray.delegateModelActive = true
        companionTray.delegateModelActive = false

    activeOverlay="controlCenter" and tray mode visible:
        standaloneTray.delegateModelActive = false
        companionTray.delegateModelActive = true

    launcher/gallery active, or tray mode hidden:
        standaloneTray.delegateModelActive = false
        companionTray.delegateModelActive = false

`TrayStateController.Instantiator` remains active in all three cases.

The installed Quickshell 0.3.0 metadata used to resolve this design is located at:

    /usr/lib64/qt6/qml/Quickshell/quickshell-core.qmltypes
    /usr/lib64/qt6/qml/Quickshell/Bluetooth/quickshell-bluetooth.qmltypes
    /usr/lib64/qt6/qml/Quickshell/Networking/quickshell-network.qmltypes
    /usr/lib64/qt6/qml/Quickshell/Services/Pipewire/quickshell-service-pipewire.qmltypes
    /usr/lib64/qt6/qml/Quickshell/Services/SystemTray/quickshell-service-statusnotifier.qmltypes

At plan-authoring time, the current test suite reported:

    Totals: 12 passed, 0 failed, 0 skipped, 0 blacklisted

The current service snapshot was approximately 206 MB cgroup memory and 150 MB PSS. This is context only, not a target, because it was not a clean-start controlled comparison.

Implementation evidence recorded on 2026-07-20:

    qmltestrunner -input tests/tst_delegate_model_policy.qml -o -,txt
    Totals: 6 passed, 0 failed, 0 skipped, 0 blacklisted

    qmltestrunner -input tests -o -,txt
    Totals: 22 passed, 0 failed, 5 skipped, 0 blacklisted

    qs ipc call ui controlCenterLoaded
    false
    qs ipc call ui controlCenterPendingOperations
    0

    ActiveState=active
    MainPID=2012
    MemoryCurrent=186753024
    MemoryPeak=195817472
    MemorySwapCurrent=0
    TasksCurrent=47
    VmRSS: 203104 kB
    Pss: 138867 kB
    Pss_Anon: 87136 kB
    Private_Dirty: 87136 kB

The post-live-reload screenshots `/tmp/opencode/ep005-control-center-tray.png` and `/tmp/opencode/ep005-standalone-tray.png` showed the same two tray items first in the companion host and then in the standalone host, with no second visible rail. These temporary files are evidence for this run, not repository dependencies.

## Interfaces and Dependencies

Add `.config/quickshell/DelegateModelPolicy.js` with this public JavaScript interface:

    function valuesWhenActive(active, values)
    function bluetoothDevices(active, values, connected)
    function audioSinks(active, values)
    function trayItemsWithStatus(active, values, status)

All functions return JavaScript arrays or the original active array. Filtered results preserve source order and object identity. Inactive calls return one private stable empty array that callers must treat as immutable.

Import that interface exactly as follows:

    .config/quickshell/TrayRail.qml:
        import "DelegateModelPolicy.js" as DelegateModelPolicy

    .config/quickshell/controlcenter/WifiPopover.qml:
    .config/quickshell/controlcenter/BluetoothPopover.qml:
    .config/quickshell/controlcenter/OutputsPopover.qml:
        import "../DelegateModelPolicy.js" as DelegateModelPolicy

    .config/quickshell/tests/tst_delegate_model_policy.qml:
        import QtQuick
        import QtTest
        import "../DelegateModelPolicy.js" as DelegateModelPolicy

In `.config/quickshell/TrayRail.qml`, add:

    property bool delegateModelActive: true

Retain the existing public properties and signals:

    property string mode
    property bool controlCenterOpen
    property bool forcedVisible
    property bool showPassive
    property var panelWindow
    property var stateController
    signal dismissRequested
    signal expandRequested

In `.config/quickshell/shell.qml`, bind:

    standaloneTray.delegateModelActive: trayWindow.visible

In `.config/quickshell/ControlCenterHost.qml`, bind:

    companionTray.delegateModelActive: root.panelOpen && root.trayState.mode !== "hidden"

Do not change these service ownership boundaries:

    WifiService.networks owns derived Wi-Fi rows.
    BluetoothService.devices exposes original BluetoothDevice QObjects.
    Pipewire.nodes.values exposes original PwNode QObjects.
    SystemTray.items.values exposes original SystemTrayItem QObjects.
    TrayStateController remains the sole shell-level tray state and attention tracker.

No new third-party dependency is required.

Revision note: initial draft written on 2026-07-14 after resolving `Repeater` hidden-delegate behavior, Quickshell `UntypedObjectModel.values` semantics, dynamic Bluetooth membership, constant PipeWire node classification, the two tray host roles, and the need to preserve the central nonvisual tray tracker.

Revision note: revised on 2026-07-14 to define Qt model terminology, prescribe every runtime and test JavaScript import, correct the bare-repository status command for the Quickshell working directory, define RSS and PSS, and distinguish service-owned data models from visual delegate models.

Revision note: revised on 2026-07-20 during implementation to reflect the companion tray's current ownership in `ControlCenterHost.qml`, record the current test baseline, and document completion of the deterministic policy milestone.

Revision note: revised on 2026-07-20 after implementation to record completed model gates, lint and test results, live reload and host-lifecycle evidence, tray-host screenshots, process metrics, and the remaining natural-clean-start measurement.
