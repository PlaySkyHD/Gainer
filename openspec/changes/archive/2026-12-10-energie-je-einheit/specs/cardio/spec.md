## ADDED Requirements

### Requirement: Energie einer Cardio-Einheit

Eine Cardio-Einheit MUST ihre Energie nach dem Vorrang aus „Energie je Einheit“ tragen: `power` nur beim Rad-Ergometer mit Ø-Leistung 50–200 W, `heartRate` mit Puls in mindestens 80 % der aktiven Zeit, `speed` bei Gehen 50–100 m/min oder Laufen ab 134 m/min, sonst `met` mit der moderaten MET der Sportart. Pausierte Intervalle MUST NOT zählen. Aus Apple Health übernommene Energie MUST `imported` sein.

#### Scenario: Rad mit Leistung
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg, 30 Minuten Rad-Ergometer mit Ø 150 W, mit oder ohne Gurt
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 295 kcal mit Methode `power`

#### Scenario: Rad über dem Gültigkeitsbereich mit Gurt
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer mit Ø 250 W und Puls 140 in jedem 5-s-Wert
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 366 kcal mit Methode `heartRate`

#### Scenario: Pulsabdeckung an der Grenze
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer ohne Leistung, 288 von 360 Werten mit Puls 140
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 366 kcal mit Methode `heartRate`; mit 287 Werten wären es 235 kcal mit Methode `met`

#### Scenario: Pause zählt nicht
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer mit Puls 140 und eine Pause von 10 bis 15 Minuten
- **WHEN** die Einheit gespeichert wird
- **THEN** zählen nur 25 aktive Minuten, und die Energie ist 305 kcal mit Methode `heartRate`

#### Scenario: Laufband mit Distanz
- **GIVEN** dieselbe Person, 30 Minuten Laufen mit 5 km ohne Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 405 kcal mit Methode `speed`

#### Scenario: Rudern ohne Werte
- **GIVEN** dieselbe Person, 30 Minuten Rudergerät ohne Leistung, Puls und Distanz
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 255 kcal mit Methode `met`

#### Scenario: Aus Apple Health übernommen
- **GIVEN** ein Workout der Apple Watch in Apple Health mit 412 kcal
- **WHEN** die App es als Cardio-Einheit übernimmt
- **THEN** hat die Einheit 412 kcal mit Methode `imported`

### Requirement: Energie von Hand im Cardio-Detail

Eine Eingabe der Energie im Cardio-Detail MUST die Methode `manual` setzen; Leeren des Felds MUST die Schätzung wiederherstellen. Ändern von Distanz oder Ø-Leistung MUST eine Schätzung neu rechnen, während `manual`, `watch` und `imported` unverändert bleiben. Ein unverändertes Energiefeld MUST beim Speichern anderer Werte keine Eingabe von Hand sein.

#### Scenario: Energie von Hand und Leeren
- **GIVEN** eine gespeicherte Einheit mit geschätzter Energie
- **WHEN** der Nutzer im Detail 300 kcal einträgt und später das Feld leert
- **THEN** gilt zuerst 300 kcal mit Methode `manual`, danach wieder die Schätzung

#### Scenario: Distanz nachtragen
- **GIVEN** eine Laufeinheit über 30 Minuten ohne Puls mit Methode `met` und unverändertem Energiefeld
- **WHEN** der Nutzer 5 km einträgt
- **THEN** rechnet die App die Energie mit Methode `speed` neu

#### Scenario: Von Hand bleibt
- **GIVEN** eine Einheit mit 300 kcal Methode `manual`
- **WHEN** der Nutzer die Distanz ändert
- **THEN** bleiben 300 kcal mit Methode `manual`

### Requirement: Energie in der Live-Ansicht

Läuft eine Cardio-Einheit mit Pulsquelle und ist eine Pulsschätzung möglich, MUST die Live-Ansicht unter Dauer, Ø-Puls und Max-Puls die Kachel „Energie ≈ N kcal“ mit der Fußnote „Energie aus Puls geschätzt.“ zeigen. Ohne Pulsquelle oder ohne mögliche Schätzung MUST die Kachel fehlen; in der Pause MUST der Wert stehen bleiben.

#### Scenario: Live mit Gurt
- **GIVEN** eine laufende Rad-Einheit mit Gurt seit 12 Minuten, Puls 140, ein Mann, 35 Jahre, 180 cm, 80 kg
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie „Energie ≈ 147 kcal“ und „Energie aus Puls geschätzt.“, und VoiceOver liest „Energie etwa 147 Kilokalorien, aus Puls geschätzt“

#### Scenario: Live ohne Pulsquelle
- **GIVEN** eine laufende Einheit ohne Pulsquelle
- **WHEN** die Live-Ansicht erscheint
- **THEN** gibt es keine Energie-Kachel

#### Scenario: Pause hält den Wert
- **GIVEN** eine laufende Einheit mit Gurt und der Kachel „Energie ≈ 147 kcal“
- **WHEN** der Nutzer pausiert
- **THEN** bleibt der Wert stehen, bis er fortsetzt

### Requirement: Herkunft der Energie im Cardio-Detail

Das Cardio-Detail MUST die Energie mit „≈“ bei Schätzungen und darunter ihre Herkunft zeigen: „Apple Watch“, „aus Leistung geschätzt“, „aus Puls geschätzt“, „aus Tempo geschätzt“, „aus Dauer und Gewicht geschätzt“, „aus Apple Health“ oder „von Hand“. Ohne Energie und ohne Körpergewicht am Tag MUST dort „Gewicht fehlt für die Schätzung“ stehen.

#### Scenario: Herkunft im Detail
- **GIVEN** eine gespeicherte Einheit mit 295 kcal Methode `power`
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt die Zeile „Energie ≈ 295 kcal“ mit „aus Leistung geschätzt“

#### Scenario: Gewicht fehlt im Detail
- **GIVEN** eine gespeicherte Einheit ohne Energie und ohne Check-in-Gewicht
- **WHEN** der Nutzer das Detail öffnet
- **THEN** steht bei Energie „Gewicht fehlt für die Schätzung“

### Requirement: Energie- und Distanzproben ohne Uhrabdeckung

Beim Sichern einer Cardio-Einheit MUST das Workout die Energie als Gesamtenergie tragen. Eine eigene Energie- oder Distanzprobe über Start bis Ende MUST die App nur schreiben, wenn die Methode nicht `watch` ist und im Zeitraum keine Proben dieses Typs von einer Apple Watch liegen, auch nicht aus der ganztägigen Messung. Eine Änderung von Energie oder Methode MUST das Workout ersetzen.

#### Scenario: Ohne Uhr
- **GIVEN** eine Rad-Einheit mit 366 kcal Methode `heartRate` und keine Uhrproben im Zeitraum
- **WHEN** die App sie sichert
- **THEN** trägt das Workout 366 kcal, und eine Energieprobe über die Einheit steht in Apple Health

#### Scenario: Getragene Uhr
- **GIVEN** eine Laufeinheit mit 5 km und geschätzter Energie, im Zeitraum liegen Energie- und Distanzproben einer Apple Watch
- **WHEN** die App sie sichert
- **THEN** trägt das Workout Energie und Distanz, aber die App schreibt keine eigene Energie- oder Distanzprobe

#### Scenario: Methode ändert sich
- **GIVEN** eine exportierte Einheit mit Methode `met`
- **WHEN** der Nutzer eine Energie von Hand einträgt
- **THEN** exportiert die App sie mit höherer Version neu und ersetzt das Workout
