# Quickshell Config

Quickshell desktop shell with launcher, control-center, notification, tray, volume, session-action, and window-focus OSD surfaces, plus a standalone widget gallery.

## What it does

- Full-screen app launcher with ranked search and one demand-loaded presentation on the focused output
- Theme-aware control center with runtime theme switching
- Hidden-on-demand system tray rail with attention peek and control-center companion modes
- Notification toasts and grouped history with replacement updates, actions, and bounded content images
- Event-driven battery warnings through the normal notification toasts
- Resident volume and session-action controllers with feature-owned surfaces
- Bottom-center transient focus and persistent Niri Overview OSDs with application icons and titles
- Standalone gallery for shared UI and gallery-only examples
- IPC handlers for keybindings and scripts

## Architecture

`shell.qml` is the composition root. User-visible capabilities own their controllers, presentation, policies, services, and concrete Wayland surfaces under `features/`:

- `features/controlcenter/` — transient facade, domain controllers/services, panel, popovers, and two control-center surfaces
- `features/battery/` — resident UPower observer and discharge-cycle warning policy
- `features/launcher/` — resident search/paging/output state and demand-loaded launcher presentation
- `features/notifications/` — unified native lifecycle repository, immutable records, deadlines, activation/sound, history, and toast surface
- `features/tray/` — resident item registry/state plus standalone and companion presentations
- `features/session/` — canonical session actions and banner surface
- `features/volume/` — resident PipeWire controller, animated content, and volume surface
- `features/windowosd/` — foreign-toplevel and Niri event-stream observers, shared identity card, and per-output OSD surfaces
- `features/gallery/` — standalone gallery and examples that are not production UI APIs

Cross-feature process and model infrastructure lives under `core/`. Shared enum-backed primitives, controls, and patterns remain under `ui/`; theme names and persisted theme state remain strings under `theme/`. Cross-directory QML uses Quickshell's `qs.*` imports, with no source `qmldir` manifests.

Important entrypoints and infrastructure:

- `shell.qml` — production composition and IPC
- `gallery.qml` — standalone gallery entrypoint
- `integration.qml` — headless Quickshell integration-test entrypoint
- `core/processes/TrackedProcess.qml` — interactive process sessions
- `core/processes/TrackedCommand.qml` — finite replacement-aware commands with captured output
- `theme/Theme.qml` — singleton tokens and theme persistence
- `scripts/with-qml-modules` — temporary module mirror for stock Qt tooling
- `scripts/check-integration` — embedded-plugin integration runner

## Shared UI

- `ui/primitives/` contains text, surfaces, scrims, and icon primitives.
- `ui/controls/` contains reusable buttons, sliders, menu items, popover actions, and related controls.
- `ui/patterns/` contains production quick-tile patterns.
- Closed visual selector APIs use scoped QML enums rather than string literals.
- Gallery-only menus, toggles, sample quick tiles, and sections live in `features/gallery/components/`.

## IPC targets

`ui`
- `toggleControlCenter()`
- `showControlCenter()`
- `hideControlCenter()`
- `controlCenterLoaded()`
- `controlCenterPendingOperations()`

`tray`
- `toggle()`
- `open()`
- `peek()`
- `close()`

`launcher`
- `toggle()`
- `open()`
- `close()`
- `search(query: string)`
- read-only properties `presentationLoaded` and `presentationOutput`

`volume`
- `flash()`
- read-only properties `surfaceMapped` and `ready`

`theme`
- `current()`
- `list()`
- `set(name)`
- `toggle()`

## Previewing the gallery

The gallery runs as a separate Quickshell instance and exits when Escape or the backdrop is pressed:

```bash
qs -n -d -p "$HOME/.config/quickshell/gallery.qml"
```

The explicit path is required because the root `shell.qml` registers this directory as the default configuration.

## Tray behavior

- The tray is hidden by default and peeks when attention is needed or forced through IPC.
- Activating the peek opens the standalone rail without opening the control center.
- While the control center is open, the usable tray host is its companion rail.
- User-pinned intent survives attention changes and determines whether closing the control center leaves the tray expanded.
- Each host owns its own native-menu anchor.

```bash
qs ipc call tray peek
qs ipc call tray open
qs ipc call tray close
qs ipc call tray toggle
```

## Control-center lifecycle

The complete control-center graph is created synchronously on demand. Closing immediately releases pointer and keyboard interaction, commits staged audio/brightness values, stops scans and discovery, and closes native tray menus against their valid parent. The two surfaces remain mapped only through their exit animations, and the graph is retained until animations, commands, and follow-up work settle. Notification group expansion and command completion messages can survive reconstruction; passwords, popup selection, confirmation state, and staged values do not.

```bash
qs ipc call ui controlCenterLoaded
qs ipc call ui controlCenterPendingOperations
```

Closed idle output is `false` and `0`.

## Notification behavior

- One repository privately owns UID-indexed live notification objects and publishes plain immutable records.
- History and live objects are independently capped at 80; toasts at three; actions at twelve.
- One resident deadline controller schedules toast and protocol expiration.
- Positive protocol timeouts are honored; toast display is clamped to 3.5–12 seconds.
- Persistent zero-timeout notifications leave the toast after 6.5 seconds and remain in history.
- Transient and critical zero-timeout toasts remain until dismissed or displaced.
- Replacement generations invalidate stale actions immediately without replaying sound or changing read state.
- Activation validates Niri window IDs before focus and falls back to the primary action.

## Battery warnings

- UPower's aggregate display device drives warnings without polling or opening the control center.
- At or below 20%, a normal notification shows for ten seconds. At or below 10%, a critical popup remains until dismissed, displaced, or external power returns.
- Each level alerts once per discharge cycle. Starting below a threshold or resuming after crossing it also warns; percentage jitter and temporary missing data do not rearm alerts.
- External power closes live battery warnings and rearms the thresholds. Closed warnings remain in normal notification history.
- Delivery uses `notify-send` and the existing notification server. Emergency shutdown or hibernation remains UPower's separate system policy.

## Window-focus OSD behavior

- Every focused-toplevel change briefly shows the destination window's icon and title on its output.
- While Niri Overview is open, a persistent card follows its focused window and the transient OSD is suppressed.
- The Overview card consumes Niri's newline-delimited event stream inside the existing shell process; no standalone Quickshell instance or binding wrapper is needed.
- Niri's focused workspace and active-window events drive Overview selection and exact output placement even though Overview itself clears ordinary keyboard focus.
- Closing the selected Overview window clears the card instead of retaining stale metadata, and socket disconnects clear all replicated state before reconnecting.
- The first focus observed during shell startup or reload is snapshotted without showing stale feedback.
- Launcher and control-center overlays suppress the OSD; closing them does not reveal hidden focus changes.
- The OSD observes Niri's compositor focus signal directly, so keyboard, pointer, touchpad, and application-driven focus changes need no binding wrappers.
- The noninteractive overlay remains visible above fullscreen content and unmaps after its exit animation.

## Validation

Run the complete lint and test suite with:

```bash
./scripts/check
```

Stock Qt tools are invoked through `scripts/with-qml-modules`, which generates temporary out-of-tree manifests and leaves the source tree manifest-free. The fast `qmltestrunner` suite covers plugin-independent policy code without skips; `scripts/check-integration` runs 45 plugin-dependent scenarios inside Quickshell, and `scripts/check` requires both passes.
