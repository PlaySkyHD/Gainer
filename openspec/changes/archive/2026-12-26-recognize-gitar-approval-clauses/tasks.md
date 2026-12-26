# Tasks

## 1. Schlussformeln

- [x] 1.1 Fixtures `approved_german_pr1235.md` und `approved_german_pr1239.md` anlegen, `tests/skills/test_pr_wait.py` um die neuen Formeln und Gegenfälle ergänzen. Prüfung: Ohne die Änderung am Skript scheitern 11 Teiltests in `test_german_and_prefixed_approvals_are_ready`.
- [x] 1.2 `scripts/pr_wait.py`: Baustein `GERMAN_APPROVAL` und die englischen Formeln in `CLEAN_REVIEW` aufnehmen. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'` ist grün; mit einem testweise erlaubten „nicht “ scheitert `test_lower_case_foreign_prefix_or_trailing_text_after_a_formula_stays_action`.

## 2. Abschluss

- [x] 2.1 Skill-Tests, `scripts/lint.sh` und `tools/openspec/openspec.sh validate recognize-gitar-approval-clauses --strict` melden keinen Befund aus dieser Änderung.
