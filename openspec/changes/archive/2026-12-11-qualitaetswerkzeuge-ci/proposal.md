# Proposal

## Why

Ein Pull Request startete bis zu sieben Workflows: CI, Mobile CI, OpenSpec, Skill architecture, SonarQube Backend, SonarQube App und Backup drill. Backend- und Flutter-Tests liefen doppelt, einmal für die CI und einmal für Sonar, Flutter dazu in zwei Zeitzonen. Der iOS-Simulator lief für jede App-Änderung, auch wenn sich kein Swift änderte. Viele Tests prüften Wortlaut von Markdown, Workflows und Texten statt Verhalten. Konventionen standen als Sätze in Instructions, obwohl ein Werkzeug sie prüfen kann (#938).

## What Changes

- `ci.yml` ist der einzige Workflow für Pull Requests und `main` (dazu `issue-linkage.yml`). Der Job `changes` wählt mit `scripts/ci_changes.py` die nötigen Jobs; jeder Test läuft einmal, mit Sonar-Token speist derselbe Lauf die Analyse.
- `mobile.yml` wird nur noch aufgerufen (von `ci.yml`, `release.yml`, `testflight-refresh.yml`) oder manuell gestartet. Flutter-Tests laufen einmal in Europe/Berlin mit Goldens und Coverage; iOS-Build und XCTest nur bei nativen Änderungen, signierten Builds und im wöchentlichen Lauf.
- Entfernt: `openspec.yml`, `skills.yml`, `sonar-backend.yml`, `sonar-app.yml`, `backup-drill.yml` (als Jobs in `ci.yml`), `ios-signing-diagnostics.yml` (einmaliges Diagnosewerkzeug), der zweite Flutter-Testlauf in UTC, der Simulator-Aufräumschritt auf Wegwerf-Runnern und die Wortlaut-Greps der Datenschutzseite im Edge-Smoke.
- Jeder Job, der für Pull Requests laufen kann, endet in höchstens 12 Minuten (`test_ci_budget`).
- `scripts/lint.sh`: Ruff, Mypy, complexipy, shellcheck, actionlint, zizmor und die Skill-Schichten, lokal und im Job `lint`; Werkzeuge mit Hashes gepinnt, Dependabot aktualisiert sie. zizmor-Befunde in den Workflows sind behoben.
- `pr_wait.py` erwartet nur noch `ci.yml` und `issue-linkage.yml` und erkennt Sonar an den Jobs von `ci.yml`.
- Backend: `AnalysisLevel latest-recommended` mit Code-Style im Build, Architekturtests für Konventionen und Nutzerisolation im EF-Modell, wöchentliche Mutationstests mit Stryker.NET (`mutation.yml`).
- TLA+-Modell des Sync-Protokolls (`formal/sync`) mit TLC im Job `formal`.
- Testrichtlinie `.agents/instructions/testing.instructions.md`; Tests mit wenig Wert sind gelöscht, Regeln aus Instructions, die ein Werkzeug prüft, sind durch den Verweis auf die Prüfung ersetzt.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: ein CI-Workflow mit Laufzeitbudget und statischer Analyse; Backend- und App-Konventionen als Prüfung; wöchentliche Mutationstests; Sonar-Abdeckung über `ci_changes.py`; `pr_wait` erwartet `ci.yml` und `issue-linkage.yml`.
- `operations`: Backup-Drill als Job von `ci.yml`.
- `ios-app`: iOS-Build und XCTest nur bei nativen Änderungen; Node nur im Job `lint`.

## Impact

- `Directory.Build.props`, `.editorconfig`, `tests/Gainer.ArchitectureTests`, `tests/mutation/`, CA1305-Korrekturen in der Teilen-Seite (Ausgabe unverändert, da das Image invariant formatiert).
- `.github/workflows/*`, `scripts/ci_changes.py`, `scripts/lint.sh`, `scripts/pr_wait.py`, `pyproject.toml`, `tools/lint/`, `.githooks/check-format.sh`, Tests unter `tests/skills/`.
- Instructions, Skills (`create-pull-request`, `read-sonar-issues`), `README.md`, `apps/mobile/README.md`, `deploy/RUNBOOK.md`.
- Kein Einfluss auf App, API, Sync-Protokoll oder Datenbank. Release, Deploy und TestFlight-Erneuerung behalten ihre Schutzfunktionen.
