## ADDED Requirements

### Requirement: Protokoll 5 ohne Übungskategorien

Protokoll 5 SHALL den Ressourcentyp `ExerciseCategory` und das Feld `categoryIds` eigener Übungen nicht mehr kennen. `CustomExercise` MUST Protokoll 5 als Mindestprotokoll haben, damit ältere Apps keine Übungen ohne Kategorien erhalten oder senden. Server und App MUST Kategorien samt Zuordnungen und wartenden oder protokollierten Kategorie-Änderungen löschen, ohne andere offene Änderungen zu verlieren; `categoryIds` in älteren Einträgen SHALL ignoriert werden.

#### Scenario: Update mit wartender Kategorie
- **GIVEN** die App mit Protokoll 4 hat offline eine eigene Kategorie angelegt und eine eigene Übung geändert
- **WHEN** der Nutzer auf die App mit Protokoll 5 aktualisiert und synchronisiert
- **THEN** sendet sie nur die Übungsänderung ohne `categoryIds`, der Server nimmt sie an, und keine Kategorie bleibt lokal oder auf dem Server erhalten

#### Scenario: Alte App nach dem Update des Servers
- **GIVEN** das Konto hat eine eigene Übung und ein zweites Gerät mit einer App mit Protokoll 4
- **WHEN** das zweite Gerät synchronisiert
- **THEN** antwortet die Registrierung mit `upgrade_required`, und die App behält ihre offenen Änderungen bis zum Update
