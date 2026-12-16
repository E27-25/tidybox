#!/bin/bash
# One-time Mac cleanup. Moves files as listed in moves.tsv (same folder as this script).
# It never deletes anything. Duplicates and old installers only go to
# ~/Downloads/_Trash review, so you can look before you put them in the Trash.
#
#   bash apply-cleanup.sh            preview only: shows what would move, moves nothing
#   bash apply-cleanup.sh --apply    moves the files and writes an undo list
#   bash undo-cleanup.sh             moves everything back (uses the newest undo list)

set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
LIST="$DIR/moves.tsv"
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1
UNDO="$DIR/undo-$(date +%Y%m%d-%H%M%S).tsv"

if [ ! -f "$LIST" ]; then echo "moves.tsv not found next to this script"; exit 1; fi

if [ $APPLY = 1 ]; then
  echo "Moving files. Close VS Code, terminals and apps that have these folders open first."
  mkdir -p "$HOME/Documents/01 Current work" "$HOME/Documents/02 Ongoing" \
           "$HOME/Documents/03 Reference" "$HOME/Documents/04 Archive" \
           "$HOME/Pictures/Screenshots" "$HOME/Downloads/_To Decide"
  : > "$UNDO"
else
  echo "PREVIEW: nothing is moved. Run with --apply to do it."
fi

moved=0; skipped=0; missing=0; failed=0
while IFS=$'\t' read -r src dst why rest; do
  [ -z "$src" ] && continue
  S="$HOME/$src"; T="$HOME/$dst"
  if [ ! -e "$S" ]; then
    missing=$((missing+1)); echo "not found (already moved?): $src"; continue
  fi
  if [ -e "$T" ]; then
    skipped=$((skipped+1)); echo "skipped, something is already at: $dst"; continue
  fi
  if [ $APPLY = 1 ]; then
    if mkdir -p "$(dirname "$T")" && mv -n "$S" "$T" && [ -e "$T" ] && [ ! -e "$S" ]; then
      printf '%s\t%s\n' "$dst" "$src" >> "$UNDO"
      moved=$((moved+1))
    else
      failed=$((failed+1)); echo "FAILED: $src"
    fi
  else
    moved=$((moved+1))
  fi
done < <(tail -n +2 "$LIST")

echo
if [ $APPLY = 1 ]; then
  echo "Moved: $moved   Skipped: $skipped   Not found: $missing   Failed: $failed"
  echo "Undo list: $UNDO"
  echo "Next: open ~/Downloads/_Trash review, check it, then select all and press Cmd+Delete."
  [ $failed -gt 0 ] && echo "Some moves failed. If macOS asked Terminal for access to Desktop, Documents or Downloads, allow it and run again."
else
  echo "Would move: $moved   Would skip: $skipped   Not found: $missing"
fi
