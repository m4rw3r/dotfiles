#!/bin/sh

path_contains() {
	case ":$PATH:" in
		*":$1:"*) return 0 ;;
		*) return 1 ;;
	esac
}

path_prepend() {
	[ -n "$1" ] || return 0
	[ -d "$1" ] || return 0
	path_contains "$1" && return 0

	PATH="$1${PATH:+":$PATH"}"
}

path_prepend "/usr/local/sbin"
path_prepend "/opt/local/bin"
path_prepend "/opt/local/sbin"
path_prepend "/usr/lib64/qt6/bin"
path_prepend "$HOME/.cargo/bin"
# XDG_BIN_DIR
path_prepend "$HOME/.local/bin"
path_prepend "$PNPM_HOME/bin"
# Neovim via bob (https://github.com/MordechaiHadad/bob)
path_prepend "$HOME/.local/share/bob/nvim-bin"
path_prepend "$HOME/.opencode/bin"
path_prepend "$BUN_INSTALL/bin"
path_prepend "$HOME/.config/pi/bin"
path_prepend "$PI_CODING_AGENT_DIR/bin"

export PATH

