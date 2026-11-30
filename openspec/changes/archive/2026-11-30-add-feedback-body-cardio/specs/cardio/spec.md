## ADDED Requirements

### Requirement: Rückmeldung bei Aufzeichnung und Messung

Start und Ende einer Cardio-Aufzeichnung SHALL spürbar sein: Starten gibt eine leichte Haptik, Beenden mit Speichern Erfolgs-Haptik und eine VoiceOver-Ansage, Verwerfen und Löschen einer Einheit Lösch-Haptik mit kurzer Bestätigung. Eine laufende HRV-Messung oder ein noch nicht gesichertes Ergebnis MUST NOT durch Abbrechen, Zurückwischen oder Wiederholen ohne Rückfrage verloren gehen. Das Ende einer HRV-Messung SHALL spürbar sein und angesagt werden.

#### Scenario: Zurück während der HRV-Messung
- **GIVEN** eine HRV-Messung läuft
- **WHEN** der Nutzer zurückwischt
- **THEN** fragt die App „Messung abbrechen?“, und nur „Messung abbrechen“ beendet die Messung und schließt den Screen

#### Scenario: Wiederholen mit ungesichertem Ergebnis
- **GIVEN** eine HRV-Messung hat ein speicherbares, noch nicht gespeichertes Ergebnis
- **WHEN** der Nutzer „Wiederholen“ tippt
- **THEN** fragt die App „Ergebnis verwerfen?“, bevor eine neue Messung startet

#### Scenario: Ende der HRV-Messung
- **GIVEN** eine HRV-Messung läuft
- **WHEN** die Messdauer abgelaufen ist
- **THEN** gibt das Gerät Erfolgs-Haptik, bei unruhiger oder unbrauchbarer Messung Warn-Haptik, und VoiceOver sagt das Ergebnis an

### Requirement: Tippflächen im Cardio-Bereich

Eigene Tippflächen im Cardio-Bereich (laufende Karte, Zonen-Chips, Hinweise zu den Cardio-Einstellungen, Vorlagen- und Phasenzeilen) SHALL beim Drücken reagieren, für VoiceOver Buttons sein und mindestens 44 pt groß sein. Langes Drücken auf Vorlagen und Phasen SHALL Haptik geben und als VoiceOver-Aktion „Optionen“ erreichbar sein.

#### Scenario: Zonen-Chip wählen
- **GIVEN** der Zielbereich-Editor zeigt Zonen-Chips
- **WHEN** der Nutzer „Zone 2“ antippt
- **THEN** gibt das Gerät Auswahl-Haptik und VoiceOver liest „Zone 2, 115 bis 130 bpm“ als ausgewählt

#### Scenario: Vorlage duplizieren
- **GIVEN** die Vorlagenliste ist offen
- **WHEN** der Nutzer „4×4 (Norwegisch)“ lange drückt und „Duplizieren“ wählt
- **THEN** bestätigt eine Pille „„4×4 (Norwegisch) Kopie“ angelegt“ mit Haptik

### Requirement: Fehler und Textalternativen im Cardio-Bereich

Fehler MUST an der auslösenden Aktion erscheinen und angesagt werden. Die Statistik MUST einen Ladefehler mit „Erneut versuchen“ zeigen statt zu verschwinden. Die Pulskurve SHALL eine Textalternative mit Dauer, Spanne, Durchschnitt und Zielbereich haben.

#### Scenario: Ergometer-Wert nicht gespeichert
- **GIVEN** die Detailansicht einer Einheit
- **WHEN** das Speichern der Distanz scheitert
- **THEN** steht der Fehler unter der Sektion „Ergometer“ und VoiceOver sagt ihn an

#### Scenario: Statistik nicht ladbar
- **GIVEN** die Cardio-Einheiten lassen sich nicht lesen
- **WHEN** die Statistik erscheint
- **THEN** zeigt der Bereich „Cardio“ den Fehler und „Erneut versuchen“

#### Scenario: Pulskurve mit VoiceOver
- **GIVEN** eine Einheit über 30 Minuten mit Puls 120 bis 160 bpm
- **WHEN** VoiceOver die Pulskurve vorliest
- **THEN** hört der Nutzer Dauer, Spanne, Durchschnitt und Zielbereich
