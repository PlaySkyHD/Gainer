## ADDED Requirements

### Requirement: Energie je Einheit

Jede gespeicherte oder geänderte Einheit (Krafttraining und Cardio) MUST `energyKcal` (aktive Energie über dem Grundumsatz in aktiver Zeit, 0–20 000), `energyMethod` und bei Schätzungen `energyAlgorithm` `unit-energy-v1` tragen. Die erste verfügbare Methode MUST gelten: `manual`, `watch`, `imported`, `power`, `heartRate`, `speed`, `met`. App und Server MUST gleich schätzen (Fixture `unit-energy.json`), netto wie „Netto-Energie des Sports“, gerundet auf ganze kcal.

#### Scenario: Krafttraining ohne Uhr
- **GIVEN** ein Mann, 35 Jahre, 180 cm, Check-in 80 kg, und ein Krafttraining über 58 Minuten mit Gurt
- **WHEN** die App das Training beendet
- **THEN** speichert sie 200 kcal mit Methode `met` (3,5 MET) und Algorithmus `unit-energy-v1`

#### Scenario: Profil unvollständig
- **GIVEN** Check-in 80 kg, aber kein Geburtsdatum
- **WHEN** ein Krafttraining über 58 Minuten gespeichert wird
- **THEN** gilt als Grundumsatz 1 kcal je kg und Stunde, und die Energie ist 193 kcal mit Methode `met`

#### Scenario: Gewicht fehlt
- **GIVEN** kein Check-in mit Gewicht am oder vor dem Tag der Einheit
- **WHEN** eine Einheit gespeichert wird
- **THEN** bleiben `energyKcal` und `energyMethod` leer

#### Scenario: Änderung rechnet die Schätzung neu
- **GIVEN** ein beendetes Krafttraining mit Methode `met`
- **WHEN** der Nutzer den Start um 10 Minuten verschiebt
- **THEN** rechnet die App die Energie mit der neuen Dauer neu; eine Energie mit Methode `watch` bliebe unverändert

#### Scenario: Grenzwerte und Rückfälle
- **GIVEN** die Fixture mit jeder Methode, 50/200 W, 50/100/134 m/min, genau 80 % Pulsabdeckung, Netto 0, Pausen und fehlenden Profilangaben
- **WHEN** App und Server sie rechnen
- **THEN** liefern beide für jeden Fall dieselbe Energie und Methode

### Requirement: Energie in der Krafttraining-Zusammenfassung

Die Zusammenfassung eines beendeten Krafttrainings MUST die Energie in der Unterzeile nach der Dauer als „≈ N kcal aktiv“ zeigen, bei Methode `watch` ohne „≈“. Bei Methode `met` MUST unter der Kennzahlenreihe die Erklärung „Aktive Energie geschätzt aus Trainingsdauer und Körpergewicht. Mit Apple Watch wird sie gemessen.“ stehen. Ohne Energie und ohne Körpergewicht am Tag MUST dort „Gewicht fehlt für die Schätzung“ stehen. Die Kennzahlenreihe MUST dreispaltig bleiben.

#### Scenario: Geschätzte Energie
- **GIVEN** ein beendetes Krafttraining über 58 Minuten mit 200 kcal Methode `met`
- **WHEN** der Nutzer die Zusammenfassung öffnet
- **THEN** zeigt die Unterzeile „· 58 min · ≈ 200 kcal aktiv“, darunter steht die Erklärung, und VoiceOver liest „etwa 200 Kilokalorien aktiv, geschätzt aus Trainingsdauer und Körpergewicht“

#### Scenario: Ohne Gewicht
- **GIVEN** ein beendetes Krafttraining ohne Energie und ohne Check-in-Gewicht
- **WHEN** der Nutzer die Zusammenfassung öffnet
- **THEN** fehlt die Energie in der Unterzeile, und unter der Kennzahlenreihe steht „Gewicht fehlt für die Schätzung“

#### Scenario: Große Schrift
- **GIVEN** Textgröße 1,0, 1,3 oder 2,0
- **WHEN** die Zusammenfassung mit Energie und Erklärung erscheint
- **THEN** bricht der Text um und nichts läuft über
