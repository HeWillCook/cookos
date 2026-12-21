#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Status
# @raycast.mode fullOutput
#
# Optional parameters:
# @raycast.icon 📊
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Show The Pass (system, disk, Tailscale peers, and tmux sessions)

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

# Raycast shows color but is not a terminal, so ask for it.
export COOK_COLOR=always
exec cook status
