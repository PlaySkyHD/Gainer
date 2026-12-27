# Tasks

## 1. Einstufung

- [x] 1.1 Verweis in `acceptance_section` und in der gemeinsamen Prüfung `acceptance_of`. Prüfung: `python3 -m unittest tests/skills/test_review_brief.py`, vorher rot.
- [x] 1.2 Ausnahme in `code-review.instructions.md`, Verweise beim Akzeptanzkriterium und in `implement-issue`. Prüfung: `git grep -n 'Schweregrade“' -- .agents` nennt alle drei Dateien.

## 2. Abschluss

- [x] 2.1 `scripts/lint.sh`, `scripts/check_skill_layers.py` und `openspec validate downgrade-loud-impossible-inputs --strict` grün.
