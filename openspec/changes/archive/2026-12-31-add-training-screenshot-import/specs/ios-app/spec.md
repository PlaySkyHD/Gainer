# ios-app Spec Delta

## ADDED Requirements

### Requirement: Datenschutzseite nennt Trainingsscreenshots

Der Abschnitt zu OpenAI auf `/datenschutz` MUST den Screenshot-Import nennen: Gesendet werden nur die gewählten Bilder, Gainer speichert sie nicht, und die geprüften Pläne und Trainings werden wie andere Einträge gespeichert.

#### Scenario: Seite lesen
- **GIVEN** ein Nutzer will Trainings aus Screenshots übernehmen
- **WHEN** er `/datenschutz` öffnet
- **THEN** nennt der Abschnitt zu OpenAI die Übernahme von Trainings aus Screenshots, was gesendet wird und dass Gainer die Bilder nicht speichert
