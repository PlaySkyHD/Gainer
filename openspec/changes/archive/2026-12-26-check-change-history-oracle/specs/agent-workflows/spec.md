## ADDED Requirements

### Requirement: Unabhängiges Soll für Änderungsverläufe
Hängt ein Ergebnis, das App und Server beide rechnen, von der Reihenfolge gespeicherter Änderungen ab, SHALL `backend.instructions.md` zusätzlich zum differenziellen Vergleich verlangen, im selben Skript zufällige Folgen über die echte Schreibfunktion einer Seite abzuspielen und die echte Lesefunktion mit einem Soll zu vergleichen, das nach der Spec ohne deren Code geführt wird. Die Folgen SHALL die erste Änderung überhaupt, zwei im selben Zeitraum und das Zurücknehmen enthalten.

#### Scenario: Entwurfsfehler auf beiden Seiten
- **GIVEN** App und Server behandeln ein in derselben Woche von 5 auf 3 korrigiertes erstes Wochenziel gleich falsch
- **WHEN** der Agent vor dem ersten Review die Folgen gegen das Ziel am Ende jeder Woche prüft
- **THEN** zeigt der Vergleich mit dem Soll eine Abweichung, obwohl beide Seiten übereinstimmen
- **AND** die Ursache bekommt einen Fall in der gemeinsamen Fixture

#### Scenario: Rechnung ohne Änderungsverlauf
- **GIVEN** ein Diff ändert nur die Rundung eines Mittelwerts in App und Server
- **WHEN** der Agent das erste Review vorbereitet
- **THEN** genügt der differenzielle Vergleich
