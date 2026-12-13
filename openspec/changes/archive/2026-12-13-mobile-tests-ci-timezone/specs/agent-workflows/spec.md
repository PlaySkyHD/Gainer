## ADDED Requirements

### Requirement: Mobile-Tests lokal in der CI-Zeitzone
Die Mobile-Instructions MUST im Abschnitt „Prüfen“ verlangen, lokale Flutter-Testläufe mit `TZ=Europe/Berlin` zu starten, der Zeitzone des CI-Jobs `flutter-tests` in `mobile.yml`.

#### Scenario: Datumsfehler nur mit Zeitumstellung
- **GIVEN** ein Test zählt Tage über eine Zeitumstellung und der Rechner läuft in UTC
- **WHEN** der Agent die Tests nach den Mobile-Instructions lokal startet
- **THEN** läuft der Test unter `TZ=Europe/Berlin` und scheitert lokal wie in der CI
