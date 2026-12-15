# Proposal

## Why

Mehrere agent-retro-Issues leiteten die Semantik einer Sonar-Regel aus einem einzelnen Befund ab: #1017 (`python:S6395`), #1027 (`python:S5899`), #872/#1030 (S1192), im Batch `retro-20261215a` zusätzlich #1042 und #1055. Erst das Lesen des Analyzer-Quellcodes zeigte das tatsächliche Verhalten. Der Punkt zum Fremdwerkzeug-Verhalten in `.agents/skills/refinement-readiness.md` nennt Belegwege für GitHub- und Apple-Doku, aber keinen für Sonar (#1037).

## What Changes

- `.agents/skills/refinement-readiness.md`, Punkt „Hängt ein erwartetes Ergebnis vom Verhalten eines Fremdwerkzeugs ab“: nach dem Apple-Teil den Belegweg für Sonar-Regeln anhängen: Plugin-Version über `api/plugins/installed`, Check-Klasse über die GitHub-Code-Suche in `SonarSource/sonar-python` bzw. `sonar-dotnet`, Lesen am Ref der Plugin-Version (sonar-python ohne Tags nach 4.26.0.19456: `master` mit Commit-SHA und pom-Version), Regex-Finder in `sonar-analyzer-commons` am Tag aus `sonar-analyzer-commons.version`, Dart über `api/rules/show` und beobachtete Befunde.

Non-Goals: `retro/SKILL.md` (verweist bereits auf den Punkt), ein Skript für die Suche, Änderungen an der Sonar-Konfiguration.

Security: keine Auswirkung auf App, API oder Daten. Breaking Changes: keine.

Einordnung: Agent-Workflow, keine Produktfunktion; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Sonar-Regelquelle im Refinement“.

## Impact

`.agents/skills/refinement-readiness.md`.
