# Tasks

## 1. Skript

- [x] 1.1 `tests/skills/test_deploy_release_hint.py` für gleich, abweichend, 404, API-Fehler und ungültige Argumente schreiben (rot)
- [x] 1.2 `scripts/deploy_release_hint.py` umsetzen, bis die Tests grün sind

## 2. Workflow

- [x] 2.1 Schritt in `deploy.yml`, Job `resolve-ref`, mit `workflow_ref`-Bedingung, `continue-on-error: true` und `GH_TOKEN`; Strukturtest in `tests/skills/test_release_workflow.py` ergänzen (Prüfung: Test grün, CI-Job der Skill-Tests)

## 3. Dokumentation

- [x] 3.1 `README.md`, Abschnitt „CI und Auslieferung“, um `release.yml` und die Rollen der manuellen Wege ergänzen (Prüfung: Diff-Review)
- [x] 3.2 `deploy/RUNBOOK.md`, Abschnitt „Release“, Satz zum Hinweis ergänzen (Prüfung: Diff-Review)
