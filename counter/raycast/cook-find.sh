#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Find in Pantry
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🔎
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "words (optional)", "optional": true }
#
# Documentation:
# @raycast.description Search Pantry and bring something here

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

words=${1:-}
session=$(tmux list-clients -F '#{client_session}' 2>/dev/null | head -n 1 || true)
if [ -n "$session" ]; then
    # Unquoted on purpose: each word is its own search term.
    tmux new-window -e COOK_WORDS="$words" -t "$session:" -n pantry 'set -f; cook find $(printf %s "$COOK_WORDS"); exec zsh -l'
    open -a Ghostty
else
    open -na Ghostty.app --args -e /bin/zsh -lic 'cook find ${=1}; exec zsh -l' -- "$words"
fi
