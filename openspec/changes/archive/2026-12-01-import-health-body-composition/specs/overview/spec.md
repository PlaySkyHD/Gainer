## ADDED Requirements

### Requirement: Körperzusammensetzung in der Gewichtskarte

Die Gewichtskarte SHALL unter dem Gewichtsverlauf den letzten Körperfettwert und die letzte fettfreie Masse in der Kontoeinheit des Zeitraums zeigen, jeweils mit der Veränderung seit der ersten Messung im Zeitraum. Ein lokal gespeicherter Wert von heute MUST den Dashboard-Wert ersetzen. Ohne Messung im Zeitraum MUST die Zeile fehlen.

#### Scenario: Waagenwerte im Zeitraum
- **GIVEN** im Zeitraum zwei Messungen mit 23,8 % und 23,0 % Körperfett sowie 62,59 kg und 62,79 kg fettfreie Masse
- **WHEN** die Gewichtskarte erscheint
- **THEN** stehen dort „Körperfett 23 %“ mit „−0,8 %-Punkte“ und „Fettfreie Masse 62,8 kg“ mit „+0,2 kg“

#### Scenario: Keine Waage
- **GIVEN** im Zeitraum gibt es keine Messung der Körperzusammensetzung
- **WHEN** die Gewichtskarte erscheint
- **THEN** zeigt sie weder Körperfett noch fettfreie Masse

### Requirement: Körperzusammensetzung im Check-in des Tages

Der Check-in eines Tages im Kalender SHALL Körperfett und fettfreie Masse als eigene beschriftete Zeilen unter dem Gewicht zeigen; heute stehen sie wie das Gewicht in der Gewichtskarte, sobald diese erscheint. Bei großer Schrift MUST nichts überlaufen.

#### Scenario: Vergangener Tag mit Waage
- **GIVEN** der Check-in von gestern hat 23 % Körperfett und 62,79 kg fettfreie Masse
- **WHEN** der Nutzer gestern im Kalender wählt
- **THEN** zeigt der Check-in die Zeilen „Körperfett 23 %“ und „Fettfreie Masse 62,8 kg“
