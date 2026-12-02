## Why

PR #489 änderte nur `.github/actions/setup-flutter-linux/action.yml` und `.github/workflows/dependabot-lockfiles.yml`. Der `paths`-Filter von `.github/workflows/sonar-backend.yml` enthielt aus `.github/` und `scripts/` nur einzelne Dateien, deshalb lief für den PR keine Sonar-Analyse. Der Scanner indexiert aber alles außer `sonar.exclusions` (`**/Migrations/**,apps/**,docs/skill-graph.html`). Erst ein späterer Lauf auf `main` fand `githubactions:S8550` und machte das Gate rot (#506, #509). `read-sonar-issues` wertete die Filterlücke zugleich als Beleg für Nichtbetroffenheit.

Der Komponentenbaum von `playskyhd_gainer_backend` zeigt zusätzlich indexierte Shell- und Docker-Dateien unter `deploy/`, `.githooks/` und `.claude/hooks/`, die ebenfalls außerhalb des Filters lagen. Dieselbe Lücke, deshalb im selben Change.

## What Changes

- `sonar-backend.yml`: In beiden `paths`-Listen ersetzen `scripts/**` und `.github/**` die Einzeleinträge; neu sind `deploy/**`, `.githooks/**` und `.claude/hooks/**`.
- Neuer Offline-Test `tests/skills/test_sonar_backend_paths.py`: push- und pull_request-Filter sind gleich, und jede versionierte analysierbare Datei außerhalb von `sonar.exclusions` löst den Workflow aus.
- `read-sonar-issues`: Nichtbetroffenheit nur, wenn kein geänderter Pfad indexiert wird; fehlt die Analyse trotz indexierter Änderung, ist Sonar `unknown`.
- `docs/agent-lessons-learned.md`, Abschnitt 7: Lesson auf alle indexierten Pfade verallgemeinert.

Kosten: ein Backend-Lauf dauert etwa 4 bis 5 Minuten und läuft nun zusätzlich bei PRs, die nur diese Pfade ändern.

Non-Goals: Änderungen an `sonar.exclusions`, am App-Workflow oder an `scripts/pr_wait.py`.

## Capabilities

### Modified Capabilities
- agent-workflows: Der Backend-Sonar-Workflow läuft für jede indexierte Datei; Nichtbetroffenheit wird am Index belegt.
