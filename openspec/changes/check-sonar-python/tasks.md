# Tasks

## 1. Prüfung

- [x] 1.1 `scripts/check_sonar_python.py` mit S5778 und S3358 nach SonarPython; meldet für `899479a:tests/skills/test_set_issue_status.py` Z. 66, 68, 111, für `6c1832f6:…` Z. 145 und für `61d60758:.agents/skills/code-review/scripts/review_brief.py` Z. 445, auf `main` nichts.
- [x] 1.2 `tests/skills/test_check_sonar_python.py` über `main(argv)` mit höchstens einem Subprozess-Test; `.coveragerc-skills` nimmt das Skript auf, Coverage mindestens 80 %.
- [x] 1.3 `scripts/lint.sh` führt die Prüfung als `sonar-python` aus; Test in `tests/skills/test_lint_script.py`; eine ungestagte Testdatei mit Fixture-Aufruf im `assertRaisesRegex`-Block lässt `scripts/lint.sh` mit `Failed: sonar-python` scheitern, ohne sie ist es grün.

## 2. Regeln

- [x] 2.1 `.agents/instructions/agent-config.instructions.md`: S5778 und S3358 im Satz zu `scripts/lint.sh`, S5778 nicht mehr in der Liste, S1871 mit `SIM114` in der Liste; `pyproject.toml`-Kommentar an `SIM`.
- [x] 2.2 `openspec validate check-sonar-python --strict` und die Akzeptanz-Greps aus #1055 grün.
