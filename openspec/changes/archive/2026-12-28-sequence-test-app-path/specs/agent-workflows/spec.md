## ADDED Requirements

### Requirement: Folgentest über den Weg der App mit Gegenprobe
`testing.instructions.md` SHALL für Tests aller kurzen Schrittfolgen gegen ein unabhängiges Soll verlangen, dass sie den Code über dieselbe Zusammenfassung wie die App speisen statt über nachgebaute Eingaben, dass sie bei einer Quelle ohne zugesicherte Reihenfolge in beiden Reihenfolgen laufen und dass vor dem Push jede Regel, einzeln in einer Kopie außerhalb des Worktrees entfernt, mindestens einen Test rot macht.

#### Scenario: Quelle ohne zugesicherte Reihenfolge
- **GIVEN** eine Quelle liefert zwei zeitgleiche Messungen ohne zugesicherte Reihenfolge
- **WHEN** der Agent den Test aller kurzen Schrittfolgen schreibt
- **THEN** speist der Test beide Lieferreihenfolgen über die Zusammenfassung der App ein und vergleicht jede mit dem unabhängigen Soll

#### Scenario: Regel ohne erreichenden Test
- **GIVEN** der Agent entfernt vor dem Push eine Regel in einer Kopie außerhalb des Worktrees, und alle Tests bleiben grün
- **WHEN** er das Ergebnis der Gegenprobe auswertet
- **THEN** ergänzt er einen Schritt oder einen Einzelfall, bis das Entfernen dieser Regel mindestens einen Test rot macht
