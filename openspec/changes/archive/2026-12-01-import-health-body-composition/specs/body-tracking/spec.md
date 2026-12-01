## ADDED Requirements

### Requirement: Körperzusammensetzung aus Apple Health

Der Check-in SHALL Körperfett in Prozent und Magermasse in kg aus Apple Health speichern (HealthKit `bodyFatPercentage` und `leanBodyMass`), je Kalendertag und Messgröße die jüngste Probe, auf zwei Nachkommastellen gerundet. Unplausible Werte (Körperfett über 75 %, Magermasse über 1.000 kg, je höchstens 0) MUST verworfen werden. Eine manuelle Eingabe MUST NOT angeboten werden; andere Werte der Waage und BMI übernimmt Gainer nicht.

#### Scenario: Mehrere Messungen an einem Tag
- **GIVEN** um 7:02 Uhr 24,1 % und um 11:06 Uhr 23,0 % Körperfett
- **WHEN** der Abgleich läuft, auch mehrmals
- **THEN** speichert der Check-in 23,0 % und es entsteht keine weitere Änderung

#### Scenario: Werte bleiben beim Bearbeiten erhalten
- **GIVEN** ein Check-in mit Körperfett und Magermasse
- **WHEN** der Nutzer das Gewicht ändert oder Schritte, Ruhewerte oder ein Health-Gewicht übernommen werden
- **THEN** bleiben Körperfett und Magermasse unverändert

#### Scenario: Ältere App-Version korrigiert den Check-in
- **GIVEN** ein Check-in mit Körperfett und Magermasse auf dem Server
- **WHEN** eine App-Version ohne diese Felder das Gewicht korrigiert
- **THEN** behält der Server Körperfett und Magermasse

### Requirement: Automatischer Abgleich der Körperzusammensetzung

Die App MUST Körperfett und Magermasse ohne Nutzeraktion übernehmen: beim Laden des Kalenders und des Körper-Tabs sowie bei der Rückkehr in die App für die letzten 90 Tage einschließlich heute, nach dem Speichern eines Check-ins für dessen Tag. Werte MUST nur in vorhandene Check-ins gelangen. Ein Tag ohne Messung SHALL seinen Wert behalten.

#### Scenario: Messung bei geschlossener App
- **GIVEN** ein Check-in von heute und die Waage schreibt 23,0 % Körperfett und 62,79 kg Magermasse nach Apple Health, während Gainer geschlossen ist
- **WHEN** der Nutzer Gainer öffnet
- **THEN** zeigt der Check-in von heute 23 % Körperfett und 62,8 kg Magermasse und die Änderung wird synchronisiert

#### Scenario: Messung ohne Check-in
- **GIVEN** eine Messung von heute und noch kein Check-in
- **WHEN** der Nutzer den Check-in speichert
- **THEN** enthält der neue Check-in Körperfett und Magermasse der Messung

## MODIFIED Requirements

### Requirement: Gemeinsamer Health-Dialog im Check-in-Formular

Für das Check-in-Formular MUST das Öffnen oder der Wechsel des Check-in-Datums genau eine Systemanforderung für Gewicht, Körperfett, Magermasse, Schritte und Schlaf (lesen) sowie Gewicht und Schlaf (schreiben) auslösen. Das Lesen der Übersicht und der Abgleich der Körperzusammensetzung MUST keine Berechtigungsanforderung auslösen. Das Ergebnis DARF NICHT als Zusage eines Lesezugriffs gewertet werden.

#### Scenario: Ein Systemdialog im Check-in-Formular
- **GIVEN** Apple Health ist auf dem Gerät verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet oder im Formular das Datum wechselt
- **THEN** stellt die App genau eine Anforderung für Gewicht, Körperfett, Magermasse, Schritte und Schlaf (lesen) sowie Gewicht und Schlaf (schreiben)

#### Scenario: Bestehende Freigaben
- **GIVEN** der Nutzer hat Gewicht, Schritte und Schlaf schon freigegeben
- **WHEN** er nach dem Update ein Check-in-Formular öffnet
- **THEN** zeigt iOS einmal nur die neuen Typen Körperfett und Magermasse an und die bisherigen Freigaben bleiben

#### Scenario: Kein Berechtigungsdialog beim Lesen der Übersicht
- **GIVEN** der Nutzer hat noch kein Check-in-Formular geöffnet
- **WHEN** die Übersicht die Schritte für heute liest oder Körperfett und Magermasse abgleicht
- **THEN** erscheint kein Berechtigungsdialog

#### Scenario: Check-in-Formular ohne verfügbares Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet
- **THEN** fordert die App keine Berechtigung an und der Check-in bleibt manuell nutzbar

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern. Gewichtsimport und Workout-Export MUST jeweils eigene Anforderungen sein. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen. Fehlende Leseergebnisse DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen, außer für Schritte, Körperfett und Magermasse (siehe Szenarien).

#### Scenario: Health-Zugriff nicht erteilt
- **GIVEN** der Nutzer erlaubt keinen Health-Zugriff oder es werden keine Werte geliefert
- **WHEN** er Körpertracking und Training verwendet
- **THEN** funktionieren manuelle Check-ins und Workouts weiter und die App erklärt den fehlenden Datenstand ohne erfundene Werte

#### Scenario: Schritte beim Laden der Übersicht übernehmen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht lädt
- **THEN** speichert der Check-in 11.800 Schritte, die Änderung wird synchronisiert, und Gewicht und Schlaf bleiben unverändert

#### Scenario: Körperzusammensetzung beim Laden übernehmen
- **GIVEN** der Check-in von gestern hat kein Körperfett und Apple Health meldet für gestern 23,0 %
- **WHEN** die Übersicht oder der Körper-Tab lädt
- **THEN** speichert der Check-in 23,0 % Körperfett, die Änderung wird synchronisiert, und Gewicht, Schritte und Schlaf bleiben unverändert

#### Scenario: Gewichtsimport fordert Gewicht-Lesezugriff gesondert an
- **GIVEN** der Nutzer hat den Gewichtsimport für einen Zeitraum noch nicht gestartet
- **WHEN** er den Import ausdrücklich startet
- **THEN** fordert die App den Gewicht-Lesezugriff getrennt an, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert
