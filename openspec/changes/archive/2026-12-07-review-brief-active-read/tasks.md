# Tasks

## 1. Aktives Lesen im Review-Brief

- [x] 1.1 `tests/skills/test_review_brief.py`: Test `test_rules_section_requires_active_read` ergänzen, der den Brief mit `brief(base, head, low)` erzeugt und im Abschnitt „## Pflichtpfade“ „`cat <pfad>`“, „`git ls-files <pfad>`“, „nie automatisch geladen“ und „ein pauschales „Regeln berücksichtigt“ genügt nicht“ prüft. Prüfung: Test zunächst rot.
- [x] 1.2 `.agents/skills/code-review/scripts/review_brief.py`, `rules_section()`: Einleitungssatz durch den Text aus dem Refinement von #749 ersetzen; die Existenzaussage gilt für Pfade ohne den Vermerk „fehlt (geprüft)“ (Konstante `MISSING`). Prüfung: Test aus 1.1 grün, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, `python3 scripts/check_skill_layers.py` grün, `review_brief.py --base origin/main --head HEAD --level low` zeigt die Anweisungen unter „## Pflichtpfade“.
