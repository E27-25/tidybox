#!/bin/bash
# Puts files back where they were before apply-cleanup.sh --apply.
#   bash undo-cleanup.sh                  uses the newest undo-*.tsv
#   bash undo-cleanup.sh undo-XXXX.tsv    uses a specific one
# Anything you already emptied from the Trash cannot come back.

set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="${1:-$(ls -t "$DIR"/undo-*.tsv 2>/dev/null | head -1)}"
if [ -z "$LOG" ]; then echo "No undo list found"; exit 1; fi
case "$LOG" in /*) ;; *) [ -f "$LOG" ] || LOG="$DIR/$LOG";; esac
if [ ! -f "$LOG" ]; then echo "Undo list not found: $LOG"; exit 1; fi
echo "Undoing moves from $LOG"

back=0; missing=0; blocked=0
# newest move first, so folders come back after the files that left them
while IFS=$'\t' read -r now orig; do
  [ -z "$now" ] && continue
  S="$HOME/$now"; T="$HOME/$orig"
  if [ ! -e "$S" ]; then missing=$((missing+1)); echo "not found (moved or trashed?): $now"; continue; fi
  if [ -e "$T" ]; then blocked=$((blocked+1)); echo "something is already back at: $orig"; continue; fi
  mkdir -p "$(dirname "$T")" && mv -n "$S" "$T" && back=$((back+1))
done < <(awk '{a[NR]=$0} END {for (i=NR; i>0; i--) print a[i]}' "$LOG")

echo "Moved back: $back   Not found: $missing   Skipped: $blocked"
