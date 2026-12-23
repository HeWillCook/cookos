#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: The Pass
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🎫
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Open the window that shows every job and machine

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook pass
