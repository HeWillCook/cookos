#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Storage
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 💾
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "folder (default ~)", "optional": true }
#
# Documentation:
# @raycast.description Explore disk usage with cook storage in Ghostty

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

query=${1:-}
case "$query" in
    ''|'~') target=$HOME ;;
    '~/'*) target="$HOME/${query#~/}" ;;
    *)
        if [ -d "$query" ]; then
            target=$query
        elif [ -d "$HOME/$query" ]; then
            target="$HOME/$query"
        elif [ -d "$HOME/Developer/$query" ]; then
            target="$HOME/Developer/$query"
        else
            printf 'Folder not found: %s\n' "$query" >&2
            exit 1
        fi
        ;;
esac

session=$(tmux list-clients -F '#{client_session}' 2>/dev/null | head -n 1 || true)
if [ -n "$session" ]; then
    tmux new-window -e COOK_TARGET="$target" -t "$session:" -n storage -c "$target" 'cook storage "$COOK_TARGET"; exec zsh -l'
    open -a Ghostty
else
    open -na Ghostty.app --args -e /bin/zsh -lic 'cook storage "$1"; exec zsh -l' -- "$target"
fi
