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
# @raycast.description Open a project session on Stove in Ghostty

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# A failure leaves a shell open, so the reason stays on screen.
session=$(tmux list-clients -F '#{client_session}' 2>/dev/null | head -n 1 || true)
if [ -n "$session" ]; then
    tmux new-window -e COOK_TARGET="${1:-}" -t "$session:" -n stove 'cook dev "$COOK_TARGET" || exec zsh -l'
    open -a Ghostty
else
    open -na Ghostty.app --args -e /bin/zsh -lic 'cook dev "$1" || exec zsh -l' -- "${1:-}"
fi
