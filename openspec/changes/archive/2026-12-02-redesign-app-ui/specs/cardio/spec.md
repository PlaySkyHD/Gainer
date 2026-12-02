## MODIFIED Requirements

### Requirement: Live Activity während Cardio

Während einer laufenden Cardio-Einheit SHALL die App eine Live Activity mit Label der Sportart, Puls, Zonenstatus, Zielbereich und Dauer zeigen, sofern Live Activities erlaubt sind. Sie MUST bei gesperrtem Display aktualisiert werden und mit dem Beenden der Einheit enden.

#### Scenario: Gesperrtes Display
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140 und gesperrtem iPhone
- **WHEN** der Puls von 130 auf 145 steigt
- **THEN** zeigt die Live Activity 145 bpm und „Zu hoch“ mit ↑ in Rot

#### Scenario: Sportart in der Live Activity
- **GIVEN** eine laufende Einheit auf dem Rudergerät
- **WHEN** die Live Activity erscheint
- **THEN** steht dort „Rudergerät“

#### Scenario: Live Activities aus
- **GIVEN** Live Activities sind in den iOS-Einstellungen aus
- **WHEN** der Nutzer eine Einheit startet
- **THEN** läuft die Einheit mit Alarm normal, ohne Live Activity und ohne Fehlermeldung

#### Scenario: Beenden
- **GIVEN** eine laufende Einheit mit Live Activity
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** verschwindet die Live Activity

### Requirement: Tippflächen im Cardio-Bereich

Eigene Tippflächen im Cardio-Bereich (laufende Karte, Zonen-Chips, Hinweise zu den Cardio-Einstellungen, Vorlagen- und Phasenzeilen) SHALL beim Drücken reagieren, für VoiceOver Buttons sein und mindestens 44 pt groß sein. Langes Drücken auf Vorlagen und Phasen SHALL Haptik geben und als VoiceOver-Aktion „Optionen“ erreichbar sein.

#### Scenario: Zonen-Chip wählen
- **GIVEN** der Zielbereich-Editor zeigt Zonen-Chips
- **WHEN** der Nutzer „Zone 2“ antippt
- **THEN** gibt das Gerät Auswahl-Haptik und VoiceOver liest „Zone 2, 115 bis 130 bpm“ als ausgewählt

#### Scenario: Vorlage duplizieren
- **GIVEN** die Vorlagenliste ist offen
- **WHEN** der Nutzer „4×4 (Norwegisch)“ lange drückt und „Duplizieren“ wählt
- **THEN** zeigt die Bestätigung „„4×4 (Norwegisch) Kopie“ angelegt“ mit Haptik

## ADDED Requirements

### Requirement: Aufwärmzeit wählen

Die Aufwärmzeit ohne Alarm (0, 1, 2, 3 oder 5 min) SHALL in „Cardio starten“ und in den Cardio-Einstellungen mit Werkzeugtasten Minus und Plus (44 × 44, Radius 12) gewählt werden. 0 heißt „Ohne“. Am Ende der Stufen MUST die jeweilige Taste gesperrt sein.

#### Scenario: Längste Stufe
- **GIVEN** in „Cardio starten“ steht die Aufwärmzeit auf 3 min
- **WHEN** der Nutzer „+“ tippt
- **THEN** steht „5 min“ und „+“ ist gesperrt
- **AND** „Starten“ übernimmt 300 s Aufwärmzeit

#### Scenario: Ohne Aufwärmen
- **GIVEN** die Aufwärmzeit steht auf 1 min
- **WHEN** der Nutzer „−“ tippt
- **THEN** steht „Ohne“ und „−“ ist gesperrt

### Requirement: Zonenstatus ohne Farbe allein

Der Zonenstatus in der Live-Ansicht und in der Live Activity MUST ohne Farbe erkennbar sein: „Im Zielbereich“ mit Haken in Textfarbe, „Zu hoch“ mit ↑ in Rot, „Zu niedrig“ mit ↓ in Stahlblau, jeweils mit dem Wort. Ohne Puls steht nur „Kein Signal“ bzw. „Kein Gurt“ in Sekundärtext. VoiceOver SHALL Puls und Wort lesen, nicht das Symbol.

#### Scenario: Zu hoch
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls auf 150 steigt
- **THEN** steht unter der Pulszahl „Zu hoch“ mit ↑ in Rot
- **AND** VoiceOver liest „150 bpm, Zu hoch“

#### Scenario: Im Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls bei 130 liegt
- **THEN** steht „Im Zielbereich“ mit Haken in Textfarbe, ohne Grün

#### Scenario: Ohne Farbe unterscheidbar
- **GIVEN** „Farbfilter: Graustufen“ ist in den iOS-Bedienungshilfen an
- **WHEN** der Puls aus dem Zielbereich nach oben bzw. unten wandert
- **THEN** unterscheiden ↑ und ↓ sowie die Wörter „Zu hoch“ und „Zu niedrig“ die beiden Zustände

#### Scenario: Live Activity
- **GIVEN** eine laufende Einheit mit Live Activity und Zielbereich 125–140
- **WHEN** der Puls auf 115 fällt
- **THEN** zeigt die Live Activity „Zu niedrig“ mit ↓ in Stahlblau
