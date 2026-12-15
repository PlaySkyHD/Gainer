#!/usr/bin/env bash
# Static checks for Python, shell scripts, GitHub workflows and the skill graph, locally and in CI
# (ci.yml, job lint). Checks tracked and new, not ignored files. Every check runs, so one run
# lists every failure. Tools are pinned in tools/lint/requirements.txt; .venv-lint/bin in the
# repository root goes first on PATH when it exists. Install them with the command in $install.
# Exit 1: a check failed. Exit 2: not checked (no repository, or lint tools missing).
# Fixes: ruff check --fix, ruff format. Configuration: pyproject.toml, .github/actionlint.yaml.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2
# No tool reads input; actionlint waits forever on an open socket as stdin.
exec </dev/null

install='python3 -m venv .venv-lint && .venv-lint/bin/pip install --require-hashes -r tools/lint/requirements.txt'
if [[ -d .venv-lint/bin ]]; then
  PATH="$PWD/.venv-lint/bin:$PATH"
fi
missing=()
for tool in ruff mypy complexipy shellcheck actionlint zizmor; do
  command -v "$tool" >/dev/null || missing+=("$tool")
done
if ((${#missing[@]})); then
  echo "Missing lint tools: ${missing[*]}" >&2
  echo "Install them in the repository root: $install" >&2
  exit 2
fi

# existing <pathspec...>: tracked and new, not ignored files that exist in the working tree,
# so a file deleted but still in the index reaches no tool. NUL-separated, because Git quotes
# paths with special characters otherwise. The leading ./ keeps a first character such as - (option)
# or @ (Mypy argument file) from changing what a tool reads.
existing() {
  local pathspecs=("$@")
  local file
  while IFS= read -r -d '' file; do
    if [[ -e $file ]]; then
      printf './%s\0' "$file"
    fi
  done < <(git ls-files -z --deduplicate --cached --others --exclude-standard -- "${pathspecs[@]}")
}

mapfile -t -d '' python < <(existing '*.py')
mapfile -t -d '' shell < <(existing '*.sh' '.githooks/*')
mapfile -t -d '' specs < <(existing ':(glob)openspec/specs/*/spec.md')
failed=()
# check <label> <command...>: the label stands in for the file lists, which would fill the log.
check() {
  local label="$1"
  shift
  echo "== $label"
  "$@" || failed+=("$label")
}

# cd_cdpath <file...>: a command substitution that starts with cd, also in backquotes or with cd
# on the next code line after an opening parenthesis at the end of a line. Without CDPATH='' in
# front, cd searches a relative target in CDPATH first and prints it (shell.instructions.md).
# Comment and blank lines are skipped. awk exit 0 (lines found) and 2 (error) fail.
cd_cdpath() {
  local files=("$@")
  local status=0
  # shellcheck disable=SC2016 # $ and ` are part of the awk patterns.
  awk '
    FNR == 1 { open = 0 }
    /^[ \t]*(#|$)/ { next }
    (open && /^[ \t]*cd[ \t]/) || /\$\([ \t]*cd[ \t]/ || /`[ \t]*cd[ \t]/ {
      print FILENAME ":" FNR ": " $0
      found = 1
    }
    { open = /\$\([ \t]*$/ }
    END { exit !found }
  ' "${files[@]}" || status=$?
  ((status == 1))
}

# spec_blank_lines <file...>: a heading ## to #### whose previous line is not blank, outside code
# blocks (a line starting with ``` toggles them) and except in the first line of a file. A local
# main merge with merge=union (.gitattributes) joins the requirements both sides appended to a main
# spec without a blank line, and openspec validate does not check blank lines (#1080).
# awk exit 0 (lines found) and 2 (error) fail.
spec_blank_lines() {
  local files=("$@")
  local status=0
  awk '
    FNR == 1 { fence = 0 }
    /^```/ { fence = !fence }
    FNR > 1 && !fence && /^###?#? / && prev !~ /^[ \t]*$/ {
      print FILENAME ":" FNR ": " $0
      found = 1
    }
    { prev = $0 }
    END { exit !found }
  ' "${files[@]}" || status=$?
  ((status == 1))
}

check ruff-check ruff check --force-exclude "${python[@]}"
check ruff-format ruff format --check --force-exclude "${python[@]}"
check mypy mypy "${python[@]}"
check complexipy complexipy --failed "${python[@]}"
check shellcheck shellcheck "${shell[@]}"
check cd-cdpath cd_cdpath "${shell[@]}"
check spec-blank-lines spec_blank_lines "${specs[@]}"
check actionlint actionlint
check zizmor zizmor --quiet --offline --min-severity medium .github/workflows
check skill-layers python3 scripts/check_skill_layers.py
check sonar-python python3 scripts/check_sonar_python.py "${python[@]}"

if ((${#failed[@]})); then
  echo "Failed: ${failed[*]}" >&2
  exit 1
fi
