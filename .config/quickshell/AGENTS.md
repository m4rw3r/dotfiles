- Do not restart quickshell itself, it is already running
- Use `git --git-dir=$HOME/.cfg/ --work-tree=$HOME` instead of `git` for this folder.
  - If we are in `~/.config/quickshell` use paths relative to this when working with `git`.
- QML tools are installed and on PATH (`qmllint`, `qmlformat`, etc)
- We are fine with tight-coupling to the machine/session here, this is configuration for a controlled set of machines.
- This is a Gentoo Linux system, running Systemd, Wayland, and Niri
- `gh` is not installed

## Paths
- Execplans: `./execplans`, index: `./execplans/README.md`
