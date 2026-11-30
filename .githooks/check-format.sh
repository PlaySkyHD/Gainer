#!/usr/bin/env bash
# Checks the formatting of the given files with the rules the CI uses:
# dart format for the app, dotnet format whitespace for C#. Fast enough for every commit.
# The CI additionally runs the full `dotnet format` (style and analyzers), `flutter analyze` and all tests.
set -uo pipefail

dart_files=()
cs_files=()
for file in "$@"; do
  [[ -f "$file" ]] || continue
  case "$file" in
    apps/mobile/*.dart) dart_files+=("$file") ;;
    *.cs) cs_files+=("$file") ;;
  esac
done

status=0
if ((${#dart_files[@]})); then
  if ! dart format --output=none --set-exit-if-changed "${dart_files[@]}" >/dev/null; then
    echo "dart format: unformatted files. Fix with:" >&2
    echo "  dart format ${dart_files[*]}" >&2
    status=1
  fi
fi
if ((${#cs_files[@]})); then
  if ! dotnet format whitespace --folder --verify-no-changes --include "${cs_files[@]}"; then
    echo "dotnet format: unformatted files. Fix with:" >&2
    echo "  dotnet format whitespace --folder --include ${cs_files[*]}" >&2
    status=1
  fi
fi
exit "$status"
