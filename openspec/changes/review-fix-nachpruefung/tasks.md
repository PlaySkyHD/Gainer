# Tasks

## 1. Skript und Tests

- [x] 1.1 `.agents/skills/code-review/scripts/review_brief.py`: Option `--fix-of` mit Pflicht `--prior` und Ausschluss von `--merge-of`, Vorbedingungen, Delta-Scope, Abschnitt „Fix-Nachprüfung“, gemeinsamer Rückfallabschnitt und Berichtsformat; Text der Merge-Nachprüfung nennt einen per Fix-Nachprüfung belegten Vor-Head. Prüfung: Tests aus 1.2.
- [x] 1.2 `tests/skills/test_review_brief.py`: Tests je Akzeptanzkriterium 1–4 über `main(argv)`. Prüfung: `python3 -m unittest tests.skills.test_review_brief` und Coverage neuer Zeilen ≥ 80 % wie im Job `lint`.

## 2. Skills

- [x] 2.1 `.agents/skills/code-review/SKILL.md` Schritt 4, Schritt 6 und Absatz danach: Aufruf mit `--fix-of`, vollständige Bedingung, Übernahme der Abdeckung für Merge- und Fix-Nachprüfung.
- [x] 2.2 `.agents/skills/pr-delivery/SKILL.md` Schritt 5 und `.agents/skills/pr-delivery/references/merge-gate.md`: Verweis auf die Fix-Nachprüfung. Prüfung: `git grep -n 'fix-of\|Fix-Nachprüfung' -- .agents/skills/code-review/SKILL.md .agents/skills/pr-delivery/SKILL.md .agents/skills/pr-delivery/references/merge-gate.md` trifft alle drei Dateien.

## 3. Prüfungen

- [x] 3.1 `tools/openspec/openspec.sh validate review-fix-nachpruefung --strict`, `python3 scripts/check_skill_layers.py` und `scripts/lint.sh` grün.
