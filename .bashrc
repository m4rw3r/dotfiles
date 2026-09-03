# Bash has no XDG config-file override, so keep this entry point in $HOME.
case $- in
	*i*) ;;
	*) return ;;
esac

HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/bash_history"
HISTSIZE=10000000
HISTFILESIZE=10000000
export -n HISTFILE
shopt -s histappend
