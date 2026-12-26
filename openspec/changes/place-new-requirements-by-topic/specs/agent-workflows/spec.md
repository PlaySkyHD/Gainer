## ADDED Requirements

### Requirement: Neue Anforderungen stehen nicht am Ende der Hauptspec
`implement-issue` SHALL im Archiv-Commit jede neue Anforderung, die `openspec archive` ans Ende einer Hauptspec hängt, samt Szenarien unverändert hinter eine thematisch verwandte weiter oben verschieben, nicht hinter die bisher letzte. Steht eine eigene neue Anforderung nach einem lokalen Main-Merge am Dateiende oder direkt neben einer fremden neuen, SHALL der Agent sie ebenso verschieben und das in den Merge-Commit aufnehmen. Hatte die Hauptspec vorher höchstens eine Anforderung, entfällt das.

#### Scenario: Anderer PR hängt am Dateiende an
- **GIVEN** der Archiv-Commit stellt die eigene neue Anforderung hinter eine verwandte weiter oben
- **WHEN** ein anderer PR mit einer neuen Anforderung am Ende derselben Hauptspec zuerst gemergt wird
- **THEN** meldet GitHub für den eigenen PR deshalb keinen Konflikt

#### Scenario: Zwei PRs wählen dieselbe Stelle
- **GIVEN** zwei parallele PRs stellen ihre neue Anforderung hinter dieselbe verwandte, und einer ist gemergt
- **WHEN** der Agent des anderen PRs main wegen des gemeldeten Konflikts lokal merged
- **THEN** verschiebt er seine Anforderung hinter eine andere verwandte und nimmt das per Amend in den Merge-Commit auf
