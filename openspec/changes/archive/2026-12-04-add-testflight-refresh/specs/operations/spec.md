## ADDED Requirements

### Requirement: Zeitgesteuerte TestFlight-Erneuerung

Der Workflow „TestFlight refresh“ SHALL wöchentlich (`23 5 * * 1`) das Alter des jüngsten Builds der App in App Store Connect (`uploadedDate`) prüfen und nur hochladen, wenn dieser Build mindestens 60 ganze Tage alt ist oder die App keinen Build hat. Die Schwelle MUST eine Konstante im Skript sein. Der Upload MUST über „Mobile CI“ vom aktuellen `main` laufen.

#### Scenario: Jüngster Build 59 Tage alt
- **GIVEN** der jüngste Build der App wurde vor 59 Tagen hochgeladen
- **WHEN** der wöchentliche Lauf startet
- **THEN** ist `due` false, es startet kein Build und nichts wird nach App Store Connect geschrieben

#### Scenario: Jüngster Build 60 Tage alt
- **GIVEN** der jüngste Build der App wurde vor 60 Tagen hochgeladen
- **WHEN** der wöchentliche Lauf startet
- **THEN** lädt der Workflow einen signierten Build vom aktuellen `main` hoch
- **AND** ein zweiter Lauf danach sieht einen Build mit Alter 0 und lädt nicht erneut hoch

### Requirement: Build-Nummer der TestFlight-Erneuerung

Die Ziel-Version MUST wie beim manuellen Upload der höchste `v*`-Tag sein, sonst die Version aus `pubspec.yaml`. Die Build-Nummer MUST um eins größer sein als der größte erste Teil aller Build-Nummern dieser Version, numerisch verglichen, und `1`, wenn es keinen gibt; über `9999` MUST der Lauf vor dem Upload fehlschlagen.

#### Scenario: Nächste Build-Nummer
- **GIVEN** die Ziel-Version hat die Builds `3.1` und `812.1`
- **WHEN** der Lauf die Build-Nummer bestimmt
- **THEN** ist sie `813`

#### Scenario: Build-Nummer ausgeschöpft
- **GIVEN** die Ziel-Version hat den Build `9999`
- **WHEN** der Lauf die Build-Nummer bestimmt
- **THEN** schlägt er mit einer klaren Meldung fehl, bevor ein Build startet

### Requirement: Verteilung der TestFlight-Erneuerung

Nach dem Upload MUST der Workflow die What-to-Test-Notiz „Automatischer Testbuild vom aktuellen Entwicklungsstand, damit TestFlight nicht abläuft.“ in der Hauptsprache setzen, den Build der Gruppe aus `TESTFLIGHT_EXTERNAL_GROUP` zuweisen und zur Beta-Prüfung einreichen; eine bestehende Einreichung gilt als Erfolg. Fehlt die Variable, MUST er ohne Zuweisung und Einreichung grün enden und das melden; eine interne oder nicht gefundene Gruppe MUST ihn vor dem Upload fehlschlagen lassen.

#### Scenario: Verteilung an die externe Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine externe Gruppe und der Upload ist erfolgt
- **WHEN** App Store Connect den Build als `VALID` meldet
- **THEN** setzt der Workflow What to Test, weist den Build der Gruppe zu und reicht ihn zur Beta-Prüfung ein
- **AND** antwortet App Store Connect bei der Einreichung mit 409 und besteht für den Build schon eine Einreichung, endet der Lauf grün mit Hinweis

#### Scenario: Gruppe nicht gesetzt
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` ist leer
- **WHEN** der Lauf nach dem Upload verteilt
- **THEN** setzt er What to Test, weist keiner Gruppe zu, reicht nicht ein und endet grün mit Hinweis in der Zusammenfassung

#### Scenario: Interne Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine Gruppe mit `isInternalGroup` true
- **WHEN** der Lauf entscheidet
- **THEN** schlägt er fehl, bevor ein Build startet

### Requirement: Trockenlauf der TestFlight-Erneuerung

Ein manueller Lauf mit `dry_run` (Standard `true`) MUST nur lesend auf App Store Connect zugreifen, keinen Build starten und Alter, Version, nächste Build-Nummer und Gruppe in die Zusammenfassung schreiben. Mit `dry_run=false` MUST er ohne Altersprüfung hochladen und verteilen.

#### Scenario: Trockenlauf
- **GIVEN** ein manueller Lauf mit `dry_run=true`
- **WHEN** der Workflow läuft
- **THEN** sendet er nur lesende Anfragen an App Store Connect, startet keinen Build und zeigt Alter, Version, nächste Build-Nummer und Gruppe in der Zusammenfassung
