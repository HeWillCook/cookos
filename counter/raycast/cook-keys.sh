#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Keys
# @raycast.mode fullOutput
#
# Optional parameters:
# @raycast.icon ⌨️
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Show CookOS everyday keyboard shortcuts

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook keys
