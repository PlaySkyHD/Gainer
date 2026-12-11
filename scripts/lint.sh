#!/usr/bin/env bash
# Static checks for Python, shell scripts, GitHub workflows and the skill graph, locally and in CI
# (ci.yml, job lint). Every check runs, so one run lists every failure. Tools are pinned in
# tools/lint/requirements.txt:
#   python3 -m venv .venv-lint && .venv-lint/bin/pip install --require-hashes -r tools/lint/requirements.txt
# Fixes: ruff check --fix, ruff format. Configuration: pyproject.toml, .github/actionlint.yaml.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
# No tool reads input; actionlint waits forever on an open socket as stdin.
exec </dev/null

mapfile -t python < <(git ls-files '*.py')
mapfile -t shell < <(git ls-files '*.sh' '.githooks/*')
failed=()
# check <label> <command...>: the label stands in for the file lists, which would fill the log.
check() {
  local label="$1"
  shift
  echo "== $label"
  "$@" || failed+=("$label")
}

check ruff-check ruff check --force-exclude "${python[@]}"
check ruff-format ruff format --check --force-exclude "${python[@]}"
check mypy mypy "${python[@]}"
check complexipy complexipy --failed "${python[@]}"
check shellcheck shellcheck "${shell[@]}"
check actionlint actionlint
check zizmor zizmor --quiet --offline --min-severity medium .github/workflows
check skill-layers python3 scripts/check_skill_layers.py

if ((${#failed[@]})); then
  echo "Failed: ${failed[*]}" >&2
  exit 1
fi
