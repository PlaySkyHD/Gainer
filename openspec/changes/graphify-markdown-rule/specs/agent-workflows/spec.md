## ADDED Requirements

### Requirement: Graph-Navigation nur für Code
Weil der lokale graphify-Graph code-only ohne Markdown-Knoten entsteht, SHALL die graphify-Regel in `CLAUDE.md` reine Markdown-Fragen (Skills und Regeln unter `.agents/`, Specs unter `openspec/`, READMEs, Runbooks) von „`graphify query` vor dem ersten grep“ ausnehmen und dafür `git grep` nennen. Fragen, die auch Code betreffen, SHALL der Agent weiter mit `graphify query` beginnen. Der SessionStart-Hinweis ohne Warnung SHALL dieselbe Trennung nennen.

#### Scenario: Reine Frage zu Skill- oder Spec-Text
- **GIVEN** `graphify-out/graph.json` existiert und die Frage betrifft nur Text in `.agents/skills/` oder `openspec/specs/`
- **WHEN** der Agent die Fundstellen sucht
- **THEN** sucht er direkt mit `git grep` ohne vorheriges `graphify query`

#### Scenario: Frage mit Code-Bezug
- **GIVEN** `graphify-out/graph.json` existiert und die Frage betrifft Code, allein oder zusammen mit Markdown
- **WHEN** der Agent mit der Suche beginnt
- **THEN** führt er zuerst `graphify query` aus

#### Scenario: SessionStart-Hinweis nach erfolgreichem Aufbau
- **GIVEN** der SessionStart-Hook hat den Graph ohne Fehler aufgebaut
- **WHEN** er seinen `additionalContext` ausgibt
- **THEN** nennt der Hinweis `graphify query` für Code-Navigation und `git grep` für Markdown, und die Warnmeldung bei Fehlern bleibt unverändert
