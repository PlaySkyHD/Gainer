## ADDED Requirements

### Requirement: Kontext-Sheet einer Vorlage

Langes Drücken auf eine Tagesvorlage in „Gerichte und Vorlagen“ SHALL ein Kontext-Sheet mit „Bearbeiten“ und „Löschen“ (rot) öffnen; VoiceOver SHALL es als Aktion „Optionen“ erreichen. „Löschen“ SHALL wie das Wischen vorher nachfragen.

#### Scenario: Vorlage über das Kontext-Sheet löschen
- **GIVEN** die Vorlage „Frühstück“ ist gespeichert
- **WHEN** der Nutzer lange drückt, „Löschen“ wählt und die Rückfrage bestätigt
- **THEN** ist die Vorlage gelöscht und oben erscheint kurz „Vorlage gelöscht.“
