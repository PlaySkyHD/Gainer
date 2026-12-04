## ADDED Requirements

### Requirement: Release und manueller Upload erreichen die externe TestFlight-Gruppe

Nach erfolgreichem Upload MUST der Release-Job `testflight-external` den `VALID` gemeldeten Build der Gruppe aus `TESTFLIGHT_EXTERNAL_GROUP` zuweisen und zur Beta-Prüfung einreichen, nach `testflight-notes`, auch wenn dieser übersprungen wurde oder fehlschlug, und ohne What to Test zu schreiben. `publish` MUST NOT von ihm abhängen. Leere Variable: grün mit Hinweis; interne oder unbekannte Gruppe: Fehler; bestehende Einreichung: Erfolg.

#### Scenario: Release mit gesetzter Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine externe Gruppe und der Release hat App-Notes
- **WHEN** der Upload erfolgreich war und `testflight-notes` What to Test gesetzt hat
- **THEN** weist `testflight-external` den Build mit Release-Version und Build-Nummer der Gruppe zu und reicht ihn zur Beta-Prüfung ein
- **AND** What to Test wird dabei nicht geschrieben

#### Scenario: Release ohne App-Notes
- **GIVEN** beide Notes-Abschnitte des Releases sind leer, `testflight-notes` wird übersprungen
- **WHEN** der Upload erfolgreich war
- **THEN** läuft `testflight-external` trotzdem und weist den Build der Gruppe zu

#### Scenario: Variable leer
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` ist leer
- **WHEN** `testflight-external` nach einem Release oder manuellen Upload läuft
- **THEN** weist er keiner Gruppe zu, reicht nicht ein und endet grün mit Hinweis „not set“ in der Zusammenfassung

#### Scenario: Interne Gruppe
- **GIVEN** `TESTFLIGHT_EXTERNAL_GROUP` nennt eine Gruppe mit `isInternalGroup` true
- **WHEN** `testflight-external` nach einem Release läuft
- **THEN** schlägt der Job ohne Zuweisung und Einreichung fehl, der Lauf ist rot
- **AND** `publish` hat das Release trotzdem veröffentlicht

#### Scenario: Bestehende Einreichung
- **GIVEN** für den Build besteht schon eine Beta-Einreichung
- **WHEN** App Store Connect die Einreichung mit 409 beantwortet
- **THEN** endet der Job grün mit Hinweis

### Requirement: Manueller Upload weist der externen TestFlight-Gruppe zu

Ein manueller Upload über „Mobile CI“ von `main` MUST nach erfolgreichem `signed-ipa` den Build über den Job `testflight-external` genauso zuweisen und einreichen, solange das Input `distribute_external` (Standard `true`) nicht abgeschaltet ist. Aufrufe aus „Release“ oder „TestFlight refresh“ sowie Push und Pull Request MUST NOT diesen Job erreichen.

#### Scenario: Manueller Upload mit Standard
- **GIVEN** ein Dispatch von „Mobile CI“ auf `main` mit `upload_testflight` true und `distribute_external` auf seinem Standard
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** weist `testflight-external` den Build mit dessen Version und Build-Nummer der Gruppe zu und reicht ihn ein

#### Scenario: Manueller Upload ohne Zuweisung
- **GIVEN** ein Dispatch von „Mobile CI“ mit `upload_testflight` true und `distribute_external` false
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** läuft `testflight-external` nicht

#### Scenario: Aufruf aus Release oder Erneuerung
- **GIVEN** „Release“ oder „TestFlight refresh“ ruft „Mobile CI“ mit `upload_testflight` auf, ohne `distribute_external` zu setzen
- **WHEN** `signed-ipa` erfolgreich hochgeladen hat
- **THEN** läuft `testflight-external` in „Mobile CI“ nicht; die Zuweisung übernimmt der aufrufende Workflow

#### Scenario: Push oder Pull Request
- **GIVEN** ein Push auf `main` oder ein Pull Request startet „Mobile CI“
- **WHEN** der Lauf seine Jobs bestimmt
- **THEN** erreicht er weder `signed-ipa` noch `testflight-external`
