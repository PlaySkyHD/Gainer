## ADDED Requirements

### Requirement: Coach-Frage mit Rückmeldung

„Frage senden“ MUST ohne eingegebene Frage deaktiviert sein und während der Anfrage einen Ladezustand zeigen, den VoiceOver ansagt. Kommt eine Antwort, SHALL sie ins Bild gescrollt (bei reduzierter Bewegung ohne Animation) und angesagt werden. Im Notiz-Sheet MUST die gewählte Art für VoiceOver als „ausgewählt“ gelten.

#### Scenario: Leere Frage
- **GIVEN** der Coach-Screen ist offen
- **WHEN** das Fragefeld leer ist oder nur Leerzeichen enthält
- **THEN** ist „Frage senden“ deaktiviert und es geht keine Anfrage hinaus

#### Scenario: Antwort wird gezeigt
- **GIVEN** der Nutzer hat eine Frage gesendet
- **WHEN** die Antwort eintrifft
- **THEN** scrollt der Screen zur Antwort und VoiceOver sagt an, dass sie da ist
