## ADDED Requirements

### Requirement: Zwischenstand der Zieldateien vor dem Issue-Start
Vor Preflight oder Session-Start pro Issue, auch für Refinement, SHALL der Orchestrator die im Issue genannten Repository-Pfade ohne `openspec/specs/` mit `git log --oneline --first-parent --since=<createdAt> origin/main -- <pfade>` prüfen (`createdAt` aus `read_issue.py`). Treffer SHALL er mit Commit und PR als Hinweis auf ein mögliches `already-done` in Preflight und Brief übernehmen, ohne das Issue automatisch zu schließen oder zu überspringen.

#### Scenario: Treffer seit Anlage
- **GIVEN** ein Commit auf `origin/main` nach `createdAt` des Issues ändert eine im Issue genannte Zieldatei
- **WHEN** der Orchestrator die Session für das Issue startet
- **THEN** stehen Commit und PR als Hinweis auf ein mögliches `already-done` im Brief, und das Issue wird weder geschlossen noch übersprungen

#### Scenario: Nur Hauptspec-Commits
- **GIVEN** seit `createdAt` ändern nur Archiv-Commits die Hauptspec unter `openspec/specs/`
- **WHEN** der Orchestrator die Zieldateien prüft
- **THEN** lässt er diese Pfade weg, und der Brief enthält keinen Hinweis

#### Scenario: Kein Treffer
- **GIVEN** seit `createdAt` ändert kein Commit auf `origin/main` die genannten Zieldateien
- **WHEN** der Orchestrator die Session startet
- **THEN** startet sie ohne Hinweis
