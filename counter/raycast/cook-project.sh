#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Project
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🍳
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "project (optional)", "optional": true }
#
# Documentation:
# @raycast.description Jump into a CookOS project session in Ghostty

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

query=${1:-}
case "$query" in
    '~') query=$HOME ;;
    '~/'*) query="$HOME/${query#~/}" ;;
esac

resolve_project() {
    q=$1
    if [ -d "$q" ]; then
        printf '%s\n' "$q"
        return 0
    fi
    if [ -d "$HOME/$q" ]; then
        printf '%s\n' "$HOME/$q"
        return 0
    fi
    if [ -d "$HOME/Developer/$q" ]; then
        printf '%s\n' "$HOME/Developer/$q"
        return 0
    fi
    ql=$(printf '%s' "$q" | tr '[:upper:]' '[:lower:]')
    match=''
    for dir in "$HOME"/Developer/* "$HOME"/School/*/* "$HOME"/School/*/*/code/*; do
        [ -d "$dir" ] || continue
        base=$(printf '%s' "${dir##*/}" | tr '[:upper:]' '[:lower:]')
        if [ "$base" = "$ql" ]; then
            printf '%s\n' "$dir"
            return 0
        fi
        case "$base" in
            "$ql"*) [ -z "$match" ] && match=$dir ;;
        esac
    done
    if [ -n "$match" ]; then
        printf '%s\n' "$match"
        return 0
    fi
    for dir in "$HOME"/Developer/* "$HOME"/School/*/* "$HOME"/School/*/*/code/*; do
        [ -d "$dir" ] || continue
        base=$(printf '%s' "${dir##*/}" | tr '[:upper:]' '[:lower:]')
        case "$base" in
            *"$ql"*)
                printf '%s\n' "$dir"
                return 0
                ;;
        esac
    done
    return 1
}

client=$(tmux list-clients -F '#{client_tty}' 2>/dev/null | head -n 1 || true)

if [ -n "$query" ]; then
    target=$(resolve_project "$query") || {
        printf 'No project folder matching: %s\n' "$query" >&2
        exit 1
    }
    if [ -n "$client" ]; then
        COOK_CLIENT="$client" cook project "$target"
        open -a Ghostty
    else
        open -na Ghostty.app --args -e /bin/zsh -lic 'exec cook project "$1"' -- "$target"
    fi
    exit 0
fi

if [ -n "$client" ]; then
    open -a Ghostty
    (
        sleep 0.15
        tmux set-option -t "$client" -p @cook_popup 1
        [ -x /usr/bin/notifyutil ] && /usr/bin/notifyutil -p local.cookos.pane
        tmux display-popup -c "$client" -E -w 72% -h 60% -T " Projects · $(hostname -s) " -e COOK_POPUP=1 'cook project' || true
        tmux set-option -t "$client" -pu @cook_popup
        [ -x /usr/bin/notifyutil ] && /usr/bin/notifyutil -p local.cookos.pane
    ) >/dev/null 2>&1 &
else
    open -na Ghostty.app --args -e /bin/zsh -lic 'exec cook project'
fi
