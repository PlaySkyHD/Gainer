## ADDED Requirements

### Requirement: Sheet bei offener Kamera

Solange die Kamera oder der Barcode-Scanner über dem Sheet „Hinzufügen“ liegt, MUST das Sheet offen bleiben: Tippen auf den Hintergrund, Wischen und Knöpfe des Sheets haben keine Wirkung. Nach der Aufnahme SHALL das Sheet den Vorschlag, die Etikett-Prüfung oder einen Fehler zeigen. Danach und während die Fotomediathek ein gewähltes Foto noch lädt, SHALL es sich normal schließen lassen.

#### Scenario: Foto für die Schätzung
- **GIVEN** die Kamera ist aus „Mahlzeit schätzen“ geöffnet
- **WHEN** eine Berührung den Hintergrund des Sheets trifft und der Nutzer das Foto verwendet
- **THEN** ist das Sheet noch offen und zeigt den Vorschlag

#### Scenario: Kamera abgebrochen
- **GIVEN** die Kamera ist aus „Etikett erfassen“ geöffnet
- **WHEN** der Nutzer sie abbricht
- **THEN** steht er wieder in „Etikett erfassen“ und kann das Sheet schließen
