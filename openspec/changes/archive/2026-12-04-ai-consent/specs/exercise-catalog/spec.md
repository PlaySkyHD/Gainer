## ADDED Requirements

### Requirement: Muskelvorschlag nur mit KI-Zustimmung

„Mit KI ermitteln“ SHALL dieselbe Zustimmung zur KI-Auswertung verlangen wie die Mahlzeit-Schätzung (`ai-meal-estimation`). Ohne bekannte Zustimmung MUST die App den Zustimmungsdialog vor dem Sheet zeigen; „Abbrechen“ MUST ohne Anfrage enden. Der Server MUST den Vorschlag ohne Zustimmung mit `403 ai_consent_required` ablehnen. Meldet er das im offenen Sheet, MUST die App den Dialog zeigen und nach „Zustimmen“ genau einmal wiederholen, nach „Abbrechen“ das Sheet ohne Vorschlag schließen.

#### Scenario: Muskelvorschlag ohne Zustimmung
- **GIVEN** ein Nutzer ohne Zustimmung bearbeitet eine eigene Übung „Rudern Maschine“
- **WHEN** er „Mit KI ermitteln“ tippt
- **THEN** zeigt die App den Dialog „KI-Auswertung erlauben?“ und öffnet das Sheet erst nach „Zustimmen“

#### Scenario: Zustimmung abgelehnt
- **GIVEN** der Zustimmungsdialog vor dem Muskelvorschlag ist offen
- **WHEN** der Nutzer „Abbrechen“ tippt
- **THEN** öffnet sich kein Sheet, und es geht keine Anfrage an den Server

#### Scenario: Widerruf während des Dialogs mit der KI
- **GIVEN** das Sheet ist offen und die Zustimmung wurde inzwischen auf einem anderen Gerät widerrufen
- **WHEN** der Server die nächste Anfrage mit `ai_consent_required` ablehnt
- **THEN** zeigt die App den Zustimmungsdialog und wiederholt die Anfrage nach „Zustimmen“ genau einmal
