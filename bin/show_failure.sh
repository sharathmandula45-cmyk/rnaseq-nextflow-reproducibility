#!/usr/bin/env bash
# Print the error block and the failing task's stderr for the most recent run.
# `nextflow log` knows which work directory each task used, which beats
# hunting through work/ by hand.
cd "$(dirname "$0")/.."

LOG=${1:-.nextflow.log}

echo "=================== nextflow error block ==================="
tr -d '\000' < "$LOG" 2>/dev/null | grep -A 40 "Error executing process" | head -50

echo
echo "=================== failing task stderr ===================="
# Work directory of the failed task, as reported in the error block.
dir=$(tr -d '\000' < "$LOG" 2>/dev/null \
      | grep -oE "Work dir:.*" | head -1 | sed 's/Work dir:[[:space:]]*//')

if [ -n "$dir" ] && [ -d "$dir" ]; then
  echo "work dir: $dir"
  echo "--- .command.err ---"
  tail -40 "$dir/.command.err" 2>/dev/null
  echo "--- .command.out ---"
  tail -20 "$dir/.command.out" 2>/dev/null
  echo "--- exit code ---"
  cat "$dir/.exitcode" 2>/dev/null
else
  echo "could not resolve the work directory from $LOG"
fi
