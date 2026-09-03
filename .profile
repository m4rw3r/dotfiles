. "$HOME/.config/env.sh"
. "$HOME/.config/paths.sh"

if [ -n "${BASH_VERSION:-}" ] && [ -r "$HOME/.bashrc" ]; then
	. "$HOME/.bashrc"
fi
