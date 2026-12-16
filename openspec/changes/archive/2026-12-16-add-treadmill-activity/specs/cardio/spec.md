## MODIFIED Requirements

### Requirement: Liste der Sportarten

Erlaubt MUST genau diese Wire-Namen sein:

| Wire | Label | Leistung | Indoor |
|---|---|---|---|
| `IndoorCycling`, `Rowing`, `SkiErgometer` | Rad-Ergometer, Rudergerät, Ski-Ergometer | ja | ja |
| `Running`, `Walking`, `Hiking`, `OutdoorCycling` | Laufen, Gehen, Wandern, Rad draußen | nein | nein |
| `Elliptical`, `StairStepper`, `Treadmill` | Crosstrainer, Stepper, Laufband | nein | ja |

#### Scenario: Wanderung speichern
- **GIVEN** eine beendete Einheit mit Sportart `Hiking` ohne Leistung
- **WHEN** die App sie sendet
- **THEN** speichert der Server sie, und Tagebuch und Detail zeigen „Wandern“

#### Scenario: Rad draußen ohne Leistung
- **GIVEN** eine Einheit mit Sportart `OutdoorCycling` und Ø-Leistung 180 W
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Laufband speichern
- **GIVEN** das Start-Sheet mit Gerät „Laufband“
- **WHEN** der Nutzer es ansieht, startet und die Einheit beendet
- **THEN** fehlt die Zeile „Strecke aufzeichnen“, die Einheit läuft ohne Standort, und der Server speichert sie mit Sportart `Treadmill`
- **AND** die Schalterwahl für „Laufen“ bleibt unverändert

## ADDED Requirements

### Requirement: Steigung auf dem Laufband

Eine Einheit `Treadmill` SHALL eine optionale Ø-Steigung `inclinePercent` von 0 bis 30 % mit höchstens einer Nachkommastelle tragen; bei anderen Sportarten oder außerhalb der Grenzen MUST der Server mit `validation_failed` ablehnen. Das Sheet „Werte“ einer Laufband-Einheit MUST nach „Distanz“ die Zeile „Ø-Steigung“ in % zeigen, leer heißt keine Angabe. Das Detail MUST „Ø-Steigung 2,0 %“ zeigen. Live-Ansicht und Uhr erfassen keine Steigung.

#### Scenario: Steigung eintragen
- **GIVEN** eine Laufband-Einheit ohne Steigung
- **WHEN** der Nutzer im Sheet „Werte“ bei „Ø-Steigung“ 2 einträgt und sichert
- **THEN** speichert der Server 2,0 %, und das Detail zeigt „Ø-Steigung 2,0 %“

#### Scenario: Steigung außerhalb der Grenzen oder beim Laufen
- **GIVEN** eine Laufband-Einheit mit 31 % oder eine Laufeinheit mit 2 %
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab, und die App zeigt den Fehler am Feld

### Requirement: Energie auf dem Laufband

`speed` MUST auch für `Treadmill` gelten, mit G = `inclinePercent` / 100 (ohne Angabe 0): Gehen 50–100 m/min VO2 = 0,1·v + 1,8·v·G + 3,5, Laufen ab 134 m/min VO2 = 0,2·v + 0,9·v·G + 3,5, sonst keine `speed`-Schätzung (ACSM 2021). `Running` und `Walking` rechnen mit G = 0. Die moderate MET des Laufbands ist 4,8. App und Server MUST gleich rechnen (`contracts/fixtures/unit-energy.json`).

#### Scenario: Laufband mit Steigung
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg, 30 Minuten Laufband mit 5 km und 2 % ohne Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 441 kcal mit Methode `speed`; ohne Steigung 405 kcal

#### Scenario: Steiler Gang
- **GIVEN** dieselbe Person, 30 Minuten Laufband mit 2,5 km und 10 %
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 285 kcal mit Methode `speed`

#### Scenario: Laufband ohne Werte
- **GIVEN** dieselbe Person, 30 Minuten Laufband ohne Distanz und Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 155 kcal mit Methode `met`

### Requirement: Laufband in Apple Health

Der Export MUST eine Einheit `Treadmill` als Lauf (`.running`) mit `HKMetadataKeyIndoorWorkout` true, Distanzprobe `distanceWalkingRunning` und ohne Route sichern; die Uhr startet sie als `.running` indoor. Beim Import MUST ein neues Lauf- oder Geh-Workout mit Indoor-Kennzeichen `Treadmill` werden. Bereits importierte Einheiten MUST unverändert bleiben; Wandern bleibt `Hiking`.

#### Scenario: Indoor-Lauf importieren
- **GIVEN** in Apple Health ein neues Lauf-Workout und ein neues Geh-Workout mit Indoor-Kennzeichen
- **WHEN** die App importiert
- **THEN** entstehen zwei Einheiten `Treadmill`

#### Scenario: Bereits importierter Indoor-Lauf
- **GIVEN** ein Indoor-Lauf, den Gainer schon als `Running` importiert hat
- **WHEN** die App erneut importiert
- **THEN** bleibt die Einheit `Running`
