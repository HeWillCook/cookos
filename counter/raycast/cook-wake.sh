#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Wake
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon ⏰
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "machine (optional)", "optional": true }
#
# Documentation:
# @raycast.description Wake a machine that is only sometimes on

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook wake ${1:+"$1"} 2>&1
