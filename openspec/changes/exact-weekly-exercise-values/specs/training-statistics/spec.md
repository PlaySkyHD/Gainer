## ADDED Requirements

### Requirement: Wochenwerte einer Übung

Volumen und Arbeitssätze je Woche einer Übung MUST App und Server als Summe mal 7 durch die Tage des Zeitraums rechnen und erst das Ergebnis auf zwei Nachkommastellen runden, damit beide denselben Wert nennen.

#### Scenario: Wert genau auf der Rundungsgrenze
- **GIVEN** der Zeitraum vier Wochen am 25. November 2026 (24 Tage) und eine Übung mit 21 Arbeitssätzen und zusammen 225 kg Volumen
- **WHEN** App und Server die Trainingsanalyse rechnen
- **THEN** nennen beide 65,63 kg und 6,13 Arbeitssätze je Woche
