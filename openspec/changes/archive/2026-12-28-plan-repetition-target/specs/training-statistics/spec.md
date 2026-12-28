## ADDED Requirements

### Requirement: Wiederholungsziel in der Empfehlung

Die doppelte Progression MUST das Wiederholungsziel des maßgeblichen Plans als Bereich nehmen: des gewählten Plans mit der Übung, sonst des einzigen aktiven mit ihr; ohne Ziel gilt der Bereich aus der letzten Einheit. Enthält ein weiterer aktiver Plan die Übung, MUST sie samt „Halten“ von der letzten Einheit aus dem maßgeblichen Plan ausgehen. Status, Ermüdung, Deload und Gewichtsstufe SHALL über alle Einheiten rechnen.

#### Scenario: Oberes Ende des Ziels erreicht
- **GIVEN** Ziel 8–10, Gewichtsstufe 2,5 kg und zuletzt 3 × 10 mit 80 kg
- **WHEN** die Analyse rechnet
- **THEN** empfiehlt sie 82,5 kg mit 8 Wdh.

#### Scenario: Im Ziel und darunter
- **GIVEN** Ziel 8–10 und zuletzt 80 kg
- **WHEN** die Analyse mit 10, 9, 8 und mit 10, 9, 7 Wdh. rechnet
- **THEN** empfiehlt sie 80 kg mit 9 Wdh. beziehungsweise „Gewicht halten“ mit 80 kg und 8 Wdh.

#### Scenario: Zwei Pläne
- **GIVEN** Bankdrücken in Plan A mit Ziel 4–6 und in Plan B mit 10–12, zuletzt trainiert aus A
- **WHEN** die Analyse für Plan B rechnet
- **THEN** geht sie von der letzten Einheit aus B und dem Bereich 10–12 aus; ohne gewählten Plan rechnet sie ohne Ziel

### Requirement: Ziel ohne Einheit aus dem Plan

Fehlt die Einheit aus dem maßgeblichen Plan, MUST die Analyse die Empfehlung ohne Ziel liefern und das kennzeichnen. Laufendes Training, Zusammenfassung und „Heute wichtig“ MUST dann keinen Vorschlag aus doppelter Progression oder „Halten“ zeigen; Deload und Reizwechsel aus Stagnation bleiben sichtbar.

#### Scenario: Erstes Training aus Plan B
- **GIVEN** Bankdrücken in den Plänen A und B mit Ziel und nur Einheiten aus A
- **WHEN** der Nutzer das erste Training aus B startet
- **THEN** zeigt es die Vorwerte ohne Vorschlag

## MODIFIED Requirements

### Requirement: Version der Trainingsanalyse

Das Ergebnis der Trainingsanalyse SHALL in App, Server und MCP die Algorithmusversion `training-analysis-v5` tragen. v5 brachte das Wiederholungsziel aus dem Plan, v4 die Erholungsbremse und Schlaf aus Apple Health, v3 die Ausrichtung am aktiven Körperziel; v2 brachte die Abrundung des Deloads auf die Gewichtsstufe und die Schlafbremse, das frühere, unversionierte Verhalten gilt als v1.

#### Scenario: Version in der Analyse
- **GIVEN** ein Konto mit beliebigen Trainings
- **WHEN** App oder Server die Trainingsanalyse rechnen
- **THEN** trägt das Ergebnis die Version `training-analysis-v5`
