## REMOVED Requirements

### Requirement: Übungsstatistik und Statistikbereich

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Übungsstatistik im Statistikbereich“ mit gleichem Inhalt ohne Coach.

### Requirement: Analytics bleiben unabhängig von der KI

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Kennzahlen ohne Sprachmodell“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Übungsstatistik im Statistikbereich

Die App SHALL im Statistikbereich eine Übungsliste mit aktuellem Rekord sowie je Übung einen Verlauf von 1RM, maximalem Gewicht und Volumen über die Zeit anzeigen. Der Bereich MUST offline aus lokal vorhandenen Daten mit denselben Formeln wie das Backend berechnet werden.

#### Scenario: Offline-Statistik
- **GIVEN** das Gerät ist offline und lokal liegen zehn abgeschlossene Trainings vor
- **WHEN** der Nutzer die Statistik einer Übung öffnet
- **THEN** werden Verlauf und Rekorde aus den lokalen Daten berechnet und stimmen nach dem Sync mit den Backend-Werten überein

#### Scenario: Gleiche Formel für den MCP-Server
- **GIVEN** eine verbundene KI-App fragt über den MCP-Server die Übungsentwicklung eines Nutzers ab
- **WHEN** das Backend die Kennzahl liefert
- **THEN** entspricht sie dem in der App angezeigten Wert derselben Datengrundlage

### Requirement: Kennzahlen ohne Sprachmodell

Das System MUST alle numerischen Fortschrittskennzahlen ohne Beteiligung eines Sprachmodells berechnen und SHALL sie über denselben nutzergebundenen Vertrag an UI und MCP-Server liefern.

#### Scenario: OpenAI ist nicht erreichbar

- **GIVEN** der externe KI-Dienst ist nicht verfügbar
- **WHEN** der Nutzer Dashboard oder Übungsfortschritt abruft
- **THEN** werden alle deterministischen Kennzahlen weiterhin vollständig bereitgestellt

#### Scenario: UI und MCP-Server verwenden dieselbe Kennzahl

- **GIVEN** UI und MCP-Server fragen dieselbe Kennzahl für denselben Nutzer, Zeitraum und Datenstand ab
- **WHEN** das Backend beide Anfragen verarbeitet
- **THEN** erhalten beide denselben Wert und dieselbe Berechnungsversion

