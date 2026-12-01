## ADDED Requirements

### Requirement: Wiederverwendbare Suche vor Issue-Veröffentlichung
search-issue SHALL als read-only L1-Skill mehrere Suchvarianten, Status-/Label-Filter und Pagination für ein explizites Repository unterstützen. Er SHALL PRs ausschließen, Treffer deduplizieren und Suchgrenzen ausweisen. create-idea und retro SHALL ihn vor Veröffentlichungen zur Kandidatensuche verwenden; die fachliche Duplikatbewertung SHALL beim höheren Aufrufer bleiben.

#### Scenario: Gleiche Ursache über mehrere Suchvarianten
- **GIVEN** dieselbe bestehende Verbesserung wird über zwei Suchvarianten gefunden
- **WHEN** search-issue die Ergebnisse liefert
- **THEN** erscheint das Issue einmal mit den zugehörigen Suchvarianten und seinem offenen oder geschlossenen Zustand.

#### Scenario: Unvollständige Suche
- **GIVEN** das beauftragte Limit ist kleiner als die Trefferzahl
- **WHEN** die Suche endet
- **THEN** kennzeichnet das Ergebnis die Suche als unvollständig; API-Fehler gelten nicht als leere Trefferliste.
