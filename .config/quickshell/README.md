# Quickshell Config

Quickshell desktop shell with launcher, control-center, notification, tray, volume, and session-action surfaces, plus a standalone widget gallery.

## What it does

- Full-screen app launcher with search and ranked matching
- Multi-screen launcher windows (one per detected screen)
- Theme-aware control panel with runtime theme switching
- Hidden-on-demand system tray rail with attention peek + control-center companion mode
- Notification toasts and grouped history with replacement updates, actions, and bounded content images
- Standalone widget gallery for previewing reusable controls and patterns
- Shared styling primitives for consistent surfaces and text
- IPC handlers so keybinds/scripts can open, close, or toggle UI pieces

## Files

- `shell.qml` - Main shell definition (UI windows + IPC wiring)
- `gallery.qml` - Standalone widget-gallery entry point
- `Launcher.qml` - Launcher logic and UI
- `ControlCenter.qml` - Shade/control panel content
- `ControlCenterHost.qml` - Demand-loaded owner for the control-center windows, companion tray, and panel graph
- `NotificationCenter.qml` - Notification lifecycle, history, actions, and Niri activation
- `NotificationToastStack.qml` - Top-right notification presentation
- `TrayRail.qml` - Vertical tray rail used as a top-right peek or beside the control center
- `WidgetGallery.qml` - Scrollable gallery for the shared widget library
- `WidgetGalleryWindow.qml` - Overlay window wrapper for the gallery
- `theme/Theme.qml` - Singleton design tokens + theme persistence
- `ui/primitives/*.qml` - Reusable styled widgets
- `ui/controls/*.qml` - Shared interactive controls
- `ui/patterns/*.qml` - Reusable higher-level UI patterns

## Widget library

- `ui/primitives/` holds low-level styling pieces like text, surfaces, scrims, and icons.
- `ui/controls/` holds reusable interactive widgets like buttons, sliders, menus, toggles, and icon buttons.
- `ui/patterns/` holds higher-level composed widgets like quick tiles.
- `WidgetGallery.qml` is the design sandbox for checking states, spacing, tones, and behavior without opening the full control center.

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

`-n` prevents duplicate gallery instances and `-d` detaches it from the invoking shell. The explicit path is required because the root `shell.qml` registers this directory as Quickshell's default configuration, so named subdirectories are not discovered.

## Tray behavior

- The tray is hidden by default and only peeks into the top-right corner when attention is needed or when forced through IPC.
- Tapping the peek opens the tray rail by itself; it does not open the control center.
- If the control center opens while the tray is visible, the tray shifts left and becomes a companion rail beside it.
- If the tray was opened from the peek, closing the control center leaves the tray expanded in the top-right corner.
- If the tray was opened only from the control-center button, closing the control center collapses it back to a peek or hides it.
- In expanded mode, menu-capable tray items expose a separate menu affordance so the default action and the context menu are both reachable.

From a shell, you can exercise the tray directly:

```bash
qs ipc call tray peek
qs ipc call tray open
qs ipc call tray close
qs ipc call tray toggle
```

## Control-center lifecycle

- The complete control-center graph is created synchronously on open and destroyed while closed and idle.
- Closing hides the windows immediately, stops Wi-Fi scanning and Bluetooth discovery, and retains the hidden graph only while a tracked command or follow-up refresh is settling.
- Notification group expansion and command completion messages survive reconstruction; passwords, popup selection, confirmation state, and staged slider values do not.
- Native tray menus are closed against their still-visible parent window before the control-center host is released.

Lifecycle state is observable through IPC:

```bash
qs ipc call ui controlCenterLoaded
qs ipc call ui controlCenterPendingOperations
```

Closed idle output is `false` and `0`. A command started by the panel may temporarily keep the first value `true` after the windows hide.

## Notification behavior

- Notification sounds run in a replaceable short-lived `pw-play` child at 70 percent stream volume.
- Application replacements update their existing entry without replaying the notification sound or changing read state.
- Positive D-Bus expiration values control the live notification exactly; toast presentation remains clamped to 3.5-12 seconds.
- Persistent notifications with a zero timeout leave the toast after 6.5 seconds but remain actionable in history until dismissed or recalled.
- Transient and critical zero-timeout notifications stay visible until dismissed or displaced by toast queue pressure.
- History and live Quickshell objects are independently capped at 80; at most three toasts and twelve actions per notification are exposed.
- The first two actions are shown directly and additional actions expand under `More`.
- Content images accept local `file:` and Quickshell `image://` sources, decode asynchronously without cache retention, and request a bounded size.

## Niri bind example

Add a bind like this to `~/.config/niri/config.kdl`:

```kdl
binds {
    Mod+Shift+G { spawn "qs" "-n" "-d" "-p" "/home/m4rw3r/.config/quickshell/gallery.qml"; }
}
```

Then reload Niri:

```bash
niri msg action reload-config
```

## Gallery contents

- Theme tone swatches and core typography samples
- Shared button and icon-button states
- Toggle states with live interaction
- Slider variants for media, brightness, and stepped values
- Menu and menu-item examples for popovers and selection lists
- Quick-tile patterns that mirror the control center split-action layout

## Validation

Run the complete QML lint and test suite with:

```bash
./scripts/check
```

The script resolves the configuration root from its own path, so it can be invoked from any working directory. It rejects lint warnings, test failures, blacklisted tests, and skips other than the known cases caused by Gentoo's statically embedded Quickshell QML plugin.

## Status

Launcher, control panel, and standalone widget gallery are functional. The main shell's theme state persists across reloads and can be changed from IPC or the control panel; the gallery can switch its own preview theme.
