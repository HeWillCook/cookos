#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Stove
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🍲
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "project (optional)", "optional": true }
#
# Documentation:
# @raycast.description Sync and open a project session on Stove in a clean Ghostty window

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

target=${1:-}
if [ -z "$target" ]; then
    # Default to the active local tmux pane's folder when one is open.
    pane_path=$(tmux display-message -p '#{pane_current_path}' 2>/dev/null || true)
    if [ -n "$pane_path" ] && [ -d "$pane_path" ] && [ "$pane_path" != "$HOME" ]; then
        target=$pane_path
    fi
fi

# Always open a fresh Ghostty window outside local tmux so Stove's tmux never nests.
if [ -n "$target" ]; then
    open -na Ghostty.app --args -e /bin/zsh -lic 'cook stove --here "$1" || { echo; printf "Press Enter to close… "; read -r _; }' -- "$target"
else
    open -na Ghostty.app --args -e /bin/zsh -lic 'cook stove --here || { echo; printf "Press Enter to close… "; read -r _; }'
fi
