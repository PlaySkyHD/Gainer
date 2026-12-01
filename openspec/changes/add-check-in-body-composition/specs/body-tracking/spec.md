## MODIFIED Requirements

### Requirement: Täglichen Check-in erfassen

Das System SHALL je Check-in einen lokalen Kalendertag, ein positives endliches Körpergewicht und Erstellungszeitpunkt speichern. Es SHALL optional eine nicht negative ganze Schrittzahl, eine Schlafdauer zwischen 0 und 24 Stunden sowie Ruhepuls, HRV, Körperfett in Prozent (2 bis 70) und fettfreie Masse in kg (größer 0 und kleiner als das Gewicht desselben Check-ins) akzeptieren. Beide Körperzusammensetzungs-Felder SHALL mit zwei Nachkommastellen gespeichert werden; die fettfreie Masse SHALL wie das Gewicht in kg gespeichert und in der Kontoeinheit angezeigt werden. Kalorien und Makros früherer Check-ins SHALL der Server weiter annehmen; die App erfasst sie dort nicht mehr.

#### Scenario: Check-in nur mit Pflichtwerten

- **GIVEN** ein authentifizierter Nutzer hat für den gewählten Kalendertag noch keinen Check-in
- **WHEN** er ein gültiges Körpergewicht übermittelt
- **THEN** wird ein Check-in für diesen Nutzer und Kalendertag mit einem Erstellungszeitpunkt gespeichert

#### Scenario: Check-in mit optionalen Tageswerten

- **GIVEN** ein Nutzer übermittelt neben dem Gewicht gültige Schritt- und Schlafwerte
- **WHEN** der Check-in gespeichert wird
- **THEN** werden genau die übermittelten optionalen Werte gemeinsam mit Gewicht, Kalendertag und Zeitstempel gespeichert

#### Scenario: Ungültige Check-in-Werte

- **GIVEN** das Gewicht fehlt oder ein numerischer Wert ist nicht endlich, negativ oder außerhalb seiner definierten Grenze
- **WHEN** der Check-in gespeichert werden soll
- **THEN** wird die gesamte Änderung mit feldbezogenen Fehlern abgelehnt und kein Teilwert gespeichert

#### Scenario: Check-in mit Körperzusammensetzung

- **GIVEN** ein Nutzer übermittelt 80 kg Gewicht, 15 % Körperfett und 68 kg fettfreie Masse
- **WHEN** der Check-in gespeichert wird
- **THEN** werden beide Werte mit zwei Nachkommastellen gespeichert und synchronisiert; ein Check-in mit nur einem oder keinem der beiden Werte ist ebenfalls gültig

#### Scenario: Ungültige Körperzusammensetzung

- **GIVEN** das Gewicht ist 80 kg
- **WHEN** Körperfett 1,9 oder 70,1 oder eine fettfreie Masse von 80 kg oder mehr übermittelt wird
- **THEN** lehnen App und Server die gesamte Änderung mit einem Fehler am jeweiligen Feld ab

#### Scenario: Beide Messwerte nicht ineinander umrechenbar

- **GIVEN** Gewicht 80 kg, Körperfett 15 % und fettfreie Masse 60 kg
- **WHEN** der Check-in gespeichert wird
- **THEN** werden beide Messwerte unverändert gespeichert, ohne stille gegenseitige Korrektur

#### Scenario: Weglassen erhält, ausdrückliches Leeren löscht

- **GIVEN** ein gespeicherter Check-in mit Körperfett und fettfreier Masse
- **WHEN** ein Hintergrund-Update die Felder nicht übergibt, bleiben sie erhalten
- **AND** wenn der Nutzer sie im Formular bewusst leert, speichert die App sie als leer

### Requirement: Schlanker Check-in

Der Check-in SHALL nur Datum, Gewicht, Körperfett, fettfreie Masse, Schlaf und Schritte zeigen. Körperfett und fettfreie Masse SHALL optionale Zeilen direkt unter dem Gewicht sein, die fettfreie Masse mit der Fußnote „Alles außer Fett: Muskeln, Knochen, Wasser, Organe. Nicht die Muskelmasse deiner Waage.“. Ist nur einer der beiden Werte gesetzt, SHALL „Heute“ den anderen berechnet und als „berechnet“ markiert zeigen (FFM = Gewicht × (1 − KF/100) bzw. KF = 100 × (1 − FFM/Gewicht)); berechnete Werte MUST NOT gespeichert werden. Der Verlauf SHALL hinter dem Gewicht „· 15,2 % KF“ zeigen, und die Kalender-Tagesansicht beide Werte, wenn gesetzt. Kalorien, Protein, Kohlenhydrate und Fett MUST NOT mehr eingegeben werden; vorhandene Werte alter Check-ins bleiben beim Speichern erhalten.

