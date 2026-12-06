## 1. App-Notes

- [x] 1.1 `scripts/release_app_notes.py`: `SECTIONS` um „KI-Assistenten“ nach „Fehlerbehebungen“, Docstring; Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`
- [x] 1.2 Tests in `tests/skills/test_release_app_notes.py`: Abschnitt übernommen, Reihenfolge, TestFlight-Text, nur-KI-Abschnitt ergibt nicht leere `sections` und `has_app_notes` true (`tests/skills/test_release_guard.py`); Prüfung: wie 1.1, Tests vor 1.1 rot

## 2. Skill und Betrieb

- [x] 2.1 `.agents/skills/release/SKILL.md` Schritt 3: Abschnitt `## KI-Assistenten` mit Auslöser, Erkennung und Formulierung; Prüfung: `python3 scripts/check_skill_layers.py`
- [x] 2.2 `deploy/RUNBOOK.md` (Release) nennt die drei nutzersichtbaren Abschnitte; Prüfung: `git grep -n "KI-Assistenten" -- deploy/RUNBOOK.md`

## 3. Prüfen

- [x] 3.1 `openspec validate release-ai-assistants-note --strict`
