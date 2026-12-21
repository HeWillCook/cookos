#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Doctor
# @raycast.mode fullOutput
#
# Optional parameters:
# @raycast.icon 🩺
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Check CookOS tools, disk space, and active tmux sessions

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

cook doctor || true
printf '\nDisk\n  %s\n' "$(df -H /System/Volumes/Data | awk 'NR==2 {printf "%s free of %s (%s used)", $4, $2, $5}')"
printf '\ntmux sessions\n'
if sessions=$(tmux list-sessions -F '  #{session_name} (#{session_windows} windows)' 2>/dev/null); then
    printf '%s\n' "$sessions"
else
    printf '  none running\n'
fi
