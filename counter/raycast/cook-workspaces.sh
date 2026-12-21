#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Workspaces
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon 🪟
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Start or reload AeroSpace and Workspace Bar

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

cook workspaces >/dev/null
cook bar >/dev/null
echo 'CookOS workspaces and bar ready'
