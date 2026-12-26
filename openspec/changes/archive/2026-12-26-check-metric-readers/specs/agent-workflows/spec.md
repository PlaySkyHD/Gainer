## ADDED Requirements

### Requirement: Leser einer Kennzahl mit geänderter Bedeutung prüfen
Ändert ein Diff, was ein Feld oder eine Kennzahl zählt, oder bekommt ein Enum einen neuen Wert, SHALL `backend.instructions.md`, Abschnitt „Code“, verlangen, vor dem ersten Review jeden Leser unter `src` ohne Migrationen zu prüfen, auch unveränderte und indirekte, und alte und neue Fälle gemischt zu bedenken. Leser, die danach auf eine Liste zugreifen oder auf Teilen-Seiten persönliche Werte ausblenden, SHALL einen Test mit dem neuen Fall bekommen.

#### Scenario: Kennzahl zählt zusätzliche Sätze
- **GIVEN** ein Diff lässt `BlockStatistics.SetCount` auch Sätze auf Zeit zählen, und `ShareMonthSnapshots.Lifts` ist nicht Teil des Diffs
- **WHEN** der Agent das erste Review vorbereitet
- **THEN** findet er `Lifts` mit dem Suchbefehl, legt das Verhalten für reine Zeitübungen fest und testet einen Monat mit einer solchen Übung

#### Scenario: Neuer Enum-Wert gemischt mit alten Daten
- **GIVEN** ein Diff gibt `ExerciseType` einen neuen Wert, und eine Übung hat Blöcke mit altem und neuem Typ
- **WHEN** der Agent die Leser auf Teilen-Seiten durchgeht
- **THEN** testet er, dass ohne freigegebenes Körpergewicht kein Gewichtsrekord erscheint, gleich welcher Block zuerst steht
