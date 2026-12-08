#!/usr/bin/env bash
# Runs dark_mode_migrate.py over the given dirs/files, then re-runs it with
# --skip for every site the analyzer rejects (e.g. colours inside static const
# fields, where `context` isn't available), until the files analyze cleanly.
#
# Usage: tools/dark_mode_run.sh lib/views/home lib/views/splash ...
# Printable documents (PDF builders, ticket / invoice widgets) are skipped so
# shared tickets stay light.
set -euo pipefail
cd "$(dirname "$0")/.."

files=$(find "$@" -name '*.dart' \
  | grep -viE 'pdf|invoice|ticket_widget|/data/|/domain/|/bloc/|_bloc\.dart|_event\.dart|_state\.dart' \
  | sort)
[ -z "$files" ] && { echo "no files"; exit 0; }

backup=$(mktemp -d)
for f in $files; do mkdir -p "$backup/$(dirname "$f")"; cp "$f" "$backup/$f"; done

skips=()
for round in 1 2 3 4 5 6; do
  for f in $files; do cp "$backup/$f" "$f"; done
  out=$(python3 tools/dark_mode_migrate.py ${skips[@]+"${skips[@]}"} $files)
  echo "$out" | tail -1
  changed=$(cd . && git diff --name-only -- $files; git ls-files --others --exclude-standard -- $files)
  [ -z "$changed" ] && break
  errs=$(dart analyze --format=machine $changed 2>&1 | grep '^ERROR|' || true)
  [ -z "$errs" ] && { echo "clean after round $round"; break; }
  n=0
  while IFS='|' read -r sev typ code file line col len msg; do
    rel=${file#"$PWD/"}
    imp=$(echo "$out" | awk -v f="$rel" '$1=="#import-after-line" && $3==f {print $2}')
    orig=$line
    if [ -n "$imp" ] && [ "$line" -gt "$imp" ]; then orig=$((line-1)); fi
    skips+=(--skip "$rel:$orig"); n=$((n+1))
  done <<< "$errs"
  echo "round $round: $n analyzer errors -> skipping those lines"
done
dart analyze --format=machine $files 2>&1 | grep '^ERROR|' || echo "no analyzer errors"
rm -rf "$backup"
