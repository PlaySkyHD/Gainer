## ADDED Requirements

### Requirement: Ziel eines Cardio-Blocks

Ein Cardio-Block in Plan und Training SHALL ein Ziel tragen können: keins, eine Zone 1–5, einen Bereich von–bis (40–230 bpm, von < bis) oder eine Intervall-Vorlage (mitgeliefert oder eigen, als Verweis). Der Server MUST ein ungültiges Ziel mit einem Feldfehler ablehnen. Start aus dem Plan, Duplizieren und „Als Plan speichern“ MUST das Ziel übernehmen.

#### Scenario: Zone im Plan
- **GIVEN** der Plan „Push“ mit „Crosstrainer · 5 min“ und Ziel „Zone 2“
- **WHEN** der Nutzer „Push“ startet
- **THEN** trägt der Block des Trainings das Ziel „Zone 2“, und eine spätere Änderung im Plan ändert ihn nicht

#### Scenario: Ungültiges Ziel
- **WHEN** ein Plan mit Zone 6, mit dem Bereich 150–140 oder mit einem Zonenziel samt bpm-Werten gespeichert wird
- **THEN** lehnt der Server ihn mit einem Feldfehler ab und behält den vorherigen Stand

### Requirement: Ziel im Block-Sheet

Das Sheet eines Cardio-Blocks SHALL im Abschnitt „Ziel“ „Ohne“, „Zone“, „Bereich“ und „Vorlage“ anbieten. Ein ungültiger Bereich MUST „Fertig“ sperren und den Grund nennen. Mit Vorlage MUST die Zieldauer aus der Vorlage kommen, auf volle Minuten aufgerundet und auf 1–180 begrenzt, und nicht einstellbar sein. Der Planeditor SHALL das Ziel in der Zeile nennen.

#### Scenario: Vorlage wählen
- **GIVEN** das Sheet eines Blocks mit 5 min
- **WHEN** der Nutzer „Vorlage“ und „4×4 (Norwegisch)“ wählt und „Fertig“ tippt
- **THEN** zeigt der Planeditor „40 min“ und „4×4 (Norwegisch)“

#### Scenario: Ungültiger Bereich
- **WHEN** der Nutzer den Bereich 150–140 eingibt
- **THEN** ist „Fertig“ gesperrt, und das Sheet nennt den erlaubten Bereich

### Requirement: Cardio direkt aus dem Plan starten

Der Planeditor SHALL je Cardio-Block „Starten“ anbieten. Es MUST das vorausgefüllte Start-Sheet öffnen und kein Krafttraining anlegen. Bei einem neuen oder ungesicherten Plan MUST „Starten“ deaktiviert sein und der Abschnitt den Grund nennen.

#### Scenario: Nur Cardio
- **GIVEN** der gesicherte Plan „Push“ mit „Crosstrainer · 5 min“ und kein aktives Training
- **WHEN** der Nutzer am Block „Starten“ tippt und im Start-Sheet startet
- **THEN** läuft eine Cardio-Einheit auf dem Crosstrainer, und es gibt kein aktives Krafttraining

#### Scenario: Ungesicherte Änderung
- **GIVEN** der Nutzer hat im Plan die Zieldauer geändert und nicht gesichert
- **WHEN** er den Abschnitt „Cardio“ ansieht
- **THEN** ist „Starten“ deaktiviert, und der Abschnitt sagt „Speichere den Plan, um Cardio zu starten.“

### Requirement: Neue Blockfelder im Sync

Fehlt bei einem gesendeten Cardio-Block das Ziel oder der Bezug zum Planblock, MUST der Server den gespeicherten Wert des Blocks mit derselben ID behalten; „kein Ziel“ sendet die App ausdrücklich. Die Sync-Protokollversion bleibt unverändert.

#### Scenario: Ältere App ändert den Plan
- **GIVEN** der Plan „Push“ mit einem Block mit Ziel „Zone 2“
- **WHEN** eine ältere App die Zieldauer auf 10 min ändert und kein Ziel sendet
- **THEN** hat der Block 10 min und weiter das Ziel „Zone 2“

#### Scenario: Ziel entfernen
- **GIVEN** derselbe Block
- **WHEN** der Nutzer in der aktuellen App „Ohne“ wählt und sichert
- **THEN** hat der Block kein Ziel mehr
