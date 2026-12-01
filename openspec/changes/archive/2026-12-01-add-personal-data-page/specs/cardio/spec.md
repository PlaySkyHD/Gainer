## MODIFIED Requirements

### Requirement: Zonen-Empfehlung

Hat der Nutzer unter „Persönliche Daten“ eine maximale Herzfrequenz oder ein Geburtsdatum angegeben, SHALL die App die Zonen 1–5 nach der festgelegten Formel berechnen, mit Ruhepuls aus dem Profil nach Karvonen, und als Auswahl beim Festlegen des Zielbereichs anbieten. Ohne diese Angaben MUST die Auswahl fehlen und ein Hinweis auf „Persönliche Daten“ erscheinen. Die Cardio-Einstellungen MUST keine Eingabe für Alter, Maximalpuls oder Ruhepuls haben.

#### Scenario: Zone 2 aus Maximalpuls
- **GIVEN** Maximalpuls 190, kein Ruhepuls
- **WHEN** der Nutzer im Start-Sheet „Zone 2“ tippt
- **THEN** ist der Zielbereich 114–133 bpm

#### Scenario: Karvonen
- **GIVEN** Maximalpuls 190 und Ruhepuls 60
- **WHEN** die Zonen berechnet werden
- **THEN** ist Zone 2 = 138–151 bpm

#### Scenario: Alter statt Maximalpuls
- **GIVEN** Alter 30 laut Geburtsdatum in „Persönliche Daten“, kein Maximalpuls
- **WHEN** die Zonen berechnet werden
- **THEN** gilt HFmax 187 und Zone 2 = 112–131 bpm

#### Scenario: Zonen aus der Profil-Max-HF
- **GIVEN** unter „Persönliche Daten“ steht die maximale Herzfrequenz 180
- **WHEN** der Nutzer die Cardio-Einstellungen öffnet
- **THEN** zeigt die Zeile „Herzdaten“ „180 bpm max.“, und die Zonen sind 90–108, 108–126, 126–144, 144–162 und 162–180 bpm
