## MODIFIED Requirements

### Requirement: Deutscher Basiskatalog

Der Basiskatalog SHALL gängige Übungen mit deutschem Namen, Equipment, mindestens einem Hauptmuskel aus der festen Muskelliste und einer kurzen Anleitung enthalten. Bestehende Basisübungen MUST ihre IDs behalten. Er SHALL alle Kraft- und Körpergewichtsübungen des MIT-lizenzierten exercises-dataset ohne Medien enthalten, ohne Dehn-, Mobilitäts- und reine Cardio-Übungen; Duplikate und Übungen, die einer Basisübung entsprechen, MUST NOT doppelt erscheinen.

#### Scenario: Basisübung ansehen
- **GIVEN** die Basisübung „Bankdrücken (Langhantel)“
- **WHEN** der Nutzer sie im Katalog öffnet
- **THEN** sieht er Equipment „Langhantel“, eine Anleitung und Brust als Hauptmuskel

#### Scenario: Bisherige Übung
- **GIVEN** ein Training mit der früheren Basisübung „Barbell Bench Press“
- **WHEN** der neue Katalog ausgeliefert ist
- **THEN** zeigt der Katalog dieselbe Übung als „Bankdrücken (Langhantel)“ und das Training behält seinen Namen

#### Scenario: Katalogkorrektur Butterfly
- **GIVEN** die Basisübung „Butterfly (Maschine)“ mit vorderer Schulter als Hilfsmuskel
- **WHEN** die Katalogversion `2026.11.1` ausgeliefert ist
- **THEN** hat sie nur Brust als Hauptmuskel und keine Hilfsmuskeln, und die App zeigt diesen Stand nach dem nächsten Laden des Katalogs

#### Scenario: Übung aus dem Dataset
- **GIVEN** die Katalogversion `2026.12.1`
- **WHEN** der Nutzer in der Übungsauswahl die Region Schultern öffnet
- **THEN** findet er dort „Seitheben sitzend (Kurzhantel)“ mit seitlicher Schulter als Hauptmuskel, Equipment „Kurzhantel“ und einer deutschen Anleitung

#### Scenario: Bestehende Übung im Dataset
- **GIVEN** das Dataset enthält „barbell bench press“
- **WHEN** die Katalogversion `2026.12.1` ausgeliefert ist
- **THEN** gibt es genau eine Übung „Bankdrücken (Langhantel)“ mit ihrer bisherigen ID
