#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: New Post
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon ✍️
# @raycast.packageName CookOS
# @raycast.argument1 { "type": "text", "placeholder": "Essay title" }
#
# Documentation:
# @raycast.description Scaffold a new hewillcook.com blog post and open it in Obsidian

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook new-post "$1"
