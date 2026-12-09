## MODIFIED Requirements

### Requirement: Expliziter idempotenter Workout-Export

Die App MUST nur eigene abgeschlossene Workouts nach Apple Health exportieren, nach Bestätigung oder per automatischem Sichern. Sie MUST Beginn, Ende und Trainingsart korrekt abbilden, unbekannte Energie-/Pulswerte weglassen und Wiederholungen über eine stabile Zuordnung ohne Duplikate behandeln. Health-Ausfall DARF Speichern oder Sync nicht zurückrollen; Abmelden DARF exportierte Einträge nicht pauschal löschen.

#### Scenario: Export verliert lokale Bestätigung
- **GIVEN** ein Workout wurde nach Health geschrieben, aber die App endet vor lokaler Bestätigung
- **WHEN** derselbe Export erneut angefordert wird
- **THEN** erkennt die App den bereits zugeordneten Export und erstellt kein zweites Workout

#### Scenario: Health-Schreibzugriff fehlt
- **GIVEN** ein abgeschlossenes Gainer-Workout ohne Health-Schreibzugriff
- **WHEN** der Nutzer exportieren möchte
- **THEN** zeigt die App einen fehlgeschlagenen oder nicht erlaubten Export mit Wiederholungsmöglichkeit und behält Workout, Historie und Sync unverändert

## ADDED Requirements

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
- **GIVEN** der Schalter ist an und der Workout-Schreibzugriff ist noch nicht bestimmt
- **WHEN** die App startet oder zurückkehrt
- **THEN** fragt sie nicht nach Apple Health
- **AND** erst nach dem Beenden eines Trainings oder einer Cardio-Einheit fragt sie genau einmal in einem Systemdialog

#### Scenario: Puls-Schreibrecht trotz erlaubtem Workout fehlt
- **GIVEN** das Workout-Schreibrecht ist schon über den Krafttraining-Export erlaubt, Puls, Distanz und Energie sind noch unbestimmt
- **WHEN** der Nutzer ein Training oder eine Cardio-Einheit beendet
- **THEN** fragt die App genau einmal im Systemdialog nach den fehlenden Typen, bevor sie sichert, damit Cardio nicht ohne Puls in Apple Health landet
- **AND** automatische Läufe sichern Cardio-Einheiten erst nach dieser Antwort, auch eine schon vor dem Dialog gespeicherte; Krafttrainings sichern sie weiter
- **AND** bei verweigertem Workout fragt sie nicht nach den Proben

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
