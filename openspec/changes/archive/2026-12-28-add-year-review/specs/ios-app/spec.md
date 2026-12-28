## ADDED Requirements

### Requirement: Bild in Fotos sichern

Die `Info.plist` des Runners MUST `NSPhotoLibraryAddUsageDescription` mit einem deutschen Text enthalten, der das Sichern des Jahresrückblick-Bildes in Fotos nennt. Die App DARF NICHT selbst auf die Fotomediathek zugreifen; gesichert wird nur, wenn der Nutzer im Teilen-Menü „Bild sichern“ wählt.

#### Scenario: Bild sichern
- **GIVEN** das Teilen-Menü mit dem Bild des Jahresrückblicks
- **WHEN** der Nutzer zum ersten Mal „Bild sichern“ wählt
- **THEN** zeigt iOS die Fotoabfrage mit diesem Text, und die App läuft weiter
