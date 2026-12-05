# Tasks

## 1. Regel

- [x] 1.1 `.agents/skills/refinement/SKILL.md`, Schritt 6: nach der Vollständigkeitsprüfung den Entscheidungsabgleich ergänzen (Quelle jeder materiellen Entscheidung zu Scope, Speicherung/Sync, Agent-Zugriff und Nutzerbedienung; technische Ausgestaltung getrennt; Agent-Vorschlag, Ist-Verhalten oder unbeantwortete Empfehlung ersetzen keine Nutzerentscheidung; ohne Quelle offene Frage, kein ready, kein Todo). Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_refinement_readiness.py`: Strukturtest, dass Schritt 6 den Entscheidungsabgleich mit den vier Entscheidungsbereichen, beiden zulässigen Quellen, der getrennten technischen Ausgestaltung und „kein ready und kein Todo“ enthält; `python3 -m unittest tests/skills/test_refinement_readiness.py` grün (vor 1.1 rot).
- [x] 2.2 `python3 scripts/check_skill_layers.py` grün ohne Registry-Änderung (`git diff --exit-code .agents/skills/layers.json`), `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `openspec validate refinement-decision-source --strict` grün.
