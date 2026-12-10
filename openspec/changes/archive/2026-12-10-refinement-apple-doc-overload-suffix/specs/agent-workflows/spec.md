## ADDED Requirements

### Requirement: Pfad überladener Symbole in der Apple-Entwicklerdoku
Liefert die JSON-Quelle der Apple-Entwicklerdoku für einen Symbolpfad HTTP 404, SHALL das Refinement die JSON der Elternseite lesen und den Pfad aus deren `references[].url` übernehmen, statt Pfade zu raten, weil überladene Symbole ein Suffix im Pfad tragen. `refinement-readiness.md` SHALL diesen Weg mit einem Beispielpfad samt Suffix nennen.

#### Scenario: Überladene Methode ohne Suffix liefert 404
- **GIVEN** das Refinement belegt das Verhalten von `HKHealthStore.delete(_:withCompletion:)` und `https://developer.apple.com/tutorials/data/documentation/healthkit/hkhealthstore/delete(_:withcompletion:).json` liefert HTTP 404
- **WHEN** es den gültigen Pfad sucht
- **THEN** liest es `healthkit/hkhealthstore.json`, übernimmt aus `references[].url` den Pfad mit Suffix, etwa `healthkit/hkhealthstore/delete(_:withcompletion:)-17hzm`, und liest dessen JSON-Quelle
