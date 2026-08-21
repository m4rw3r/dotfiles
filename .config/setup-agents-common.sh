#!/usr/bin/env bash
set -euo pipefail

base="${XDG_CONFIG_HOME:-$HOME/.config}"
shared="$base/agents-common"
agents=(pi codex codex-awardit opencode)

link_safe() {
    if [[ -L $2 ]]; then
        unlink -- "$2"
    elif [[ -e $2 ]]; then
        printf 'Refusing to replace %s\n' "$2" >&2
        exit 1
    fi
    ln -s -- "$1" "$2"
}

link_agent() {
    dir="$1"
    mount="$dir/.agents-common"
    mkdir -p "$mount"

    mountpoint -q "$mount" || sudo mount --bind "$shared" "$mount"
    link_safe .agents-common/AGENTS.md "$dir/$2"
    link_safe .agents-common/skills "$dir/skills"
}

mkdir -p "$shared/skills"
touch "$shared/AGENTS.md"

for agent in "${agents[@]}"; do
    link_agent "$base/$agent" "AGENTS.md"
done

link_agent "$base/claude" "CLAUDE.md"

printf '\n# /etc/fstab\n'
for agent in "${agents[@]}"; do
    printf '%s %s/%s/.agents-common none bind 0 0\n' \
        "$shared" "$base" "$agent"
done

printf '%s %s/%s/.agents-common none bind 0 0\n'  "$shared" "$base" "claude"