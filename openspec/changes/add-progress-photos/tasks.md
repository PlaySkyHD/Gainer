## 1. Speicherung

- [x] 1.1 Pigeon-Methode und Swift-Schreiber: JPEG höchstens 2048 px ohne Metadaten, atomar, Schutzklasse „complete“ (XCTest, CI-Job „iOS Simulator XCTest“)
- [x] 1.2 `ProgressPhotoStore`: Liste, Speichern, Ersetzen, Verschieben, Löschen, Aufräumen, Schließen (`progress_photo_store_test.dart` mit zufälligen Folgen und eingespielten Fehlern)
- [x] 1.3 Konto: Ordner je Konto, Löschen bei `account_deleted`, Schließen beim Abmelden (`mobile_auth_controller_test.dart`)

## 2. Oberfläche

- [x] 2.1 Einstieg und Seite „Fortschrittsfotos“ mit leerem Zustand, Tagen, Kacheln, „Alle Fotos löschen“
- [x] 2.2 Sheet „Foto hinzufügen“ mit Kamera, Mediathek, Ersetzen-Rückfrage und Fehlern
- [x] 2.3 Einzelansicht mit Zoom, Ändern und Löschen
- [x] 2.4 Vergleich zweier Tage

## 3. Texte und Grenzen

- [x] 3.1 `/datenschutz`, Export-Seite, `NSCameraUsageDescription`, README, `ACCESSIBILITY.md`, `SECURITY.md`
- [x] 3.2 MCP-Ausnahme in `backend.instructions.md`, Paritätstest, `GainerMcpGuidance`, `comeback-concurrent-recomp.md` (`ConnectorFlowTests`)
