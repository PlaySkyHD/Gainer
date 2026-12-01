## ADDED Requirements

### Requirement: Sportarten im Zonentrainer

Eine Cardio-Einheit SHALL genau eine Sportart haben. Erlaubt MUST genau diese Wire-Namen sein:

| Wire | Label | Leistung | Indoor |
|---|---|---|---|
| `IndoorCycling` | Rad-Ergometer | ja | ja |
| `Running` | Laufen | nein | nein |
| `Walking` | Gehen | nein | nein |
| `Rowing` | Rudergerät | ja | ja |
| `Elliptical` | Crosstrainer | nein | ja |
| `SkiErgometer` | Ski-Ergometer | ja | ja |
| `StairStepper` | Stepper | nein | ja |

Gespeicherte Rad-Ergometer-Einheiten MUST unverändert bleiben.

#### Scenario: Unbekannte Sportart
- **GIVEN** eine Einheit mit Sportart `Swimming`
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Bestehende Einheiten nach der Migration
- **GIVEN** eine gespeicherte Rad-Ergometer-Einheit mit 165 W
- **WHEN** die Migration `AddCardioActivityTypes` läuft
- **THEN** bleibt die Einheit mit Sportart `IndoorCycling`, 165 W und Version unverändert

### Requirement: Leistung je Sportart

Distanz und Energie MUST für alle Sportarten optional sein. Eine Ø-Leistung MUST der Server bei Sportarten ohne Leistung mit `validation_failed` ablehnen und bei Sportarten mit Leistung annehmen.

#### Scenario: Laufen mit Leistung
- **GIVEN** eine Einheit mit Sportart `Running` und Ø-Leistung 200 W
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Rudern mit Leistung
- **GIVEN** eine Einheit mit Sportart `Rowing` und Ø-Leistung 180 W
- **WHEN** die App sie sendet
- **THEN** speichert der Server sie mit 180 W

## MODIFIED Requirements

### Requirement: Cardio-Einheit starten und beenden

Der Nutzer SHALL im Trainings-Tab eine Cardio-Einheit starten können, unabhängig von Trainingsplänen und einem aktiven Krafttraining. Das Start-Sheet MUST eine Zeile „Gerät“ mit allen Sportarten zeigen, vorbelegt mit der zuletzt genutzten Sportart (lokal gespeichert, Standard Rad-Ergometer). Vorlagen MUST geräteunabhängig bleiben. Es MUST höchstens eine laufende Cardio-Einheit geben. Beim Beenden MUST die Einheit mit Sportart, Start, Ende, Zielbereich, Pulsreihe und RR-Intervallen gespeichert werden.

#### Scenario: Einheit nach dem Krafttraining
- **GIVEN** ein aktives Krafttraining „Push“
- **WHEN** der Nutzer „Cardio starten“ wählt und mit Zielbereich 125–140 bpm startet
- **THEN** läuft die Cardio-Einheit, das Krafttraining bleibt aktiv

#### Scenario: Gerät wählen
- **GIVEN** zuletzt wurde „Rad-Ergometer“ genutzt
- **WHEN** der Nutzer im Start-Sheet unter „Gerät“ „Laufen“ wählt und „Zone 2 – 30 min“ startet
- **THEN** läuft eine Laufeinheit mit der Vorlage, und das nächste Start-Sheet ist mit „Laufen“ vorbelegt

#### Scenario: Zweite Einheit
- **GIVEN** eine laufende Cardio-Einheit
- **WHEN** der Nutzer erneut „Cardio starten“ wählt
- **THEN** öffnet die App die laufende Einheit statt eine zweite zu starten

#### Scenario: Sehr kurze Einheit
- **GIVEN** eine Einheit, die seit 40 s läuft
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt die App, ob die Einheit verworfen oder gespeichert werden soll

### Requirement: Tagebuch und Detail

Cardio-Einheiten SHALL im Trainings-Tagebuch und im Kalender im passenden Monat erscheinen, erkennbar an Label und Symbol ihrer Sportart und mit Dauer, Ø-Puls und Anteil im Zielbereich. Die Detailansicht MUST Label und Symbol der Sportart, die Pulskurve mit Zielband, die Kennzahlen und die manuell änderbaren Werte (Distanz, kcal, Notiz und bei Arten mit Leistung die Ø-Leistung) zeigen. Bei Arten ohne Leistung DARF die App keine Ø-Leistung anbieten. Löschen MUST bestätigt werden.

#### Scenario: Eintrag im Tagebuch
- **GIVEN** eine beendete Einheit vom 18.10. mit 30 min, Ø 132 bpm und 78 % im Zielbereich
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** steht im Oktober „Rad-Ergometer · 30 min“ mit „Ø 132 bpm · 78 % in Zone“

#### Scenario: Werte nachtragen
- **GIVEN** eine gespeicherte Einheit
- **WHEN** der Nutzer 14,2 km und 165 W einträgt
- **THEN** zeigt die Detailansicht „Distanz 14,2 km“ und „Ø-Leistung 165 W“ und die Änderung wird synchronisiert

#### Scenario: Laufen ohne Leistung
- **GIVEN** eine gespeicherte Laufeinheit
- **WHEN** der Nutzer die Werte bearbeitet
- **THEN** bietet die App Distanz und kcal an, aber kein Feld „Ø-Leistung“

### Requirement: Live Activity während Cardio

