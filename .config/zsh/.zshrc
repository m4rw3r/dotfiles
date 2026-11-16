#/usr/bin/env zsh
emulate zsh

# Lots of this is copied from yramagicman:
# https://gitlab.com/yramagicman/stow-dotfiles/-/blob/master/config/zsh/zshrc

fpath=(
    "$ZDOTDIR/functions"
    "$ZDOTDIR/completions"
    $fpath
    "$ZDOTDIR/plugins/zsh-completions/src"
)

autoload -Uz "$ZDOTDIR"/functions/*(N:t)

bindkey -v
KEYTIMEOUT=3 # 30 ms, shared by Escape and other ambiguous key sequences.

autoload -Uz select-quoted
zle -N select-quoted
for keymap in viopp visual; do
	for object in {a,i}{\',\",\`}; do
		bindkey -M "$keymap" "$object" select-quoted
	done
done
unset keymap object
autoload -Uz select-bracketed add-zle-hook-widget
zle -N select-bracketed
for _vi_keymap in viopp visual; do
	for _vi_object in {a,i}${(s..)^:-'()[]{}<>bB'}; do
		bindkey -M "$_vi_keymap" "$_vi_object" select-bracketed
	done
done
unset _vi_keymap _vi_object

_zsh_vi_cursor() {
	case $KEYMAP in
		vicmd|visual) print -n -- $'\e[2 q' ;;
		*) print -n -- $'\e[3 q' ;;
	esac
	return 0
}

_zsh_reset_cursor() {
	print -n -- $'\e[0 q'
	return 0
}

add-zle-hook-widget line-init _zsh_vi_cursor
add-zle-hook-widget keymap-select _zsh_vi_cursor
add-zle-hook-widget line-finish _zsh_reset_cursor
# Keep unrestricted insert-mode backspace
bindkey -M viins '^?' backward-delete-char
bindkey -M viins '^H' backward-delete-char

# Smart URLs, we have to init this before F-Sy-H since otherwise zle will
# override the highlighting, F-Sy-H will automatically call this if defined:
autoload -Uz url-quote-magic bracketed-paste-magic
zle -N self-insert url-quote-magic
zle -N bracketed-paste bracketed-paste-magic

_zsh_plugins_missing=0
if [[ ! -r "$ZDOTDIR/plugins/F-Sy-H/F-Sy-H.plugin.zsh" ||
	! -d "$ZDOTDIR/plugins/zsh-completions/src" ||
	! -r "$ZDOTDIR/plugins/zsh-titles/titles.plugin.zsh" ]]; then
	_zsh_plugins_missing=1
else
	source "$ZDOTDIR/plugins/F-Sy-H/F-Sy-H.plugin.zsh"

	if [[ -z ${KITTY_INSTALLATION_DIR:-} ]]; then
		source "$ZDOTDIR/plugins/zsh-titles/titles.plugin.zsh"
	fi
fi

source "$ZDOTDIR/aliases/aliases.zsh"

# Set zsh options for general runtime.
#
# Load and initialize the completion system.
autoload -Uz add-zsh-hook compinit

# Ensure cache-dir and state-dir exists
[ ! -d "$ZSH_CACHE_DIR" ] && mkdir -p "$ZSH_CACHE_DIR"
[ ! -d "$XDG_STATE_HOME/zsh" ] && mkdir -p "$XDG_STATE_HOME/zsh"

_cache_command_output() {
	emulate -L zsh
	local cache_name=$1 executable=$2
	shift 2
	local -A executable_stat
	zmodload zsh/stat || return 1
	zstat -H executable_stat -- "$executable" || return 1
	local fingerprint="${executable_stat[device]}-${executable_stat[inode]}-${executable_stat[size]}-${executable_stat[mtime]}"
	local executable_key=${executable//\%/%25}
	executable_key=${executable_key//\//%2F}
	local cache_file="$ZSH_CACHE_DIR/${cache_name}-${ZSH_VERSION}-${executable_key}-${fingerprint}.zsh"
	local cache_tmp="${cache_file}.$$"
	local cache_header="# executable: $executable"
	local cached_header
	typeset -g _cached_command_output=$cache_file

	[[ -r $cache_file ]] && IFS= read -r cached_header < "$cache_file"
	if [[ ! -s $cache_file || $cached_header != $cache_header ]]; then
		print -r -- "$cache_header" >| "$cache_tmp"
		if "$executable" "$@" >> "$cache_tmp"; then
			command mv -f -- "$cache_tmp" "$cache_file"
		else
			command rm -f -- "$cache_tmp"
			return 1
		fi
	fi
}

if (( ${+commands[dircolors]} )); then
	_cache_command_output dircolors "${commands[dircolors]}" &&
		source "$_cached_command_output"
elif (( ${+commands[gdircolors]} )); then
	_cache_command_output dircolors "${commands[gdircolors]}" &&
		source "$_cached_command_output"
fi

# Load and initialize the completion system ignoring insecure directories with a
# cache time of 20 hours, so it should almost always regenerate the first time a
# shell is opened each day.
_zcompdump="$XDG_CACHE_HOME/zsh/zcompdump"
_comp_files=($_zcompdump(Nmh-20))
if (( $#_comp_files )); then
	compinit -i -C -d "$_zcompdump"
else
	compinit -i -d "$_zcompdump"
fi

if [[ -s "$_zcompdump" &&
	( ! -s "${_zcompdump}.zwc" || "$_zcompdump" -nt "${_zcompdump}.zwc" ) ]]; then
	{
		_zcompdump_tmp="${_zcompdump}.$$.zwc"
		_zcompdump_source=$(<"$_zcompdump")
		if zcompile "$_zcompdump_tmp" "$_zcompdump" &&
			[[ $(<"$_zcompdump") == "$_zcompdump_source" ]]; then
			command mv -f -- "$_zcompdump_tmp" "${_zcompdump}.zwc"
		else
			command rm -f -- "$_zcompdump_tmp"
		fi
		unset _zcompdump_source _zcompdump_tmp
	} &!
fi
unset _comp_files _zcompdump
setopt prompt_subst

# Manually load Kitty terminal integration if available
if test -n "$KITTY_INSTALLATION_DIR"; then
	export KITTY_SHELL_INTEGRATION="enabled no-cursor"
	autoload -Uz -- "$KITTY_INSTALLATION_DIR"/shell-integration/zsh/kitty-integration
	kitty-integration
	unfunction kitty-integration
fi

# Use case-insensitve globbing.
unsetopt case_glob
# glob dotfiles as well
setopt globdots
# use extended globbing
setopt extendedglob

# Automatically change directory if a directory is entered
setopt autocd

#
# General
#

# Allow brace character class list expansion.
setopt brace_ccl
# Combine zero-length punctuation characters (accents) with the base character.
setopt combining_chars
# Allow 'Henry''s Garage' instead of 'Henry'\''s Garage'.
setopt rc_quotes

#
# Jobs
#
# List jobs in the long format by default.
setopt long_list_jobs
# Attempt to resume existing job before creating a new process.
setopt auto_resume
# Don't run all background jobs at a lower priority.
unsetopt bg_nice
# Don't kill jobs on shell exit.
unsetopt hup
# Don't report on jobs when shell exit.
unsetopt check_jobs

# turn on corrections
setopt correct
# Keep Ctrl-S and Ctrl-Q from controlling the terminal or child processes.
[[ -t 0 ]] && stty -ixon 2>/dev/null

# completion
# options
# Complete from both ends of a word.
setopt complete_in_word
# Move cursor to the end of a completed word.
setopt always_to_end
# Perform path search even on command names with slashes.
setopt path_dirs
# Disable start/stop characters in shell editor.
unsetopt flow_control

# zstyle
zstyle ':completion:*:*:*:*:*' menu select
zstyle ':completion:*:matches' group 'yes'
zstyle ':completion:*:options' description 'yes'
zstyle ':completion:*:options' auto-description '%d'
zstyle ':completion:*:corrections' format ' %F{green}-- %d (errors: %e) --%f'
zstyle ':completion:*:descriptions' format ' %F{yellow}-- %d --%f'
zstyle ':completion:*:messages' format ' %F{purple} -- %d --%f'
zstyle ':completion:*:warnings' format ' %F{red}-- no matches found --%f'
zstyle ':completion:*:default' list-prompt '%S%M matches%s'
zstyle ':completion:*' format ' %F{yellow}-- %d --%f'
zstyle ':completion:*' group-name ''
zstyle ':completion:*' verbose yes
zstyle ':completion::complete:*' cache-path "$XDG_CACHE_HOME/zsh/zcompcache"
zstyle ':completion::complete:*' use-cache on
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*:functions' ignored-patterns '(_*|pre(cmd|exec))'
zstyle ':completion:*' completer _complete _ignored _files
zstyle ':completion:*' rehash true
# We want autocompletion to work on 'docker run -it <tab>'
# note that the space is required in this case
zstyle ':completion:*:*:docker:*' option-stacking yes
zstyle ':completion:*:*:docker-*:*' option-stacking yes

zmodload zsh/complist

# History
typeset -g +x HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=10000000
SAVEHIST=10000000
unsetopt beep nomatch
# Write to the history file immediately, not when the shell exits.
setopt inc_append_history
# Expire a duplicate event first when trimming history.
setopt hist_expire_dups_first
# Do not record an event that was just recorded again.
setopt hist_ignore_dups
# Delete an old recorded event if a new event is a duplicate.
setopt hist_ignore_all_dups
# Do not display a previously found event.
setopt hist_find_no_dups
# Do not record an event starting with a space.
setopt hist_ignore_space
# Do not write a duplicate event to the history file.
setopt hist_save_no_dups
# Do not execute immediately upon history expansion.
setopt hist_verify
# Show timestamp in history
setopt extended_history

ZLE_REMOVE_SUFFIX_CHARS=""

if [ -f "/usr/share/fzf/key-bindings.zsh" ]; then
	source "/usr/share/fzf/key-bindings.zsh"
fi

if [ -f "/usr/share/fzf/completion.zsh" ]; then
	source /usr/share/fzf/completion.zsh
fi

# Use NeoVIM instead of VIM
if command -v nvim &>/dev/null; then
	export EDITOR=nvim
	export GIT_EDITOR="nvim"
	export VISUAL='nvim'
fi

# Create an open command if one does not exist (linux)
if ! command -v open &>/dev/null; then
	function open() {
		if [ "$#" -ne 1 ]; then
			nohup xdg-open . >/dev/null 2>&1 &
		else
			nohup xdg-open "$@" >/dev/null 2>&1 &
		fi
	}
fi

# Notify Windows Terminal of any working directory change to make tab-duplication work
#
# NOTE: Make sure to remove the `--cd ~` from the WSL startup command in the
#       Windows Terminal Settings
if [[ -n ${WT_SESSION:-} ]]; then
	_windows_terminal_report_cwd() {
		local win
		win="$(wslpath -w "$PWD" | tr -d '\n')"
		[[ "$win" != *'\' ]] && win="$win\\"
		printf '\e]9;9;"%s"\e\\' "$win"
	}

	add-zsh-hook chpwd _windows_terminal_report_cwd
	_windows_terminal_report_cwd
fi

_set_niri_window_env_once() {
	[[ -o interactive ]] || return 0

	if set_niri_window_env || (( ++_niri_window_env_attempts >= 3 )); then
		add-zsh-hook -d preexec _set_niri_window_env_once
		unset _niri_window_env_attempts
	fi

	return 0
}

# Not applicable if we are running Kitty as a single instance, and kitty has
# OSC and kitten to notify with the correct default action to request focus
if [[ -o interactive && -n ${NIRI_SOCKET:-} && -z ${KITTY_PID:-} ]]; then
	if [[ -z ${NIRI_WINDOW_ID:-} ||
		${ZSH_NIRI_TTY:-} != ${TTY:-} ]]; then
		unset NIRI_WINDOW_ID NIRI_APP_ID ZSH_NIRI_TTY
		typeset -gi _niri_window_env_attempts=0
		add-zsh-hook preexec _set_niri_window_env_once
	fi
fi

_plugin_check_stamp="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/plugins-last-check"
_stale_plugin_check=("$_plugin_check_stamp"(N.mh+719))

if (( _zsh_plugins_missing )); then
	print -P '%F{yellow}Zsh plugins are not installed.%f Run %Bzsh-plugins-sync%b.'
elif [[ ! -e "$_plugin_check_stamp" || ${#_stale_plugin_check} -ne 0 ]]; then
	print -P '%F{yellow}Zsh plugins have not been checked in 30 days.%f Run %Bzsh-plugins-update%b.'
fi

unset _zsh_plugins_missing _plugin_check_stamp _stale_plugin_check

if (( ${+commands[starship]} )); then
	_cache_command_output starship-init "${commands[starship]}" init zsh &&
		source "$_cached_command_output"
fi

if (( ${+commands[direnv]} )); then
	_cache_command_output direnv-hook "${commands[direnv]}" hook zsh &&
		source "$_cached_command_output"
fi

unset _cached_command_output
unfunction _cache_command_output

# pnpm
export PNPM_HOME='/home/m4rw3r/.local/share/pnpm'
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end
