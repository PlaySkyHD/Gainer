## ADDED Requirements

### Requirement: Automatischer Abgleich von Körperfett und fettfreier Masse

Die App MUST Körperfett und fettfreie Masse aus Apple Health ohne Nutzeraktion in vorhandene Check-ins übernehmen: beim Laden von Kalender und Körper-Tab und bei der Rückkehr in die App für die letzten 90 Tage, nach dem Speichern eines Check-ins für dessen Tag. Je Tag gilt die jüngste Messung, auf zwei Stellen gerundet. Ein leeres Feld wird gefüllt; ein gespeicherter Wert SHALL nur ersetzt werden, wenn er selbst eine Health-Messung des Tages ist. Der Abgleich MUST NOT nach Berechtigungen fragen.

#### Scenario: Messung bei geschlossener App
- **GIVEN** ein Check-in von heute und die Waage schreibt 23,0 % Körperfett und 62,79 kg fettfreie Masse nach Apple Health, während Gainer geschlossen ist
- **WHEN** der Nutzer Gainer öffnet
- **THEN** zeigt der Check-in von heute beide Werte, ohne dass der Nutzer etwas tut

#### Scenario: Neuere Messung, Eingabe bleibt
- **GIVEN** ein Check-in mit eingegebenen 21 % Körperfett und fettfreier Masse 62,1 kg aus einer Messung um 7:02 Uhr
- **WHEN** die Waage um 11:06 Uhr 23,0 % und 62,79 kg schreibt und der Abgleich läuft, auch mehrmals
- **THEN** bleiben 21 % Körperfett, die fettfreie Masse wird 62,79 kg, und ein weiterer Abgleich ändert nichts

#### Scenario: Messung ohne Check-in
- **GIVEN** eine Messung von heute und noch kein Check-in
- **WHEN** der Nutzer den Check-in speichert
- **THEN** enthält der Check-in die Werte der Messung

## MODIFIED Requirements

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern; Gewichtsimport und Workout-Export MUST jeweils eigene Anforderungen sein. Ablehnung, Entzug oder fehlende Health-Daten MUST die Kernreise nutzbar lassen und DÜRFEN nicht als Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen. Ausnahmen: Schritte sowie Körperfett und fettfreie Masse (Vorbelegung, Schreiben und automatischer Abgleich im Check-in).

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
