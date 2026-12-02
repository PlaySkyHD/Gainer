## 1. Workflow und Regeln
- [x] 1.1 `paths` in `sonar-backend.yml` (push und pull_request) auf alle indexierten Pfade außerhalb von `sonar.exclusions` erweitern.
- [x] 1.2 `read-sonar-issues` und Lesson in `docs/agent-lessons-learned.md`, Abschnitt 7, anpassen.

## 2. Validierung
- [x] 2.1 `tests/skills/test_sonar_backend_paths.py` ist vor der Workflow-Änderung rot (33 nicht abgedeckte Dateien) und danach grün.
- [x] 2.2 actionlint, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills` grün.
- [x] 2.3 `openspec validate --specs --strict` grün; Change im selben PR archivieren.
