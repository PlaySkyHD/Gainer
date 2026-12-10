## MODIFIED Requirements

### Requirement: Krafttrainings automatisch in Apple Health sichern

Mit dem Schalter „Trainings automatisch sichern“ (Mehr → Apple Health, je Installation, standardmäßig an) MUST die App eigene Krafttrainings nach Serverbestätigung ohne Nutzeraktion exportieren, beim Öffnen, bei Rückkehr und nach dem Sync noch nicht oder in älterer Version exportierte der letzten 35 Tage nachziehen und in Gainer gelöschte exportierte Trainings in Apple Health löschen. Ohne Schreibrecht oder bei ausgeschaltetem Schalter MUST nichts automatisch geschehen.

#### Scenario: Training nach Serverbestätigung sichern
- **GIVEN** der Schalter ist an und Gainer darf Workouts schreiben
- **WHEN** ein beendetes Krafttraining vom Server bestätigt ist
- **THEN** exportiert die App es ohne Nutzeraktion nach Apple Health und vermerkt die Server-Version im Ledger

#### Scenario: Geändertes Training ersetzen
- **GIVEN** ein exportiertes Krafttraining mit Server-Version 2 im Ledger
- **WHEN** es nach einer Änderung mit Server-Version 3 vorliegt
- **THEN** exportiert die App es mit Version 3 und HealthKit ersetzt den Eintrag; ein unverändertes Training mit Version 2 wird nicht erneut geschrieben

#### Scenario: Gelöschtes Training entfernen
- **GIVEN** ein exportiertes Krafttraining
- **WHEN** der Nutzer es in Gainer löscht
- **THEN** löscht die App nur Gainers eigenes Workout mit dessen Sync-Identifier aus Apple Health und setzt das Ledger auf `deleted`; ein Fehler bleibt als wiederholbar stehen
- **AND** die Löschung eines nie exportierten Trainings ruft Apple Health nicht auf

#### Scenario: Schreibrecht einmal nach dem Beenden anfragen
- **GIVEN** der Schalter ist an und die gemeinsame Health-Anfrage würde noch etwas fragen, etwa das noch unbestimmte Workout-Schreibrecht
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health
- **AND** erst nach dem Beenden eines Trainings oder einer Cardio-Einheit stellt sie genau einmal die gemeinsame Anfrage

#### Scenario: Puls-Schreibrecht trotz erlaubtem Workout fehlt
- **GIVEN** das Workout-Schreibrecht ist schon erlaubt, Puls, Distanz und Energie sind noch unbestimmt
- **WHEN** der Nutzer ein Training oder eine Cardio-Einheit beendet
- **THEN** stellt die App genau einmal die gemeinsame Anfrage, die auch die fehlenden Typen enthält, bevor sie sichert, damit Cardio nicht ohne Puls in Apple Health landet
- **AND** automatische Läufe sichern Cardio-Einheiten und Krafttrainings mit Pulsreihe erst nach dieser Antwort, auch eine schon vor dem Dialog gespeicherte; Krafttrainings ohne Pulsreihe sichern sie weiter
- **AND** bei verweigertem Workout fragt das Beenden nicht

#### Scenario: Schreibrecht verweigert
- **GIVEN** der Schalter ist an und der Workout-Schreibzugriff ist verweigert
- **WHEN** der Nutzer Mehr → Apple Health öffnet oder aus den iOS-Einstellungen zurückkehrt
- **THEN** liest die App den Zugriff ohne Dialog und erklärt unter dem Schalter, wie er sich in iOS unter Health → Datenzugriff & Geräte → Gainer erlauben lässt, statt eine Nachfrage anzukündigen

#### Scenario: Schalter aus
- **GIVEN** der Schalter ist aus
- **WHEN** ein Training beendet, geändert oder gelöscht wird
- **THEN** schreibt und löscht die App nichts in Apple Health und fragt nicht; der Export über „Mehr → Apple Health“ funktioniert weiter

#### Scenario: Exportfehler beim Beenden
- **GIVEN** Apple Health meldet beim automatischen Export einen Fehler
- **WHEN** der Nutzer ein Training beendet
- **THEN** ist das Training beendet und gespeichert, der Fehler steht wiederholbar im Ledger und der nächste Lauf versucht es erneut

## ADDED Requirements

### Requirement: Puls im Krafttraining nach Apple Health

Beim Sichern eines Krafttrainings mit Pulsreihe MUST die App die Werte als Pulsproben zum Workout schreiben, sofern Gainer Puls schreiben darf, außer im Zeitraum liegen schon Pulsproben der Gainer-Watch-App. Ein erneutes Sichern nach einer Änderung MUST die Proben der alten Version ersetzen, das Löschen des Trainings MUST Gainers Pulsproben dazu entfernen. Proben anderer Apps und Geräte MUST unberührt bleiben.

#### Scenario: Training mit Gurt sichern
- **GIVEN** ein beendetes Krafttraining mit Pulsreihe vom Gurt, Gainer darf Workouts und Puls schreiben
- **WHEN** die App es nach Apple Health sichert
- **THEN** stehen das Workout und je 5-s-Wert eine Pulsprobe in Apple Health, dem Workout zugeordnet

#### Scenario: Uhr hat schon Proben geschrieben
- **GIVEN** ein Krafttraining mit Pulsreihe der Apple Watch, und die Gainer-Watch-App hat im Zeitraum Pulsproben geschrieben
- **WHEN** die App es nach Apple Health sichert
- **THEN** schreibt sie nur das Workout ohne eigene Pulsproben

#### Scenario: Ganztägige Uhrmessung
- **GIVEN** ein Krafttraining mit Pulsreihe vom Gurt, im Zeitraum liegen nur Pulsproben der Uhr ohne Gainer-Sitzung
- **WHEN** die App es nach Apple Health sichert
- **THEN** schreibt sie die Pulsproben des Gurts

#### Scenario: Geänderte Pulsreihe ersetzen
- **GIVEN** ein exportiertes Krafttraining mit Pulsproben in Server-Version 2
- **WHEN** es mit Server-Version 3 erneut gesichert wird
- **THEN** stehen nur die Pulsproben von Version 3 in Apple Health

#### Scenario: Training mit Pulsproben löschen
- **GIVEN** ein exportiertes Krafttraining mit Gainers Pulsproben
- **WHEN** der Nutzer es in Gainer löscht
- **THEN** entfernt die App Workout und Gainers Pulsproben dazu aus Apple Health, Proben anderer Apps bleiben

#### Scenario: Puls-Schreibrecht verweigert
- **GIVEN** Gainer darf Workouts, aber keinen Puls schreiben
- **WHEN** die App ein Krafttraining mit Pulsreihe sichert
- **THEN** schreibt sie das Workout ohne Pulsproben
