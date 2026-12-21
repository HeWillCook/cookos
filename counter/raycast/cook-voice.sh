#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Voice
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon 🎙️
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Start or stop CookOS voice recording and copy the raw audio file to clipboard

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook voice
