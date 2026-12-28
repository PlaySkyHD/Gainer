# Tasks

## 1. Übernahme

- [x] 1.1 Basisklasse `HealthAutoImportSync` herauslösen. Prüfung: `health_weight_sync_test.dart` und `health_weight_server_pull_test.dart` unverändert grün.
- [x] 1.2 Pigeon, HealthKit, Health-Typen und Port für Lesen, Schreiben und Löschen der Taille. Prüfung: `RunnerTests.swift` (Typmengen, Kennung und cm-Einheit, `deleteWaist` lehnt fremde Kennungen ab) im CI-Job „iOS Simulator XCTest“; erneutes Erzeugen der Pigeon-Dateien ohne Diff.
- [x] 1.3 `autoImportWaist` mit Ledger und `HealthWaistSync`. Prüfung: Repository-Tests je Zeile der Tabelle, Rundung, Grenzen, Tag mit nur einer Hüfte, Schalter aus während eines Laufs, Eingabe eines anderen Geräts im Pull.
- [x] 1.4 Verdrahtung in Konto, Körper-Tab und Kalender. Prüfung: Test im Controller und Neuladen der Körpermaße.

## 2. Schreiben und Löschen

- [x] 2.1 `WaistHealthCoordinator`. Prüfung: Tests für Korrektur ohne Duplikat, fremde Messung, fehlende Freigabe, Lesefehler, Zeitüberschreitung und Reihenfolge beim Löschen.

## 3. Oberfläche

- [x] 3.1 Abschnitt „Taille“ unter „Mehr → Apple Health“. Prüfung: Widget-Tests für Schalter, gemerkte Auswahl, unlesbaren Stand, 1,3 und 2,0 ohne Überlauf.
- [x] 3.2 Dialoge beim Löschen und Leeren. Prüfung: Widget-Tests für beide Dialoge, Abbrechen, gemerkte Auswahl, Fehler, VoiceOver, 1,3 und 2,0 ohne Überlauf.

## 4. Texte und Abschluss

- [x] 4.1 `deploy/Caddyfile`, `Info.plist` und MCP-Texte. Prüfung: `git grep` auf die neuen Aussagen, `ConnectorFlowTests` in der CI.
- [x] 4.2 `flutter analyze`, betroffene Tests laut `scripts/affected_flutter_tests.py` und `tools/openspec/openspec.sh validate waist-apple-health --strict` ohne Befund.
