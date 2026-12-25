#!/bin/sh
# Encrypted off-site copy of Pantry, run nightly by cook-offsite.timer.
# The repository address, keys and password live in ~/.config/cookos on Pantry, never in Git.
#
#   pantry-offsite.sh            back up, then drop snapshots past the retention
#   pantry-offsite.sh <args>     run restic with the same settings, e.g. snapshots, restore, check
set -eu

config=${XDG_CONFIG_HOME:-$HOME/.config}/cookos
[ -r "$config/offsite.env" ] || { echo "Missing $config/offsite.env" >&2; exit 1; }
set -a
. "$config/offsite.env"
set +a

[ "$#" -eq 0 ] || exec restic "$@"

restic backup --exclude .stversions "$HOME/Pantry/Library" "$HOME/Pantry/Sync" "$HOME/Pantry/Backups"
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
# Once a week, make sure the stored copy is still whole
[ "$(date +%u)" != 7 ] || restic check
# Only a run that got this far counts. The Pass reads this and warns when it grows old.
mkdir -p "$HOME/.local/state/cookos"
date +%s > "$HOME/.local/state/cookos/offsite-ok"
