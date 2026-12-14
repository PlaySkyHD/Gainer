#!/usr/bin/env bash
# Runs the pinned OpenSpec CLI from tools/openspec/node_modules with telemetry off. The CLI otherwise
# sends a usage event per command and checks the npm registry for updates; OPENSPEC_TELEMETRY=0 turns
# off both (an explicit `openspec version --check` still asks the registry). Works from any working
# directory and passes all arguments and the exit code through.
set -euo pipefail

# Without CDPATH, cd resolves a relative script path against the working directory only and prints nothing.
cli="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/node_modules/.bin/openspec"

if [[ ! -x "$cli" ]]; then
  echo "openspec: pinned CLI missing at $cli. Install it with:" >&2
  echo "  npm ci --ignore-scripts --prefix tools/openspec" >&2
  exit 1
fi

export OPENSPEC_TELEMETRY=0
exec "$cli" "$@"
