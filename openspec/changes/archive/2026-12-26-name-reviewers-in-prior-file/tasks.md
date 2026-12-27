## 1. Skript

- [x] 1.1 Tests in `FixRecheckTests` für fehlenden Abschnitt, zu kurze SHA, fehlende Reviewer-Zeile und erkannte Überschriften; vor der Änderung rot
- [x] 1.2 `check_prior_section` in `review_brief.py` und Aufruf in `recheck_of`; Tests aus 1.1 grün
- [x] 1.3 Bestehende Tests in `MergeRecheckTests` und `FixRecheckTests` auf Abschnitte mit Reviewer-Zeile umstellen (`python3 -m unittest tests/skills/test_review_brief.py`)

## 2. Regel

- [x] 2.1 `code-review/SKILL.md` Schritt 6 verlangt Abschnitt und Reviewer-Zeile je Runde (`git grep -n 'Der Abschnitt beginnt mit' -- .agents/skills/code-review/SKILL.md`)

## 3. Prüfung

- [x] 3.1 Skill-Tests, `scripts/lint.sh` und `openspec validate --specs --strict`
