#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Git
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🌿
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Open Lazygit for the active Ghostty pane

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

client=$(tmux list-clients -F '#{client_tty}' 2>/dev/null | head -n 1 || true)
if [ -n "$client" ]; then
    pane_path=$(tmux display-message -t "$client" -p '#{pane_current_path}')
    if ! git -C "$pane_path" rev-parse --show-toplevel >/dev/null 2>&1; then
        echo 'No Git repository in the active Ghostty pane' >&2
        exit 1
    fi
    open -a Ghostty
    (
        sleep 0.15
        tmux set-option -t "$client" -p @cook_popup 1
        [ -x /usr/bin/notifyutil ] && /usr/bin/notifyutil -p local.cookos.pane
        tmux display-popup -c "$client" -B -E -w 94% -h 92% -d "$pane_path" 'lazygit status' || true
        tmux set-option -t "$client" -pu @cook_popup
        [ -x /usr/bin/notifyutil ] && /usr/bin/notifyutil -p local.cookos.pane
    ) >/dev/null 2>&1 &
else
    open -na Ghostty.app --args --working-directory="$HOME/Developer/cookos" -e /bin/zsh -lic 'exec lazygit status'
fi
