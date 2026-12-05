## MODIFIED Requirements

### Requirement: Ein wartender Stand je Ressource

Lokale Änderungen SHALL den noch nicht gesendeten Eintrag derselben Ressource ersetzen, sodass höchstens ein wartender Eintrag mit dem neuesten Stand übertragen wird. Bereits gesendete Einträge MUST unverändert bleiben. Änderungen des Nutzerprofils, der Pausenvorgaben, des Körperziels, wiederverwendbarer Mahlzeiten und des Zielplans MUST einzeln warten, weil ihr Body nicht der Arbeitskopie entspricht (ausdrücklich geänderte Felder, Übernahmemodus, erwartetes aktives Ziel oder Archivstatus).

#### Scenario: Offline begonnen und beendet
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer ein Training startet, Sätze einträgt und es beendet
- **THEN** wartet genau ein Eintrag „Training anlegen“ mit dem beendeten Training

#### Scenario: Angelegt und gelöscht
- **GIVEN** ein lokal angelegtes, noch nicht gesendetes Training
- **WHEN** der Nutzer es löscht
- **THEN** wartet für dieses Training kein Eintrag mehr

#### Scenario: Zwei Profiländerungen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer erst die Größe und danach den Ruhepuls im Profil ändert
- **THEN** warten zwei Einträge, der erste nur mit der Größe, der zweite nur mit dem Ruhepuls

#### Scenario: Zwei Änderungen der Pausenvorgaben
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer erst die Pause nach Aufwärmsätzen und danach die nach normalen Sätzen ändert
- **THEN** warten zwei Einträge mit je einem Feld, und nach dem Senden hat der Server beide Werte