#### Scenario: Neuer Check-in
- **GIVEN** der Nutzer öffnet einen neuen Check-in
- **WHEN** das Sheet erscheint
- **THEN** gibt es Felder für Gewicht und Schlaf, eine Anzeige für Schritte und keine Felder für Kalorien oder Makros

#### Scenario: Abgeleitete fettfreie Masse
- **GIVEN** ein Check-in mit 80 kg und 15 % Körperfett ohne fettfreie Masse
- **WHEN** der Nutzer „Heute“ ansieht
- **THEN** zeigt die App „Fettfreie Masse 68 kg (berechnet)“ und speichert den Wert nicht

#### Scenario: Health-Vorbelegung von Körperfett und fettfreier Masse
- **GIVEN** Apple Health liefert für heute 15 % Körperfett und 68 kg fettfreie Masse und der Nutzer bearbeitet beide Felder noch nicht
- **WHEN** er das Check-in-Formular öffnet
- **THEN** sind beide Felder mit der Health-Kennzeichnung vorbelegt
- **AND** gespeicherte Werte haben beim Bearbeiten Vorrang, und eine verspätete Health-Antwort überschreibt keine Eingabe und kein bewusstes Leeren
- **AND** ungültige Health-Proben oder eine fettfreie Masse ab dem Gewicht werden nicht vorbelegt

### Requirement: Gemeinsamer Health-Dialog im Check-in-Formular

Für das Check-in-Formular MUST das Öffnen oder der Wechsel des Check-in-Datums genau eine Systemanforderung für Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht und Schlaf (schreiben) auslösen. Das Lesen der Übersicht MUST keine Berechtigungsanforderung auslösen. Das Ergebnis DARF NICHT als Zusage eines Lesezugriffs gewertet werden.

#### Scenario: Ein Systemdialog im Check-in-Formular
- **GIVEN** Apple Health ist auf dem Gerät verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet oder im Formular das Datum wechselt
- **THEN** stellt die App genau eine Anforderung für Gewicht, Körperfett, fettfreie Masse, Schritte und Schlaf (lesen) sowie Gewicht und Schlaf (schreiben)

#### Scenario: Kein Berechtigungsdialog beim Lesen der Übersicht
- **GIVEN** der Nutzer hat noch kein Check-in-Formular geöffnet
- **WHEN** die Übersicht die Schritte für heute liest
- **THEN** erscheint kein Berechtigungsdialog

#### Scenario: Check-in-Formular ohne verfügbares Health
- **GIVEN** Apple Health ist auf dem Gerät nicht verfügbar
- **WHEN** der Nutzer ein Check-in-Formular öffnet
- **THEN** fordert die App keine Berechtigung an und der Check-in bleibt manuell nutzbar

### Requirement: Freiwillige Health-Berechtigungen nach Nutzeraktion

Die App MUST Health-Berechtigungen nur nach einer Nutzeraktion anfordern. Gewichtsimport und Workout-Export MUST jeweils eigene Anforderungen sein. Ablehnung, Entzug oder nicht verfügbare Health-Daten MUST die Kernreise unverändert nutzbar lassen. Fehlende Leseergebnisse DÜRFEN nicht als sichere Verweigerung oder Nullgewicht gelten. HealthKit DARF keine automatische Serverübermittlung oder Ernährungsentscheidung auslösen. Ausnahmen sind Schritte aus Apple Health, siehe Szenario, sowie die Vorbelegung von Körperfett und fettfreier Masse im Check-in-Formular, die nichts speichert, bevor der Nutzer den Check-in speichert.

#### Scenario: Health-Zugriff nicht erteilt
- **GIVEN** der Nutzer erlaubt keinen Health-Zugriff oder es werden keine Werte geliefert
- **WHEN** er Körpertracking und Training verwendet
- **THEN** funktionieren manuelle Check-ins und Workouts weiter und die App erklärt den fehlenden Datenstand ohne erfundene Werte

#### Scenario: Schritte beim Laden der Übersicht übernehmen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht lädt
- **THEN** speichert der Check-in 11.800 Schritte, die Änderung wird synchronisiert, und Gewicht und Schlaf bleiben unverändert

#### Scenario: Gewichtsimport fordert Gewicht-Lesezugriff gesondert an
- **GIVEN** der Nutzer hat den Gewichtsimport für einen Zeitraum noch nicht gestartet
- **WHEN** er den Import ausdrücklich startet
- **THEN** fordert die App den Gewicht-Lesezugriff getrennt an, bevor die Gewichtsproben geladen werden

#### Scenario: Workout-Export fordert Schreibzugriff erst nach Bestätigung an
- **GIVEN** ein abgeschlossenes Gainer-Workout und der Dialog „Workout nach Apple Health exportieren?“ ist offen
- **WHEN** der Nutzer „Abbrechen“ wählt
- **THEN** fordert die App keinen Workout-Schreibzugriff an und das Workout bleibt unverändert
