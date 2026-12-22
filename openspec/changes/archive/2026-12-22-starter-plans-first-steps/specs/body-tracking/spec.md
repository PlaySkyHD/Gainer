## MODIFIED Requirements

### Requirement: Hinweis bei fehlenden persönlichen Daten

Fehlen einem bestätigten Profilstand Pflichtangaben, SHALL die App die Seite einmal je Konto als Vollbild mit „Später“ öffnen, nie während Training, Cardio-Einheit oder eines anderen Vollbilds, dann beim nächsten Wechsel zur Übersicht. Danach MUST die Übersicht oben eine einzeilige Karte mit den fehlenden Feldern zeigen, solange dort nicht „Erste Schritte“ steht. Ein unbekannter Profilstand MUST keine fehlenden Angaben melden.

#### Scenario: Einmal nach der Anmeldung
- **GIVEN** ein Konto mit beendetem Training und leerem Profil, der Pull ist abgeschlossen
- **WHEN** die Übersicht erscheint und der Nutzer „Später“ tippt
- **THEN** öffnet sich die Seite genau einmal, und die Übersicht zeigt „Persönliche Daten fehlen: Geburtsdatum, Größe, Geschlecht“

#### Scenario: Training läuft
- **GIVEN** ein Training ist aktiv und Pflichtangaben fehlen
- **WHEN** die App startet
- **THEN** öffnet sich die Seite erst, wenn das Training endet und die Übersicht sichtbar ist

#### Scenario: Alles eingetragen
- **GIVEN** die Übersicht zeigt die Hinweiskarte
- **WHEN** der Nutzer das letzte fehlende Pflichtfeld speichert
- **THEN** verschwinden Karte und roter Punkt sofort

#### Scenario: Offline-Start ohne Profil
- **GIVEN** das Gerät startet offline und kennt noch keinen Profilstand
- **WHEN** die Übersicht erscheint
- **THEN** erscheinen weder Seite noch Karte

#### Scenario: Neues Konto
- **GIVEN** die Übersicht zeigt „Erste Schritte“ und Pflichtangaben fehlen
- **WHEN** der Nutzer × tippt
- **THEN** erscheint die einzeilige Karte, die vorher gefehlt hat