Während einer laufenden Cardio-Einheit SHALL die App eine Live Activity mit Label der Sportart, Puls, Zonenstatus, Zielbereich und Dauer zeigen, sofern Live Activities erlaubt sind. Sie MUST bei gesperrtem Display aktualisiert werden und mit dem Beenden der Einheit enden.

#### Scenario: Gesperrtes Display
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140 und gesperrtem iPhone
- **WHEN** der Puls von 130 auf 145 steigt
- **THEN** zeigt die Live Activity 145 bpm und „Zu hoch“ in Warnfarbe

#### Scenario: Sportart in der Live Activity
- **GIVEN** eine laufende Einheit auf dem Rudergerät
- **WHEN** die Live Activity erscheint
- **THEN** steht dort „Rudergerät“

#### Scenario: Live Activities aus
- **GIVEN** Live Activities sind in den iOS-Einstellungen aus
- **WHEN** der Nutzer eine Einheit startet
- **THEN** läuft die Einheit mit Alarm normal, ohne Live Activity und ohne Fehlermeldung

#### Scenario: Beenden
- **GIVEN** eine laufende Einheit mit Live Activity
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** verschwindet die Live Activity

### Requirement: Export nach Apple Health

Der Nutzer SHALL eine beendete Cardio-Einheit nach Apple Health sichern können: als Workout ihrer Sportart (Rad-Ergometer als Radfahren, Laufen, Gehen, Rudergerät als Rudern, Crosstrainer, Ski-Ergometer als Skilanglauf, Stepper als Treppensteigen) mit Pulsproben und, falls vorhanden, Distanz und kcal. Indoor-Arten MUST als Indoor-Workout markiert sein, Laufen und Gehen nicht. Ein erneuter Export derselben Version MUST ohne Dublette mit „bereits vorhanden“ enden. Ohne Schreibrecht MUST die App den Grund zeigen.

#### Scenario: Erster Export
- **GIVEN** eine beendete Rad-Ergometer-Einheit mit 360 Pulswerten
- **WHEN** der Nutzer „In Apple Health sichern“ tippt und erlaubt
- **THEN** enthält Apple Health ein Indoor-Radtraining mit Pulsproben und die Detailansicht zeigt „In Apple Health gesichert“

#### Scenario: Laufeinheit exportieren
- **GIVEN** eine beendete Laufeinheit mit 5,2 km
- **WHEN** der Nutzer sie nach Apple Health sichert
- **THEN** enthält Apple Health ein Lauftraining ohne Indoor-Markierung mit 5,2 km und Pulsproben

#### Scenario: Doppelt tippen
- **GIVEN** eine bereits exportierte Einheit
- **WHEN** der Export erneut läuft
- **THEN** entsteht kein zweites Workout

### Requirement: Aerobe Form

Die App SHALL im Cardio-Bereich der Statistik einen Filter nach Sportart zeigen, sobald Einheiten mehr als einer Sportart vorliegen; Standard ist die zuletzt genutzte Sportart, sonst die der neuesten Einheit. Der Filter MUST für Wochen, Aerobe Form und Erholung gelten. Für Sportarten mit Leistung SHALL die App für Einheiten mit Ø-Leistung und Ø-Puls den Effizienzfaktor (Leistung ÷ Puls) als Verlauf zeigen und für die häufigste Leistungsstufe ab 3 Einheiten den ersten und letzten Ø-Puls vergleichen. Bei Sportarten ohne Leistung MUST die Karte „Aerobe Form“ fehlen.

#### Scenario: Gleiche Leistung, niedrigerer Puls
- **GIVEN** vier Einheiten mit 148, 152, 150 und 151 W und Ø-Puls 138, 136, 133, 131
- **WHEN** die Statistik berechnet wird
- **THEN** steht dort „bei 150 W: 138 → 131 bpm“

#### Scenario: Ohne Leistung
- **GIVEN** keine Einheit mit Ø-Leistung
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** erscheint der Hinweis, die Ø-Leistung einzutragen, und kein Diagramm

#### Scenario: Filter auf Laufen
- **GIVEN** Rad-Ergometer- und Laufeinheiten, zuletzt wurde „Laufen“ genutzt
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** ist „Laufen“ gewählt, die Wochen zählen nur Laufeinheiten und „Aerobe Form“ fehlt

### Requirement: Cardio nach dem Krafttraining anbieten

Nach dem Beenden eines aktiven Krafttrainings SHALL die Zusammenfassung „Cardio anhängen“ anbieten, sofern die Einstellung an ist und keine Cardio-Einheit läuft. Ein Tipp auf „Starten“ MUST mit dem gemerkten Gurt, der zuletzt genutzten Sportart und der zuletzt genutzten Vorlage bzw. dem letzten Zielbereich starten.

#### Scenario: Push beendet
- **GIVEN** das Krafttraining „Push“ läuft, zuletzt wurde „Zone 2 – 30 min“ auf dem Rudergerät genutzt
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** läuft eine Einheit auf dem Rudergerät mit „Zone 2 – 30 min“ und die Live-Ansicht ist offen

#### Scenario: Ausgeschaltet
- **GIVEN** „Cardio nach Krafttraining anbieten“ ist aus
- **WHEN** der Nutzer ein Krafttraining beendet
- **THEN** zeigt die Zusammenfassung keine Cardio-Karte
