## Why

Sonar (`playskyhd_gainer_backend`) meldete in PR #592 zwölf und in PR #599 drei neue Befunde in Python-Skripten (`pythonsecurity:S8705`, `python:S6353`, `python:S1192`, `python:S8786`, `python:S6019`). Lokal meldet nichts davon; jede Runde kostete einen weiteren CI-Zyklus und eine Review-Runde. `.agents/instructions/agent-config.instructions.md` nennt für Agent-Skripte bisher nur S3776 und `python:S5778` (Issue #595).

## What Changes

- `.agents/instructions/agent-config.instructions.md`: die bestehende Sonar-Liste um vier Zeilen ergänzen:
  - `pythonsecurity:S8705`: CLI-Werte nicht in die argv von `subprocess`; Refs über stdin auflösen, Vorbild `resolve_commit` in `.agents/skills/release/scripts/collect_release_changes.py`.
  - `python:S6353`: in Regex `\d` statt `[0-9]`.
  - `python:S1192`: ein String-Literal, das dreimal oder öfter vorkommt, als Konstante anlegen.
  - `python:S8786`/`python:S6019`: keine benachbarten Quantoren über dieselben Zeichen, kein `.*?` vor optionalem Rest; Vorbild `_HEADING`/`_BULLET` in `scripts/release_app_notes.py`.
- Belege: SonarCloud-Befunde der PRs #592 und #599 (nach Fix `2abff278` bzw. `9c0d8828` als FIXED geschlossen).
- Non-Goals: keine Änderung an Skripten, Checks oder CI; keine lokale Sonar-Analyse. Keine Security-Auswirkungen auf Produktcode, keine Breaking Changes.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung, dass die Agent-Konfiguration die in Agent-Skripten beobachteten Python-Sonar-Regeln mit Abhilfe nennt.

## Impact

- `.agents/instructions/agent-config.instructions.md` (Sonar-Liste).
- Spec `openspec/specs/agent-workflows/spec.md` (ADDED-Anforderung).
