#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Grill
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon 🔥
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Show whether the Grill's GPU is on and free

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook grill 2>&1
