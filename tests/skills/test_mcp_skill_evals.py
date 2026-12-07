"""Prüft das Format der MCP-Skill-Eval-Fälle unter tests/mcp-skill-evals.

Ohne PyYAML, weil skills.yml keine Abhängigkeiten installiert: `case.yaml` und
`prompt.md` werden als Text gelesen. Hat ein Fall `files/`, endet `prompt.md`
mit `Input files: <Dateien>` (genau die Dateien unter `files/`), `case.yaml`
setzt unter `context:` `scaffold_script: place-files.sh`, und `place-files.sh` ist ausführbar.
Fälle ohne `files/` haben weder die Zeile noch `scaffold_script`.
"""

import os
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EVALS = ROOT / "tests" / "mcp-skill-evals"
INPUT_PREFIX = "Input files:"
SCAFFOLD_LINE = "scaffold_script: place-files.sh"


def _cases() -> list[Path]:
    return sorted(path for path in EVALS.glob("*/evals/*") if path.is_dir())


def _fixture_files(files_dir: Path) -> set[str]:
    return {
        path.relative_to(files_dir).as_posix()
        for path in files_dir.rglob("*")
        if path.is_file()
    }


def _problems_without_files(prompt_lines: list[str], case_lines: list[str]) -> list[str]:
    problems: list[str] = []
    if any(line.startswith(INPUT_PREFIX) for line in prompt_lines):
        problems.append("prompt.md hat eine `Input files:`-Zeile, aber es gibt kein files/")
    if any("scaffold_script" in line for line in case_lines):
        problems.append("case.yaml setzt scaffold_script, aber es gibt kein files/")
    return problems


def _input_files_problem(prompt_lines: list[str], files_dir: Path) -> str | None:
    non_empty = [line.strip() for line in prompt_lines if line.strip()]
    last = non_empty[-1] if non_empty else ""
    if not last.startswith(INPUT_PREFIX):
        return "letzte nichtleere Zeile von prompt.md beginnt nicht mit `Input files:`"
    listed = {name.strip() for name in last[len(INPUT_PREFIX):].split(",") if name.strip()}
    present = _fixture_files(files_dir)
    if listed != present:
        return f"`Input files:` nennt {sorted(listed)}, unter files/ liegen {sorted(present)}"
    return None


def _script_problem(script: Path) -> str | None:
    if not script.is_file():
        return "place-files.sh fehlt"
    if not os.access(script, os.X_OK):
        return "place-files.sh ist nicht ausführbar"
    return None


def _has_scaffold_under_context(case_lines: list[str]) -> bool:
    in_context = False
    for line in case_lines:
        if line and not line[0].isspace():
            in_context = line.rstrip() == "context:"
        elif in_context and line.strip() == SCAFFOLD_LINE:
            return True
    return False


def _problems(case: Path) -> list[str]:
    prompt_lines = (case / "prompt.md").read_text(encoding="utf-8").splitlines()
    case_lines = (case / "case.yaml").read_text(encoding="utf-8").splitlines()
    files_dir = case / "files"
    if not files_dir.is_dir():
        return _problems_without_files(prompt_lines, case_lines)
    problems = [
        _input_files_problem(prompt_lines, files_dir),
        _script_problem(case / "place-files.sh"),
    ]
    if not _has_scaffold_under_context(case_lines):
        problems.append(f"case.yaml enthält unter `context:` keine Zeile `{SCAFFOLD_LINE}`")
    return [problem for problem in problems if problem]


class McpSkillEvalCaseFormatTest(unittest.TestCase):
    def test_cases_are_found(self) -> None:
        self.assertTrue(_cases(), f"keine Eval-Fälle unter {EVALS}/*/evals/* gefunden")

    def test_case_format(self) -> None:
        for case in _cases():
            relative = case.relative_to(ROOT).as_posix()
            with self.subTest(case=relative):
                problems = _problems(case)
                if problems:
                    self.fail(f"{relative}: " + "; ".join(problems))


if __name__ == "__main__":
    unittest.main()
