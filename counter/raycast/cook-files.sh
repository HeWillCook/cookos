#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Files
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 📁
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "folder (default ~)", "optional": true }
#
# Documentation:
# @raycast.description Open Yazi file manager in Ghostty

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
            ql=$(printf '%s' "$query" | tr '[:upper:]' '[:lower:]')
            target=''
            for dir in "$HOME"/* "$HOME"/Developer/*; do
                [ -d "$dir" ] || continue
                base=$(printf '%s' "${dir##*/}" | tr '[:upper:]' '[:lower:]')
                if [ "$base" = "$ql" ]; then
                    target=$dir
                    break
                fi
            done
            if [ -z "$target" ]; then
                printf 'Folder not found: %s\n' "$query" >&2
                exit 1
            fi
        fi
        ;;
esac

session=$(tmux list-clients -F '#{client_session}' 2>/dev/null | head -n 1 || true)
if [ -n "$session" ]; then
    tmux new-window -t "$session:" -n files -c "$target" "zsh -lic 'y; exec zsh'"
    open -a Ghostty
else
    open -na Ghostty.app --args --working-directory="$target" -e /bin/zsh -lic 'y; exec zsh'
fi
