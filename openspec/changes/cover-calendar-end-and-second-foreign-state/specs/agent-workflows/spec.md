## ADDED Requirements

### Requirement: Kalenderende im differenziellen Vergleich
Rechnet ein Diff, der eine gemeinsame Rechnung, Rundung oder Schwelle von App und Server ändert, mit einem gespeicherten Datum weiter, SHALL `backend.instructions.md` für den differenziellen Vergleich und die Fixture je einen Fall mit 9999-12-31 und einen wenige Tage davor verlangen, sofern der Sync diese Werte annimmt.

#### Scenario: Pause bis zum letzten Datum
- **GIVEN** ein Diff sucht in App und Server den ersten Tag nach einer gespeicherten Pause, deren Ende der Sync nicht begrenzt
- **WHEN** der Agent das erste Review vorbereitet
- **THEN** enthalten Vergleich und Fixture eine Pause bis 9999-12-31 und eine, die wenige Tage davor endet

### Requirement: Zweiter fremder Stand in den Sync-Instructions
Die Sync-Instructions SHALL nennen, dass die App jede Serverversion einzeln anwendet und eine Merge-Regel für wartende Änderungen deshalb auch für den zweiten fremden Stand vor der Bestätigung der eigenen Änderung gilt. Was nur aus dem unbestätigten Stand hervorgeht, SHALL bis zur Bestätigung erhalten bleiben. Je Regel SHALL sie einen Test mit zwei fremden Ständen im selben Pull verlangen, einer davon gleich dem eigenen Stand.

#### Scenario: Neue Merge-Regel
- **GIVEN** ein Agent ändert in `mergeForeignChange` oder `adoptLocalDay` die Regel für einen Typ
- **WHEN** er die Sync-Instructions liest
- **THEN** testet er die Regel mit zwei fremden Ständen im selben Pull, einer davon gleich dem eigenen Stand
