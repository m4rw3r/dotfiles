#!/bin/sh

export LANG=en_US.UTF-8
export LC_ALL=en_US.UTF-8

# XDG
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-"$HOME/.cache"}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-"$HOME/.config"}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-"$HOME/.local/share"}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-"/var/run/users/$UID"}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-"$HOME/.local/state"}"
export XDG_BIN_DIR="${XDG_BIN_DIR:-"$HOME/.local/bin"}"

# Zsh
export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
export MODULES_DIR="$ZDOTDIR/plugins"
export ZSH_CACHE_DIR="$XDG_CACHE_HOME/zsh/cache"

# NPM XDG support
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/config"
export NPM_CONFIG_CACHE="$XDG_CACHE_HOME/npm"
export NPM_CONFIG_PREFIX="$HOME/.local"

export HISTFILE="$XDG_STATE_HOME/bash_history"
export K9SCONFIG="$XDG_CONFIG_HOME/k9s"
export KDEHOME="$XDG_CONFIG_HOME/kde"
export MYSQL_HISTFILE="$XDG_STATE_HOME/mysql_history"
export NODE_REPL_HISTORY="$XDG_STATE_HOME/node_repl_history"
export PNPM_HOME="$XDG_DATA_HOME/pnpm"
export PSQL_HISTORY="$XDG_STATE_HOME/psql_history"
export PYTHONHISTFILE="$XDG_STATE_HOME/python_history"
export PYTHON_HISTORY="$XDG_STATE_HOME/python/history"
export CODEX_HOME="$XDG_CONFIG_HOME/codex"
export CLAUDE_CONFIG_DIR="$XDG_CONFIG_HOME/claude"
export BUN_INSTALL="$XDG_DATA_HOME/bun"
export GNUPGHOME="$XDG_DATA_HOME/gnupg"

# Use this command in psql to enable less pager: \pset pager always
export PAGER=less
export LESS="-r"

export VISUAL='vim'
export GIT_EDITOR="vim"
export EDITOR=vim

# Disable AWS pager by default
export AWS_PAGER=""

# OpenCode: Do not download Language-Servers automatically
export OPENCODE_DISABLE_LSP_DOWNLOAD="true"

# Pi agent configuration
export PI_CODING_AGENT_DIR="$XDG_CONFIG_HOME/pi"
export PI_AGENT_DIR="$XDG_CONFIG_HOME/pi"

# Local env
[ -r "$HOME/.config/env.local.sh" ] && . "$HOME/.config/env.local.sh"

