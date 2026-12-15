#!/usr/bin/env bash
# Validates the main specs with the pinned OpenSpec CLI when one of the given files lies under
# openspec/specs/. Active changes under openspec/changes/ may be committed incomplete; the CI
# validates the merged specs of every head as well. Runs from the repository root.
set -uo pipefail

cli=tools/openspec/node_modules/.bin/openspec
# The wrapper turns telemetry and the automatic update check off: a hook must not reach the network.
wrapper=tools/openspec/openspec.sh

touches_specs=0
for file in "$@"; do
  case "$file" in
    openspec/specs/*) touches_specs=1 ;;
    *) ;;
  esac
done
((touches_specs)) || exit 0

if [[ ! -x "$cli" ]]; then
  echo "openspec: pinned CLI missing at $cli. Install it with:" >&2
  echo "  npm ci --ignore-scripts --prefix tools/openspec" >&2
  exit 1
fi
if ! output="$("$wrapper" validate --specs --strict 2>&1)"; then
  printf '%s\n' "$output" >&2
  echo "openspec validate --specs --strict failed; fix the main specs before committing." >&2
  exit 1
fi
exit 0
