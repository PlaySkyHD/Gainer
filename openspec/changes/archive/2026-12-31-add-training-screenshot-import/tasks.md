# Tasks

## 1. Server

- [x] 1.1 Optionaler Höchstwert für Ausgabetoken im OpenAI-Provider. Prüfung: `OpenAiResponsesProviderTests` (Import 8000, sonst Konfigurationswert, `store=false`).
- [x] 1.2 Import-Dienst mit Anweisung, Schema, Katalogliste und Prüfung der Antwort, eigenes Kontingent mit Rest. Prüfung: `TrainingScreenshotImportTests` (unbekannte Katalognummer, Datum ohne Jahr und in der Zukunft, nicht zugeordnetes Bild, unvollständige Antwort, leeres Ergebnis).
- [x] 1.3 Controller und OpenAPI-Vertrag. Prüfung: `TrainingScreenshotImportApiTests` (Zustimmung, 0/1/10/11 Bilder, 4. Import, zwei Nutzer, Logs ohne Inhalte).

## 2. App

- [x] 2.1 Entwurfsklasse. Prüfung: `training_import_draft_test.dart` (offene Punkte, Pfund, Lücken, Satzzahl, Übungsart).
- [x] 2.2 `TrainingLogRepository.importTraining`. Prüfung: `import_training_test.dart` (Reihenfolge, alles oder nichts, Doppeltipp, bestehende Daten, Vorwerte nach dem Planstart).
- [x] 2.3 `chooseImages` in Pigeon und Swift, Aufruf des Endpunkts. Prüfung: API-Test, Port-Test und `swiftc -parse`; vor dem Merge baut die PR-CI die iOS-App und vergleicht den Pigeon-Code.
- [x] 2.4 Seiten und Sheets, Einstieg nach dem Start und unter „Mehr“. Prüfung: Widget-Tests (Sperre und Grund, Zuordnen, Fehlertexte mit erhaltenen Bildern, Abbrechen, offline, Textgröße 2 auf 320 pt, VoiceOver-Labels) und Goldens.

## 3. Betrieb und Abschluss

- [x] 3.1 Datenschutzseite, `THIRD_PARTY_POLICY.md`, `RUNBOOK.md` und `compose.yaml`. Prüfung: `git grep` nach den neuen Aussagen und Einstellungen.
- [x] 3.2 `openspec validate --all --strict`, `flutter analyze`, betroffene Tests und `scripts/lint.sh` sind grün.
