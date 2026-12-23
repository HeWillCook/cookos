#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Counter
# @raycast.mode fullOutput
#
# Optional parameters:
# @raycast.icon 🧾
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Show what is out on this Mac and what is saved elsewhere

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook counter
