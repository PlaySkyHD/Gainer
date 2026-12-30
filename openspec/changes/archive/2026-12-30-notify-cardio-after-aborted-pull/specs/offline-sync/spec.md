# Spec Delta

## ADDED Requirements

### Requirement: Übernommene Cardio-Änderungen in offenen Ansichten

Wendet die App einen Serverstand an, SHALL sie offene Ansichten mit Cardio-Einheiten neu laden lassen. Das MUST auch nach einem abgebrochenen Pull, nach „Serverstand übernehmen“ und nach einem Gerätewechsel gelten. Je Sync-Lauf MUST es höchstens eine solche Meldung geben.

#### Scenario: Pull bricht nach der ersten Seite ab

- **GIVEN** das Tagebuch ist offen, und die erste Seite eines Pulls bringt eine Cardio-Einheit eines anderen Geräts
- **WHEN** die zweite Seite mit einem Serverfehler scheitert
- **THEN** zeigt das Tagebuch die Einheit ohne erneutes Öffnen
