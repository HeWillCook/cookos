#!/bin/sh
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Cook: Publish
# @raycast.mode fullOutput
#
# Optional parameters:
# @raycast.icon 🚀
# @raycast.packageName CookOS
#
# Documentation:
# @raycast.description Build and deploy hewillcook.com to Oven or Cloudflare Pages

set -eu
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

exec cook publish
