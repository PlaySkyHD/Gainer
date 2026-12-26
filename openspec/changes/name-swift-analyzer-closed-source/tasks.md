# Tasks

## 1. Regel ändern

- [x] 1.1 In `.agents/skills/refinement-readiness.md` den Satz zum Dart-Analyzer durch die Regel für Dart und Swift samt Abfrage für PR-Befunde und Gegenprobe ersetzen. Prüfung: `git grep -c -F` liefert dort je `1` für `Die Analyzer für Dart und Swift sind nicht quelloffen`, `pullRequest=<n>` und `api/project_pull_requests/list`; `git grep -n -F 'Der Dart-Analyzer ist nicht quelloffen' -- .agents` endet mit Exit 1.
- [x] 1.2 Die Befehle der Regel gegen SonarCloud ausführen. Prüfung: `swift:S1186` liefert mit `pullRequest=1209` 2 Befunde, ohne `pullRequest` `total 0`; die Gegenprobe gibt für 1209 `1` und für 319 `0` aus.

## 2. Prüfungen

- [x] 2.1 `git diff --name-only origin/main` nennt nur `.agents/skills/refinement-readiness.md` und `openspec/`.
- [x] 2.2 `openspec validate name-swift-analyzer-closed-source --strict` und `python3 scripts/check_skill_layers.py` grün, `scripts/lint.sh` ohne neue Befunde.
